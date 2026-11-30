package states;

import backend.MusicBeatState;
import flixel.FlxG;
import objects.Alphabet;

/** Render Studio entry screen, Psych menu style. */
class RenderState extends MusicBeatState
{
    var selected:Int = 0;
    var items:Array<Alphabet> = [];

    override function create():Void
    {
        RenderUI.background(this, 0xFF58627D);

        RenderUI.centered(this, 'RENDER STUDIO', 70);
        RenderUI.description(this, 190, 'Choose a workspace').alignment = CENTER;

        items.push(RenderUI.centered(this, 'RENDERING MODE', 250));
        items.push(RenderUI.centered(this, 'GAMEPLAY RECORDER', 370));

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
        if (controls.UI_UP_P || controls.UI_DOWN_P)
        {
            selected = (selected + 1) % items.length;
            refresh();
        }
        if (controls.ACCEPT) MusicBeatState.switchState(new RenderWorkspaceState(selected == 1));
        if (controls.BACK) MusicBeatState.switchState(new MainMenuState());
    }
}
