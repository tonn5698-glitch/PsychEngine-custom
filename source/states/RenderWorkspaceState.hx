package states;

import backend.MusicBeatState;
import flixel.FlxG;
import objects.Alphabet;
import options.OptionsState;

/** Workspace menu: settings, then the main action. Rendering also has an encode status screen. */
class RenderWorkspaceState extends MusicBeatState
{
    public var recorder:Bool = false;
    var selected:Int = 0;
    var items:Array<Alphabet> = [];

    public function new(isRecorder:Bool = false)
    {
        super();
        recorder = isRecorder;
    }

    function entryCount():Int return recorder ? 2 : 3;

    override function create():Void
    {
        RenderUI.background(this, recorder ? 0xFF398A80 : 0xFF6558A8);

        RenderUI.centered(this, recorder ? 'GAMEPLAY RECORDER' : 'RENDER STUDIO', 70);

        items.push(RenderUI.centered(this, 'OPEN SETTINGS', 220));
        items.push(RenderUI.centered(this, recorder ? 'ENTER GAMEPLAY' : 'ENTER RENDER', 320));
        if (!recorder) items.push(RenderUI.centered(this, 'ENCODE STATUS', 420));

        RenderUI.footer(this, 'UP / DOWN SELECT     ENTER OPEN     ESC BACK');
        refresh();
        addTouchPad('LEFT_FULL', 'A_B');
        super.create();
    }

    function refresh():Void
    {
        RenderUI.highlight(items, selected);
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        var count = entryCount();
        if (controls.UI_UP_P) { selected = (selected + count - 1) % count; refresh(); }
        if (controls.UI_DOWN_P) { selected = (selected + 1) % count; refresh(); }

        if (controls.ACCEPT)
        {
            if (selected == 0)
            {
                if (recorder) MusicBeatState.switchState(new OptionsState());
                else MusicBeatState.switchState(new RenderSettingsState());
            }
            else if (selected == 1)
            {
                if (recorder) MusicBeatState.switchState(new GameplayRecorderState());
                else MusicBeatState.switchState(new RenderSongSelectState());
            }
            else MusicBeatState.switchState(new RenderEncodeState());
        }
        if (controls.BACK) MusicBeatState.switchState(new RenderState());
    }
}
