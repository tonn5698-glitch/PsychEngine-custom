package states;

import haxe.io.Eof;
import sys.FileSystem;
import sys.io.Process;
import sys.thread.Mutex;
import sys.thread.Thread;

/**
 * Encodes finished recording streams (raw RGBA) into mp4 with ffmpeg on a background thread.
 * Jobs run one after another. Progress is read from ffmpeg's `-progress pipe:1` output.
 * Notifications use PsychAndroid on Android; the in-game progress bar is read through snapshot().
 */
class RecordingEncoder
{
    public static inline var STATE_IDLE:String = 'idle';
    public static inline var STATE_RUNNING:String = 'running';
    public static inline var STATE_DONE:String = 'done';
    public static inline var STATE_FAILED:String = 'failed';
    public static inline var STATE_CANCELLED:String = 'cancelled';

    static var lock:Mutex = new Mutex();
    static var queue:Array<String> = [];
    static var workerActive:Bool = false;
    static var process:Process = null;
    static var cancelRequested:Bool = false;

    static var state:String = STATE_IDLE;
    static var progress:Float = 0;
    static var currentJob:String = '';
    static var message:String = '';
    static var queuedCount:Int = 0;

    /** Returns the ffmpeg command to run, or null when no binary is available. */
    public static function findFfmpeg():String
    {
        var custom = RenderStudioSettings.ffmpegPath;
        if (custom != null && custom.length > 0 && FileSystem.exists(custom)) return custom;
        #if android
        var bundled = mobile.backend.StorageUtil.getExternalStorageDirectory() + 'ffmpeg/ffmpeg';
        if (FileSystem.exists(bundled)) return bundled;
        return null;
        #else
        // Desktop: rely on PATH.
        return 'ffmpeg';
        #end
    }

    /** Adds a finished recording folder to the encode queue. Returns immediately. */
    public static function enqueue(dir:String):Void
    {
        lock.acquire();
        queue.push(dir);
        queuedCount = queue.length;
        var start = !workerActive;
        if (start) workerActive = true;
        lock.release();
        if (start) Thread.create(runQueue);
    }

    /** Stops the running job. Its partial mp4 is deleted. Queued jobs are dropped too. */
    public static function cancel():Void
    {
        lock.acquire();
        cancelRequested = true;
        queue = [];
        queuedCount = 0;
        var p = process;
        lock.release();
        if (p != null) try p.kill() catch (e:Dynamic) {}
    }

    /** Thread-safe copy of the current state for the UI. */
    public static function snapshot():{state:String, progress:Float, job:String, message:String, queued:Int}
    {
        lock.acquire();
        var snap = {state: state, progress: progress, job: currentJob, message: message, queued: queuedCount};
        lock.release();
        return snap;
    }

    static function runQueue():Void
    {
        while (true)
        {
            lock.acquire();
            if (queue.length == 0)
            {
                workerActive = false;
                queuedCount = 0;
                lock.release();
                break;
            }
            var dir = queue.shift();
            queuedCount = queue.length;
            cancelRequested = false;
            lock.release();
            try
            {
                encodeFolder(dir);
            }
            catch (e:Dynamic)
            {
                setResult(STATE_FAILED, 'Encode error: ' + Std.string(e));
            }
        }
    }

    static function encodeFolder(dir:String):Void
    {
        var info = RenderFrameExporter.readOutputInfo(dir);
        var resolution = info.exists('Resolution') ? info.get('Resolution') : '';
        var fps = info.exists('Frame rate') ? info.get('Frame rate').split(' ')[0] : '60';
        var frames = info.exists('Frames exported') ? Std.parseInt(info.get('Frames exported')) : null;
        var total = frames == null || frames <= 0 ? 1 : frames;
        var stream = dir + RenderSession.STREAM_FILE;
        var out = dir + 'recording.mp4';
        var songName = dir.split('/').filter(function(p) return p.length > 0).pop();

        if (!FileSystem.exists(stream))
        {
            setResult(STATE_FAILED, 'Missing ' + RenderSession.STREAM_FILE + ' in ' + songName);
            return;
        }
        var ffmpeg = findFfmpeg();
        if (ffmpeg == null)
        {
            setResult(STATE_FAILED, 'No ffmpeg binary found. Put it at Download/FNF/ffmpeg/ffmpeg (or set ffmpegPath).');
            return;
        }

        lock.acquire();
        state = STATE_RUNNING;
        progress = 0;
        currentJob = songName;
        message = 'Encoding ' + songName;
        lock.release();
        notify('Encoding video', songName + ' (0%)', 4101);

        var args = ['-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', resolution, '-r', fps, '-i', stream,
            '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-pix_fmt', 'yuv420p', '-movflags', '+faststart',
            '-nostats', '-loglevel', 'error', '-progress', 'pipe:1', out];

        var proc = new Process(ffmpeg, args);
        lock.acquire();
        process = proc;
        lock.release();

        var lastNotified = -1;
        try
        {
            while (true)
            {
                var line = proc.stdout.readLine();
                if (line.startsWith('frame='))
                {
                    var done = Std.parseInt(line.substr(6));
                    if (done != null)
                    {
                        var p = Math.min(1, done / total);
                        lock.acquire();
                        progress = p;
                        message = 'Encoding ' + songName + ' ' + Std.int(p * 100) + '%';
                        lock.release();
                        var pct = Std.int(p * 10);
                        if (pct != lastNotified)
                        {
                            lastNotified = pct;
                            notify('Encoding video', songName + ' (' + Std.int(p * 100) + '%)', 4101);
                        }
                    }
                }
            }
        }
        catch (e:Eof) {}

        var code = proc.exitCode();
        var errorText = '';
        try errorText = proc.stderr.readAll().toString() catch (e:Dynamic) {}
        proc.close();

        lock.acquire();
        process = null;
        var wasCancelled = cancelRequested;
        lock.release();

        if (wasCancelled)
        {
            if (FileSystem.exists(out)) FileSystem.deleteFile(out);
            setResult(STATE_CANCELLED, 'Cancelled: ' + songName);
            notify('Encode cancelled', songName, 4101);
        }
        else if (code == 0)
        {
            setResult(STATE_DONE, 'Saved ' + out);
            notify('Video ready', songName + ' saved as recording.mp4', 4101);
        }
        else
        {
            var reason = errorText.length > 0 ? errorText.substr(0, 160) : 'exit code ' + code;
            setResult(STATE_FAILED, 'ffmpeg failed: ' + reason);
            notify('Encode failed', songName, 4101);
        }
    }

    static function setResult(newState:String, text:String):Void
    {
        lock.acquire();
        state = newState;
        message = text;
        if (newState != STATE_RUNNING) progress = newState == STATE_DONE ? 1 : progress;
        lock.release();
    }

    static function notify(title:String, body:String, id:Int):Void
    {
        #if android
        try mobile.backend.PsychAndroid.showNotification(title, body, id) catch (e:Dynamic) {}
        #end
    }
}
