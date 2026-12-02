package states;

import backend.MusicBeatState;
import flixel.FlxG;
import flixel.text.FlxText;
import objects.Alphabet;

class RenderSettingsState extends MusicBeatState
{
    /** Keeps the cursor row when returning from the resolution picker. */
    public static var lastSelected:Int = 0;

    static inline var ROW_RESOLUTION:Int = 0;
    static inline var ROW_FPS:Int = 1;
    static inline var ROW_FORMAT:Int = 2;
    static inline var ROW_WORKERS:Int = 3;
    static inline var ROW_GAMEPLAY:Int = 4;
    static inline var ROW_SHOW_FPS:Int = 5;

    static var ROW_Y:Array<Float> = [112, 188, 264, 340, 416, 492];

    /** Hold-to-repeat timing for LEFT/RIGHT on numeric rows. */
    static inline var REPEAT_DELAY:Float = 0.4;
    static inline var REPEAT_INTERVAL:Float = 0.05;

    var selected:Int = 0;
    var labels:Array<Alphabet> = [];
    var values:Array<Alphabet> = [];
    var description:FlxText;
    var holdDir:Int = 0;
    var holdTime:Float = 0;
    var repeatTime:Float = 0;

    override function create():Void
    {
        RenderUI.background(this, 0xFF59627A, 0xD90A0D18);

        RenderUI.centered(this, 'RENDER SETTINGS', 30);

        addRow('RESOLUTION', ROW_RESOLUTION);
        addRow('FRAME RATE', ROW_FPS);
        addRow('OUTPUT FORMAT', ROW_FORMAT);
        addRow('EXPORT THREADS', ROW_WORKERS);
        addRow('USE GAMEPLAY FILE', ROW_GAMEPLAY);
        addRow('SHOW FPS OVERLAY', ROW_SHOW_FPS);

        description = RenderUI.description(this, FlxG.height - 92, '');
        description.alignment = CENTER;
        RenderUI.footer(this, 'UP / DOWN SELECT     LEFT / RIGHT CHANGE     ENTER OPEN / TOGGLE     ESC BACK');

        RenderStudioSettings.syncEngineSize();
        RenderStudioSettings.resolutionPreset = RenderStudioSettings.compatiblePreset(RenderStudioSettings.resolutionPreset);
        selected = lastSelected;
        updateValues();
        addTouchPad('LEFT_FULL', 'A_B');
        super.create();
    }

    function addRow(label:String, row:Int):Void
    {
        labels.push(RenderUI.at(this, label, 90, ROW_Y[row]));
        values.push(RenderUI.at(this, '', Std.int(FlxG.width * 0.64), ROW_Y[row]));
    }

    function clampInt(value:Int, min:Int, max:Int):Int
    {
        if (value < min) return min;
        if (value > max) return max;
        return value;
    }

    function updateValues():Void
    {
        lastSelected = selected;
        var preset = RenderStudioSettings.RESOLUTIONS[RenderStudioSettings.clampPreset(RenderStudioSettings.resolutionPreset)];
        var locked = RenderStudioSettings.isLocked(RenderStudioSettings.resolutionPreset);
        values[ROW_RESOLUTION].text = preset.label + (locked ? ' (LOCKED)' : '');
        values[ROW_FPS].text = Std.string(RenderStudioSettings.frameRate) + ' FPS';
        values[ROW_FORMAT].text = RenderStudioSettings.FORMATS[RenderStudioSettings.clampFormat(RenderStudioSettings.outputFormat)].short;
        var recording = RenderStudioSettings.outputFormat == RenderStudioSettings.FORMAT_STREAM;
        values[ROW_WORKERS].text = recording ? '1 (REC)' : Std.string(RenderStudioSettings.exportWorkers);
        values[ROW_GAMEPLAY].text = RenderStudioSettings.useGameplayFile ? 'ON' : 'OFF';
        values[ROW_SHOW_FPS].text = RenderStudioSettings.showFPS ? 'ON' : 'OFF';

        RenderUI.highlight(labels, selected);
        RenderUI.highlight(values, selected);

        description.text = switch (selected)
        {
            case ROW_RESOLUTION: 'ENTER opens the full list (720p to 4K). LEFT / RIGHT steps through it.';
            case ROW_FPS: 'Output frame rate, 24 to 120. Hold LEFT / RIGHT to scroll faster.';
            case ROW_FORMAT: 'PNG / BMP: one file per frame. Recording: one raw RGBA stream for external conversion.';
            case ROW_WORKERS: 'Threads that write frames. More threads use more RAM. Recording always uses one.';
            case ROW_GAMEPLAY: 'Use a saved Gameplay Recorder input stream. Selected: '
                + (RenderStudioSettings.selectedGameplayFile.length > 0 ? RenderStudioSettings.selectedGameplayFile.substr(RenderStudioSettings.selectedGameplayFile.lastIndexOf('/') + 1) : '(none selected)');
            default: 'Draw an FPS and OS-version overlay into the rendered output.';
        };
    }

    function setFps(value:Int):Void
    {
        RenderStudioSettings.frameRate = clampInt(value, RenderStudioSettings.FPS_MIN, RenderStudioSettings.FPS_MAX);
    }

    function setWorkers(value:Int):Void
    {
        RenderStudioSettings.exportWorkers = clampInt(value, RenderStudioSettings.WORKERS_MIN, RenderStudioSettings.WORKERS_MAX);
    }

    function openResolutionPicker():Void
    {
        var picks:Array<String> = [];
        for (i in 0...RenderStudioSettings.RESOLUTIONS.length)
        {
            var r = RenderStudioSettings.RESOLUTIONS[i];
            picks.push(r.label + '   ' + r.width + ' x ' + r.height + (RenderStudioSettings.isLocked(i) ? '   (locked)' : ''));
        }
        var current = RenderStudioSettings.clampPreset(RenderStudioSettings.resolutionPreset);
        MusicBeatState.switchState(new RenderPickerState('OUTPUT RESOLUTION', picks, current, function(idx:Int)
        {
            if (!RenderStudioSettings.isLocked(idx)) RenderStudioSettings.resolutionPreset = RenderStudioSettings.clampPreset(idx);
        }));
    }

    function changeValue(dir:Int):Void
    {
        switch (selected)
        {
            case ROW_RESOLUTION:
                var len = RenderStudioSettings.RESOLUTIONS.length;
                var idx = RenderStudioSettings.clampPreset(RenderStudioSettings.resolutionPreset);
                for (_ in 0...len)
                {
                    idx = (idx + dir + len) % len;
                    if (!RenderStudioSettings.isLocked(idx)) break;
                }
                RenderStudioSettings.resolutionPreset = idx;
            case ROW_FPS: setFps(RenderStudioSettings.frameRate + dir);
            case ROW_FORMAT:
                var n = RenderStudioSettings.FORMATS.length;
                RenderStudioSettings.outputFormat = (RenderStudioSettings.clampFormat(RenderStudioSettings.outputFormat) + dir + n) % n;
            case ROW_WORKERS: setWorkers(RenderStudioSettings.exportWorkers + dir);
            case ROW_GAMEPLAY: RenderStudioSettings.useGameplayFile = !RenderStudioSettings.useGameplayFile;
            case ROW_SHOW_FPS: RenderStudioSettings.showFPS = !RenderStudioSettings.showFPS;
        }
        updateValues();
    }

    function isHoldRow():Bool
    {
        return selected == ROW_FPS || selected == ROW_WORKERS;
    }

    /** LEFT / RIGHT: one step on press, then repeats after a short delay while held. */
    function updateHold(elapsed:Float):Void
    {
        if (!isHoldRow())
        {
            holdDir = 0;
            return;
        }

        if (controls.UI_LEFT_P || controls.UI_RIGHT_P)
        {
            var dir = controls.UI_LEFT_P ? -1 : 1;
            holdDir = dir;
            holdTime = 0;
            repeatTime = 0;
            changeValue(dir);
            return;
        }

        var held = controls.UI_LEFT ? -1 : (controls.UI_RIGHT ? 1 : 0);
        if (held == 0 || held != holdDir)
        {
            holdDir = held;
            holdTime = 0;
            repeatTime = 0;
            return;
        }

        holdTime += elapsed;
        if (holdTime < REPEAT_DELAY) return;

        repeatTime += elapsed;
        while (repeatTime >= REPEAT_INTERVAL)
        {
            repeatTime -= REPEAT_INTERVAL;
            changeValue(held);
        }
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        var count = labels.length;
        if (controls.UI_UP_P) { selected = (selected + count - 1) % count; updateValues(); }
        if (controls.UI_DOWN_P) { selected = (selected + 1) % count; updateValues(); }

        if (controls.ACCEPT)
        {
            if (selected == ROW_RESOLUTION) openResolutionPicker();
            else changeValue(1);
            return;
        }

        if (isHoldRow())
            updateHold(elapsed);
        else
        {
            if (controls.UI_LEFT_P) changeValue(-1);
            if (controls.UI_RIGHT_P) changeValue(1);
        }

        if (controls.BACK) MusicBeatState.switchState(new RenderWorkspaceState(false));
    }
}
