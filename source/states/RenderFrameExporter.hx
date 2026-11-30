package states;

import flixel.FlxG;
import haxe.io.Bytes;
import lime.app.Application;
import lime.graphics.Image;
import lime.graphics.PixelFormat;
import lime.math.Rectangle;
import sys.FileSystem;
import sys.io.File;
import sys.io.FileOutput;
import sys.io.FileSeek;
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;

private typedef FrameJob =
{
    var img:Image;
    var path:String;
    var width:Int;
    var height:Int;
    var format:Int;
}

/**
 * Captures the final framebuffer on the main thread, then converts and writes frames on a
 * worker pool. Image sequences get one file per frame, so write order does not matter.
 * Recording streams append raw RGBA to one file and therefore use a single worker, which keeps
 * frames in order. The main thread only blocks when too many frames are waiting.
 */
class RenderFrameExporter
{
    static var queue:Deque<FrameJob> = null;
    static var workers:Array<Thread> = [];
    static var lock:Mutex = new Mutex();
    static var pending:Int = 0;
    static var maxPending:Int = 6;
    static var workerError:String = null;
    static var directoryReady:String = null;
    static var streamOutput:FileOutput = null;
    static var streamPath:String = null;

    public static function writeCurrentStageFrame(session:RenderSession, frameIndex:Int):String
    {
        if (session == null) throw 'RenderFrameExporter requires an active session';
        if (frameIndex < 0) throw 'Frame index cannot be negative';
        if (workerError != null) throw 'Frame writer failed: ' + workerError;

        var app = Application.current;
        if (app == null || app.window == null) throw 'Application window is not available';

        var gameSize = FlxG.scaleMode.gameSize;
        var offset = FlxG.scaleMode.offset;
        if (gameSize == null || gameSize.x <= 0 || gameSize.y <= 0)
            throw 'Game viewport dimensions are invalid';

        // Main thread: GPU readback of the composited framebuffer, the only step that needs GL.
        var frame:Image = app.window.readPixels(new Rectangle(offset.x, offset.y, gameSize.x, gameSize.y));
        if (frame == null || frame.width <= 0 || frame.height <= 0)
            throw 'Framebuffer capture returned an empty image';

        if (directoryReady != session.outputDirectory)
        {
            ensureDirectory(session.outputDirectory);
            directoryReady = session.outputDirectory;
        }

        startWorkers(session.exportWorkers);
        waitForSlot();

        var path = session.outputDirectory + session.frameFileName(frameIndex);
        lock.acquire();
        pending++;
        lock.release();
        queue.add({img: frame, path: path, width: session.outputWidth, height: session.outputHeight, format: session.outputFormat});
        return path;
    }

    /** Blocks until every queued frame is on disk. Throws if any write failed. */
    public static function flush():Void
    {
        while (true)
        {
            lock.acquire();
            var busy = pending;
            lock.release();
            if (busy == 0) break;
            Sys.sleep(0.005);
        }
        if (streamOutput != null) streamOutput.flush();
        if (workerError != null) throw 'Frame writer failed: ' + workerError;
    }

    static function startWorkers(count:Int):Void
    {
        if (queue == null) queue = new Deque<FrameJob>();
        var target = count < 1 ? 1 : count;
        while (workers.length < target)
            workers.push(Thread.create(workerLoop));
        maxPending = target * 2;
    }

    static function workerLoop():Void
    {
        while (true)
        {
            var job:FrameJob = queue.pop(true);
            try
            {
                writeJob(job);
            }
            catch (e:Dynamic)
            {
                workerError = job.path + ': ' + Std.string(e);
            }

            lock.acquire();
            pending--;
            lock.release();
        }
    }

    static function writeJob(job:FrameJob):Void
    {
        if (job.img.width != job.width || job.img.height != job.height)
            job.img.resize(job.width, job.height);

        switch (job.format)
        {
            case RenderStudioSettings.FORMAT_BMP:
            {
                // lime keeps RGBA in the buffer; BMP stores BGRA, so swap red and blue in place.
                if (job.img.format != PixelFormat.RGBA32) job.img.format = PixelFormat.RGBA32;
                var pixels:Bytes = job.img.buffer.data.toBytes();
                swapRedBlue(pixels);
                var out = File.write(job.path, true);
                out.writeBytes(bmpHeader(job.width, job.height), 0, 54);
                out.writeBytes(pixels, 0, pixels.length);
                out.close();
            }

            case RenderStudioSettings.FORMAT_STREAM:
            {
                // Raw RGBA appended in arrival order: no encoding, no per-frame file.
                if (job.img.format != PixelFormat.RGBA32) job.img.format = PixelFormat.RGBA32;
                var raw:Bytes = job.img.buffer.data.toBytes();
                openStream(job.path);
                streamOutput.writeBytes(raw, 0, raw.length);
            }

            default:
            {
                var bytes = job.img.encode();
                if (bytes == null || bytes.length == 0) throw 'PNG encoding returned no data';
                File.saveBytes(job.path, bytes);
            }
        }
    }

    static function openStream(path:String):Void
    {
        if (streamOutput != null && streamPath == path) return;
        if (streamOutput != null) streamOutput.close();
        streamOutput = File.write(path, true);
        streamPath = path;
    }

    static function swapRedBlue(pixels:Bytes):Void
    {
        var i = 0;
        var n = pixels.length;
        while (i + 3 < n)
        {
            var r = pixels.get(i);
            pixels.set(i, pixels.get(i + 2));
            pixels.set(i + 2, r);
            i += 4;
        }
    }

    static function waitForSlot():Void
    {
        // Each waiting frame is a full uncompressed image, so the queue is capped.
        while (true)
        {
            lock.acquire();
            var busy = pending;
            lock.release();
            if (busy < maxPending) return;
            Sys.sleep(0.001);
        }
    }

    /** Closes the raw stream so an external encoder can read the complete file. */
    public static function closeStream():Void
    {
        if (streamOutput == null) return;
        streamOutput.close();
        streamOutput = null;
        streamPath = null;
    }

    static function bmpHeader(width:Int, height:Int):Bytes
    {
        var size = width * height * 4;
        var b = Bytes.alloc(54);
        b.set(0, 0x42); // 'B'
        b.set(1, 0x4D); // 'M'
        putU32(b, 2, 54 + size);
        putU32(b, 10, 54);
        putU32(b, 14, 40);
        putU32(b, 18, width);
        // Negative height = rows stored top-down, the same order as lime's image buffer.
        putU32(b, 22, -height);
        putU16(b, 26, 1);
        putU16(b, 28, 32);
        putU32(b, 34, size);
        putU32(b, 38, 2835);
        putU32(b, 42, 2835);
        return b;
    }

    static function putU16(b:Bytes, pos:Int, v:Int):Void
    {
        b.set(pos, v & 0xFF);
        b.set(pos + 1, (v >>> 8) & 0xFF);
    }

    static function putU32(b:Bytes, pos:Int, v:Int):Void
    {
        putU16(b, pos, v & 0xFFFF);
        putU16(b, pos + 2, (v >>> 16) & 0xFFFF);
    }

    /** ffmpeg command for the raw stream. Written to output-info.txt so it can be copied as-is. */
    public static function encodeCommand(session:RenderSession):String
    {
        return 'ffmpeg -f rawvideo -pix_fmt rgba -s ' + session.outputWidth + 'x' + session.outputHeight
            + ' -r ' + session.frameRate + ' -i ' + RenderSession.STREAM_FILE
            + ' -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart recording.mp4';
    }

    public static function writeOutputInfo(session:RenderSession, status:String):Void
    {
        if (session == null) throw 'Output metadata requires an active session';
        ensureDirectory(session.outputDirectory);
        var duration:String = Std.string(Math.round(session.durationMs * 1000) / 1000);
        var isStream = session.isStreamFormat();
        var lines = [
            'Song: ' + session.songId,
            'Mod directory: ' + (session.modDirectory == null || session.modDirectory.length == 0 ? '(base game)' : session.modDirectory),
            'Resolution: ' + session.outputWidth + 'x' + session.outputHeight,
            'Frame rate: ' + session.frameRate + ' FPS',
            'Export threads: ' + session.exportWorkers,
            'Frame count: ' + session.totalFrames,
            'Frames exported: ' + session.frameIndex,
            'Duration: ' + duration + ' ms',
            'Gameplay file input: ' + (session.useGameplayFile ? 'enabled' : 'disabled'),
            'Gameplay recording: ' + (session.useGameplayFile ? RenderStudioSettings.selectedGameplayFile : '(none)'),
            'FPS and OS overlay: ' + (session.showFPS ? 'enabled' : 'disabled'),
            'Output format: ' + session.outputFormatLabel(),
            'Frame pattern: ' + (isStream ? RenderSession.STREAM_FILE + ' (all frames appended)' : session.frameFileName(0)),
            'Status: ' + status
        ];
        if (isStream)
        {
            lines.insert(lines.length - 1, 'Pixel format: rgba');
            lines.insert(lines.length - 1, 'Encode command: ' + encodeCommand(session));
        }
        File.saveContent(session.outputDirectory + 'output-info.txt', lines.join('\n') + '\n');
    }

    static var PNG_SIGNATURE:Array<Int> = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    static var PNG_IEND_TAIL:Array<Int> = [0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82];

    /** A PNG is usable only if it has the signature and ends with the IEND chunk (not cut off by a kill). */
    static function isCompletePng(path:String):Bool
    {
        if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) return false;
        var size = FileSystem.stat(path).size;
        if (size < 32) return false;
        var input = File.read(path, true);
        var valid = false;
        try
        {
            var head = input.read(8);
            var headOk = true;
            for (i in 0...8)
                if (head.get(i) != PNG_SIGNATURE[i]) headOk = false;
            input.seek(size - 8, FileSeek.SeekBegin);
            var tail = input.read(8);
            var tailOk = true;
            for (i in 0...8)
                if (tail.get(i) != PNG_IEND_TAIL[i]) tailOk = false;
            valid = headOk && tailOk;
        }
        catch (e:Dynamic)
        {
            valid = false;
        }
        input.close();
        return valid;
    }

    /** A BMP is complete when its size matches the header: 54 bytes plus width * height * 4. */
    static function isCompleteBmp(path:String, width:Int, height:Int):Bool
    {
        if (!FileSystem.exists(path) || FileSystem.isDirectory(path)) return false;
        return FileSystem.stat(path).size == 54 + width * height * 4;
    }

    /** Counts consecutive complete frames from frame_000000 upward. Raw streams cannot resume. */
    public static function countResumableFrames(dir:String):Int
    {
        var info = readOutputInfo(dir);
        var format = info.exists('Output format') ? info.get('Output format') : '';
        if (format == RenderStudioSettings.formatLabel(RenderStudioSettings.FORMAT_STREAM)) return 0;

        var isBmp = format == RenderStudioSettings.formatLabel(RenderStudioSettings.FORMAT_BMP);
        var width = 0;
        var height = 0;
        if (info.exists('Resolution'))
        {
            var parts = info.get('Resolution').split('x');
            if (parts.length == 2)
            {
                var w = Std.parseInt(parts[0]);
                var h = Std.parseInt(parts[1]);
                width = w == null ? 0 : w;
                height = h == null ? 0 : h;
            }
        }

        var count = 0;
        while (true)
        {
            var path = dir + 'frame_' + StringTools.lpad(Std.string(count), '0', 6) + (isBmp ? '.bmp' : '.png');
            var ok = isBmp ? (width > 0 && isCompleteBmp(path, width, height)) : isCompletePng(path);
            if (!ok) break;
            count++;
        }
        return count;
    }

    /** Reads key: value lines from output-info.txt. */
    public static function readOutputInfo(dir:String):Map<String, String>
    {
        var map = new Map<String, String>();
        var path = dir + 'output-info.txt';
        if (!FileSystem.exists(path)) return map;
        for (line in File.getContent(path).split('\n'))
        {
            var idx = line.indexOf(': ');
            if (idx > 0) map.set(line.substr(0, idx), line.substr(idx + 2));
        }
        return map;
    }

    /** Returns null when the stored render settings match this session, otherwise the first mismatch. */
    public static function checkResumeConfig(session:RenderSession):String
    {
        var info = readOutputInfo(session.outputDirectory);
        if (!info.exists('Duration')) return 'không tìm thấy output-info.txt của lần render trước';
        var checks:Array<Array<String>> = [
            ['Song', session.songId],
            ['Mod directory', session.modDirectory == null || session.modDirectory.length == 0 ? '(base game)' : session.modDirectory],
            ['Resolution', session.outputWidth + 'x' + session.outputHeight],
            ['Frame rate', session.frameRate + ' FPS'],
            ['Output format', session.outputFormatLabel()],
            ['Gameplay recording', session.useGameplayFile ? RenderStudioSettings.selectedGameplayFile : '(none)'],
            ['FPS and OS overlay', session.showFPS ? 'enabled' : 'disabled']
        ];
        for (c in checks)
        {
            var stored = info.exists(c[0]) ? info.get(c[0]) : '(không có)';
            if (stored != c[1]) return c[0] + ': ' + stored + ' → ' + c[1];
        }
        return null;
    }

    /** Duration is only known once the song has loaded, so it is checked when rendering starts. */
    public static function checkResumeDuration(session:RenderSession):String
    {
        var info = readOutputInfo(session.outputDirectory);
        if (!info.exists('Duration')) return 'không tìm thấy output-info.txt của lần render trước';
        var expected = Std.string(Math.round(session.durationMs * 1000) / 1000) + ' ms';
        var stored = info.get('Duration');
        return stored == expected ? null : 'Duration: ' + stored + ' → ' + expected;
    }

    static function ensureDirectory(path:String):Void
    {
        if (path == null || path.length == 0) throw 'Output directory is empty';
        var current = path.startsWith('/') ? '/' : '';
        for (part in path.split('/'))
        {
            if (part.length == 0) continue;
            current = current == '/' ? current + part : (current.length == 0 ? part : current + '/' + part);
            if (!FileSystem.exists(current))
                FileSystem.createDirectory(current);
            else if (!FileSystem.isDirectory(current))
                throw 'Output path component is not a directory: ' + current;
        }
    }
}
