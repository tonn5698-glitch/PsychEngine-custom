package backend.psychcne;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * Converts a Codename character XML (data/characters/<name>.xml) into the Psych CharacterFile shape.
 * In Codename, anim="..." is the atlas prefix and name="..." is the key used by playAnim,
 * which is the reverse of Psych's anim/name fields.
 */
class CNECharacterConverter
{
	public static function load(name:String):Dynamic
	{
		#if sys
		if (name == null || name.length == 0 || !CNEModManager.isActive()) return null;
		var path = CNEModManager.modPath(CNEModManager.getActiveMod()) + "data/characters/" + name + ".xml";
		if (!FileSystem.exists(path)) return null;
		try
		{
			return convert(Xml.parse(File.getContent(path)).firstElement());
		}
		catch (e:Dynamic)
		{
			trace('[PsychCNE] Character XML failed: ' + path + ' :: ' + Std.string(e));
		}
		#end
		return null;
	}

	public static function convert(root:Xml):Dynamic
	{
		var animations:Array<Dynamic> = [];
		for (anim in root.elements())
		{
			if (anim.nodeName != "anim") continue;
			animations.push({
				anim: str(anim, "name", ""),
				name: str(anim, "anim", ""),
				fps: Std.int(num(anim, "fps", 24)),
				loop: bool(anim, "loop", false),
				indices: [],
				offsets: [Std.int(num(anim, "x", 0)), Std.int(num(anim, "y", 0))]
			});
		}

		return {
			animations: animations,
			image: str(root, "sprite", ""),
			scale: num(root, "scale", 1),
			sing_duration: 4,
			healthicon: str(root, "icon", ""),
			position: [num(root, "x", 0), num(root, "y", 0)],
			camera_position: [num(root, "camx", 0), num(root, "camy", 0)],
			flip_x: bool(root, "flipX", false),
			no_antialiasing: !bool(root, "antialiasing", true),
			healthbar_colors: hexToRgb(str(root, "color", "#FFFFFF")),
			vocals_file: "",
			_editor_isPlayer: bool(root, "isPlayer", false)
		};
	}

	static function hexToRgb(hex:String):Array<Int>
	{
		var digits = StringTools.replace(hex, "#", "");
		if (digits.length != 6) digits = "FFFFFF";
		var parsed:Null<Int> = Std.parseInt("0x" + digits);
		var v:Int = parsed == null ? 0xFFFFFF : parsed;
		return [(v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
	}

	static function num(el:Xml, name:String, fallback:Float):Float
	{
		if (!el.exists(name)) return fallback;
		var v = Std.parseFloat(StringTools.trim(el.get(name)));
		return Math.isNaN(v) ? fallback : v;
	}

	static function str(el:Xml, name:String, fallback:String):String
		return el.exists(name) ? StringTools.trim(el.get(name)) : fallback;

	static function bool(el:Xml, name:String, fallback:Bool):Bool
	{
		if (!el.exists(name)) return fallback;
		var v = StringTools.trim(el.get(name)).toLowerCase();
		return v == "true" || v == "1";
	}
}
