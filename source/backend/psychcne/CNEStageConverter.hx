package backend.psychcne;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * Converts a Codename stage XML (data/stages/<name>.xml) into the Psych StageFile shape.
 * Object order follows the XML, so characters are layered between sprites the same way.
 */
class CNEStageConverter
{
	public static function load(stage:String):Dynamic
	{
		#if sys
		if (stage == null || stage.length == 0 || !CNEModManager.isActive()) return null;
		var path = CNEModManager.modPath(CNEModManager.getActiveMod()) + "data/stages/" + stage + ".xml";
		if (!FileSystem.exists(path)) return null;
		try
		{
			return convert(Xml.parse(File.getContent(path)).firstElement());
		}
		catch (e:Dynamic)
		{
			trace('[PsychCNE] Stage XML failed: ' + path + ' :: ' + Std.string(e));
		}
		#end
		return null;
	}

	public static function convert(root:Xml):Dynamic
	{
		var objects:Array<Dynamic> = [];
		var stageFile:Dynamic = {
			directory: "",
			defaultZoom: num(root, "zoom", 0.9),
			stageUI: "normal",
			boyfriend: [770, 100],
			girlfriend: [400, 130],
			opponent: [100, 100],
			hide_girlfriend: false,
			camera_boyfriend: [0, 0],
			camera_opponent: [0, 0],
			camera_girlfriend: [0, 0],
			camera_speed: 1,
			objects: objects
		};

		for (child in root.elements())
		{
			switch (child.nodeName)
			{
				case "sprite":
					objects.push(spriteObject(child));
				case "boyfriend":
					place(stageFile, "boyfriend", child);
					objects.push({type: "boyfriend"});
				case "dad":
					place(stageFile, "opponent", child);
					objects.push({type: "dad"});
				case "girlfriend":
					place(stageFile, "girlfriend", child);
					objects.push({type: "gf"});
			}
		}
		return stageFile;
	}

	static function place(stageFile:Dynamic, key:String, el:Xml):Void
	{
		Reflect.setField(stageFile, key, [num(el, "x", 0), num(el, "y", 0)]);
		Reflect.setField(stageFile, "camera_" + key, [num(el, "camxoffset", 0), num(el, "camyoffset", 0)]);
	}

	static function spriteObject(el:Xml):Dynamic
	{
		var scroll = num(el, "scroll", 1);
		var scale = num(el, "scale", 1);
		return {
			type: "sprite",
			name: str(el, "name", ""),
			image: str(el, "sprite", ""),
			x: num(el, "x", 0),
			y: num(el, "y", 0),
			scroll: [scroll, scroll],
			scale: [scale, scale],
			antialiasing: bool(el, "antialiasing", true)
		};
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
