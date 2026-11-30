package states;

/** Mutable render state is isolated per selected song. */
class RenderSession
{
    public static inline var STREAM_FILE:String = 'recording.rgba';

    public static var active:RenderSession = null;
    public var songId:String;
    public var modDirectory:String;
    public var outputWidth:Int;
    public var outputHeight:Int;
    public var frameRate:Int;
    public var useGameplayFile:Bool;
    public var showFPS:Bool;
    /** One of RenderStudioSettings.FORMAT_*, snapshotted when the session is created. */
    public var outputFormat:Int;
    public var exportWorkers:Int;
    /** First frame that is exported. Frames before it are simulated without writing files. */
    public var startFrame:Int = 0;
    /** Number of frames already advanced. */
    public var frameIndex:Int = 0;
    /** Total output frames; zero means duration has not been configured. */
    public var totalFrames:Int = 0;
    /** Original chart/instrumental duration in milliseconds. */
    public var durationMs:Float = 0;
    /** Timestamp of the most recently advanced frame, in microseconds. */
    public var timelinePositionUs:Int = 0;
    public var isRendering:Bool = false;
    public var completed:Bool = false;
    public var failed:Bool = false;
    public var errorMessage:String = '';
    public var audioEnabled:Bool = false;
    public var outputRoot:String;
    public var outputDirectory:String;

    public function new(song:String, mod:String = '')
    {
        songId = Paths.formatToSongPath(song);
        modDirectory = mod == null ? '' : mod;
        outputWidth = RenderStudioSettings.getWidth();
        outputHeight = RenderStudioSettings.getHeight();
        frameRate = RenderStudioSettings.frameRate;
        if (frameRate < 1) frameRate = 60;
        useGameplayFile = RenderStudioSettings.useGameplayFile;
        showFPS = RenderStudioSettings.showFPS;
        outputFormat = RenderStudioSettings.clampFormat(RenderStudioSettings.outputFormat);
        // A raw stream is one file written in order, so it cannot be split across writer threads.
        exportWorkers = isStreamFormat() ? 1 : RenderStudioSettings.exportWorkers;
        outputRoot = #if android mobile.backend.StorageUtil.getExternalStorageDirectory() + 'output/' #elseif sys Sys.getCwd() + '.PsychEngine/output/' #else 'output/' #end;
        outputDirectory = outputRoot + songId + '/';
        // A recording stream is never appended to an older one, so it always gets its own folder.
        if (isStreamFormat()) useFreshFolder();
    }

    public inline function isStreamFormat():Bool
        return outputFormat == RenderStudioSettings.FORMAT_STREAM;

    public function outputFormatLabel():String
        return RenderStudioSettings.formatLabel(outputFormat);

    /** Extension of one frame file, or the stream file name for recording. */
    public function frameFileName(index:Int):String
    {
        if (isStreamFormat()) return STREAM_FILE;
        var ext = outputFormat == RenderStudioSettings.FORMAT_BMP ? 'bmp' : 'png';
        return 'frame_' + StringTools.lpad(Std.string(index), '0', 6) + '.' + ext;
    }

    /** Puts a new render in its own folder so an earlier render is never overwritten. */
    public function useFreshFolder():Void
    {
        outputDirectory = outputRoot + songId + '-' + Std.string(Std.int(Date.now().getTime())) + '/';
    }

    /** True while frames before startFrame are being simulated silently. */
    public function isFastForward():Bool
    {
        return frameIndex < startFrame;
    }

    /** Calculates the exact timestamp for a frame without accumulating rounding drift. */
    public function getFrameTimestampUs(index:Int):Int
    {
        if (index <= 0) return 0;
        return Std.int(index * 1000000.0 / frameRate);
    }

    /** Frame duration is derived from adjacent timestamps to avoid fractional-FPS drift. */
    public function getFrameDurationUs(?index:Int = -1):Int
    {
        var current:Int = index < 0 ? frameIndex : index;
        return getFrameTimestampUs(current + 1) - getFrameTimestampUs(current);
    }

    public function configureDurationMs(durationMs:Float):Void
    {
        var safeDuration:Float = Math.max(0, durationMs);
        this.durationMs = safeDuration;
        totalFrames = Std.int(Math.ceil(safeDuration * frameRate / 1000.0));
        reset();
        if (totalFrames > 0 && startFrame >= totalFrames)
        {
            completed = true;
            isRendering = false;
        }
    }

    /** Moves the cursor to the next frame after the current frame has been exported or simulated. */
    public function advanceFrame():Bool
    {
        if (totalFrames <= 0 || frameIndex >= totalFrames) return false;
        frameIndex++;
        if (frameIndex >= totalFrames)
        {
            completed = true;
            isRendering = false;
            return false;
        }
        timelinePositionUs = getFrameTimestampUs(frameIndex);
        return true;
    }

    public function getProgress():Float
    {
        if (totalFrames <= 0) return 0;
        return Math.min(1, frameIndex / totalFrames);
    }

    public function reset():Void
    {
        frameIndex = 0;
        timelinePositionUs = 0;
        isRendering = false;
        completed = false;
        failed = false;
        errorMessage = '';
        audioEnabled = false;
    }
}
