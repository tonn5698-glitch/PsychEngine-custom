package states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.util.FlxAxes;
import flixel.text.FlxText;
import objects.Alphabet;

/**
 * Shared Psych-style layout for Render Studio screens: a tinted menuDesat backdrop, Alphabet
 * (alphabet.png) for titles and menu items, and vcr.ttf only for small hints and descriptions.
 * The selected entry is full opacity; the rest are dimmed, as in Freeplay and the options menus.
 */
class RenderUI
{
    public static function background(state:FlxState, tint:Int, dim:Int = 0xD9080B14):Void
    {
        var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
        bg.color = tint;
        bg.setGraphicSize(FlxG.width, FlxG.height);
        bg.updateHitbox();
        bg.screenCenter();
        state.add(bg);
        state.add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, dim));
    }

    /** Alphabet line centred horizontally at the given y. */
    public static function centered(state:FlxState, text:String, y:Float):Alphabet
    {
        var line = new Alphabet(0, y, text, true);
        state.add(line);
        line.screenCenter(FlxAxes.X);
        return line;
    }

    /** Alphabet line at a fixed x, used for label / value rows. */
    public static function at(state:FlxState, text:String, x:Float, y:Float):Alphabet
    {
        var line = new Alphabet(x, y, text, true);
        state.add(line);
        return line;
    }

    public static function highlight(items:Array<Alphabet>, selected:Int):Void
    {
        for (i in 0...items.length)
            items[i].alpha = i == selected ? 1 : 0.6;
    }

    /** Small footer with the key hints. */
    public static function footer(state:FlxState, text:String):FlxText
    {
        var t = new FlxText(0, FlxG.height - 34, FlxG.width, text, 12);
        t.setFormat(Paths.font('vcr.ttf'), 12, 0xFFE1E7F5, CENTER);
        state.add(t);
        return t;
    }

    /** Multi-line description block under the list. */
    public static function description(state:FlxState, y:Float, text:String = ''):FlxText
    {
        var t = new FlxText(90, y, FlxG.width - 180, text, 15);
        t.setFormat(Paths.font('vcr.ttf'), 15, 0xFFD6DEEF, LEFT);
        state.add(t);
        return t;
    }
}
