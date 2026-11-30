package states;

import backend.MusicBeatState;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import objects.Alphabet;

/** Live status of the background ffmpeg encoder: progress bar, queue, cancel. */
class RenderEncodeState extends MusicBeatState
{
    static inline var BAR_W:Int = 560;
    static inline var BAR_H:Int = 22;

    var barFill:FlxSprite;
    var statusText:FlxText;
    var ffmpegText:FlxText;
    var hintLine:Alphabet;
    var lastState:String = '';

    override function create():Void
    {
        RenderUI.background(this, 0xFF3F7A5C);
        RenderUI.centered(this, 'ENCODE STATUS', 60);

        var barX = Std.int((FlxG.width - BAR_W) / 2);
        var barY = 230;
        var barBack = new FlxSprite(barX, barY).makeGraphic(BAR_W, BAR_H, 0xFF0A1410);
        add(barBack);
        barFill = new FlxSprite(barX, barY).makeGraphic(BAR_W, BAR_H, 0xFFFFFFFF);
        barFill.origin.set(0, 0); // grow from the left edge
        barFill.scale.x = 0;
        barFill.updateHitbox();
        add(barFill);

        statusText = RenderUI.description(this, 280, '');
        statusText.alignment = CENTER;

        ffmpegText = RenderUI.description(this, 430, '');
        ffmpegText.alignment = CENTER;
        ffmpegText.color = 0xFFAFC0DE;

        hintLine = RenderUI.centered(this, 'PRESS ENTER TO CANCEL', 540);
        RenderUI.footer(this, 'ENTER CANCEL CURRENT JOB     ESC BACK');

        refreshStatus();
        addTouchPad('LEFT_FULL', 'A_B');
        super.create();
    }

    static function ffmpegDropPath():String
    {
        #if android
        return mobile.backend.StorageUtil.getExternalStorageDirectory() + 'ffmpeg/ffmpeg';
        #else
        return 'ffmpeg (on PATH)';
        #end
    }

    function refreshStatus():Void
    {
        var snap = RecordingEncoder.snapshot();
        barFill.scale.x = snap.progress;
        barFill.updateHitbox();
        barFill.color = snap.state == RecordingEncoder.STATE_FAILED ? 0xFFFF7A7A : 0xFF74E0BC;

        var header = switch (snap.state)
        {
            case RecordingEncoder.STATE_RUNNING: 'Encoding in the background';
            case RecordingEncoder.STATE_DONE: 'Last job finished';
            case RecordingEncoder.STATE_FAILED: 'Last job failed';
            case RecordingEncoder.STATE_CANCELLED: 'Last job was cancelled';
            default: 'Nothing is encoding';
        };
        var queueLine = snap.queued > 0 ? '\nQueued: ' + snap.queued : '';
        statusText.text = header + (snap.message.length > 0 ? '\n' + snap.message : '') + queueLine;

        var ffmpeg = RecordingEncoder.findFfmpeg();
        ffmpegText.text = ffmpeg == null
            ? 'ffmpeg: NOT FOUND. Put an arm64 build at ' + ffmpegDropPath() + ' (or set ffmpegPath).'
            : 'ffmpeg: ' + ffmpeg;

        hintLine.visible = snap.state == RecordingEncoder.STATE_RUNNING || snap.queued > 0;
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        refreshStatus();
        if (controls.ACCEPT && RecordingEncoder.snapshot().state == RecordingEncoder.STATE_RUNNING)
            RecordingEncoder.cancel();
        if (controls.BACK) MusicBeatState.switchState(new RenderWorkspaceState(false));
    }
}
