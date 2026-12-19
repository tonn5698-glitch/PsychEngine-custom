package backend;

import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;
import flixel.system.FlxAssets;

import openfl.display.BitmapData;
import openfl.display3D.textures.RectangleTexture;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
import openfl.system.System;
import openfl.geom.Rectangle;

import lime.utils.Assets;
import flash.media.Sound;

import haxe.Json;
import haxe.io.Bytes;


#if MODS_ALLOWED
import backend.Mods;
import backend.psychcne.CNEModManager;
#end

@:access(openfl.display.BitmapData)
class Paths
{
	inline public static var SOUND_EXT = #if web "mp3" #else "ogg" #end;
	inline public static var VIDEO_EXT = "mp4";

	public static function excludeAsset(key:String) {
		if (!dumpExclusions.contains(key))
			dumpExclusions.push(key);
	}

	public static var dumpExclusions:Array<String> = ['assets/shared/music/freakyMenu.$SOUND_EXT', 'assets/shared/mobile/touchpad/bg.png'];
	// haya I love you for the base cache dump I took to the max
	public static function clearUnusedMemory()
	{
		// clear non local assets in the tracked assets list
		for (key in currentTrackedAssets.keys())
		{
			// if it is not currently contained within the used local assets
			if (!localTrackedAssets.contains(key) && !dumpExclusions.contains(key))
			{
				destroyGraphic(currentTrackedAssets.get(key)); // get rid of the graphic
				currentTrackedAssets.remove(key); // and remove the key from local cache map
			}
		}

		// run the garbage collector for good measure lmfao
		System.gc();
		#if cpp
		cpp.NativeGc.run(true);
		#end
	}

	// define the locally tracked assets
	public static var localTrackedAssets:Array<String> = [];

	@:access(flixel.system.frontEnds.BitmapFrontEnd._cache)
	public static function clearStoredMemory()
	{
		// clear anything not in the tracked assets list
		for (key in FlxG.bitmap._cache.keys())
		{
			if (!currentTrackedAssets.exists(key))
				destroyGraphic(FlxG.bitmap.get(key));
		}

		// clear all sounds that are cached
		for (key => asset in currentTrackedSounds)
		{
			if (!localTrackedAssets.contains(key) && !dumpExclusions.contains(key) && asset != null)
			{
				Assets.cache.clear(key);
				currentTrackedSounds.remove(key);
			}
		}
		// flags everything to be cleared out next unused memory clear
		localTrackedAssets = [];
		#if !html5 openfl.Assets.cache.clear("songs"); #end
	}

	public static function freeGraphicsFromMemory()
	{
		var protectedGfx:Array<FlxGraphic> = [];
		function checkForGraphics(spr:Dynamic)
		{
			try
			{
				var grp:Array<Dynamic> = Reflect.getProperty(spr, 'members');
				if(grp != null)
				{
					//trace('is actually a group');
					for (member in grp)
					{
						checkForGraphics(member);
					}
					return;
				}
			}

			//trace('check...');
			try
			{
				var gfx:FlxGraphic = Reflect.getProperty(spr, 'graphic');
				if(gfx != null)
				{
					protectedGfx.push(gfx);
					//trace('gfx added to the list successfully!');
				}
			}
			//catch(haxe.Exception) {}
		}

		for (member in FlxG.state.members)
			checkForGraphics(member);

		if(FlxG.state.subState != null)
			for (member in FlxG.state.subState.members)
				checkForGraphics(member);

		for (key in currentTrackedAssets.keys())
		{
			// if it is not currently contained within the used local assets
			if (!dumpExclusions.contains(key))
			{
				var graphic:FlxGraphic = currentTrackedAssets.get(key);
				if(!protectedGfx.contains(graphic))
				{
					destroyGraphic(graphic); // get rid of the graphic
					currentTrackedAssets.remove(key); // and remove the key from local cache map
					//trace('deleted $key');
				}
			}
		}
	}

	inline static function destroyGraphic(graphic:FlxGraphic)
	{
		// free some gpu memory
		if (graphic != null && graphic.bitmap != null && graphic.bitmap.__texture != null)
			graphic.bitmap.__texture.dispose();
		FlxG.bitmap.remove(graphic);
	}

	static public var currentLevel:String;
	static public function setCurrentLevel(name:String)
		currentLevel = name.toLowerCase();

	public static function getPath(file:String, ?type:AssetType = TEXT, ?parentfolder:String, ?modsAllowed:Bool = true):String
	{
		#if MODS_ALLOWED
		if(modsAllowed)
		{
			var customFile:String = file;
			if (parentfolder != null) customFile = '$parentfolder/$file';

			var modded:String = modFolders(customFile);
			if(FileSystem.exists(modded)) return modded;
		}
		#end
		if(parentfolder == "mobile")
			return getSharedPath('mobile/$file');

		if (parentfolder != null)
			return getFolderPath(file, parentfolder);

		if (currentLevel != null && currentLevel != 'shared')
		{
			var levelPath = getFolderPath(file, currentLevel);
			if (OpenFlAssets.exists(levelPath, type))
				return levelPath;
		}
		return getSharedPath(file);
	}

	inline static public function getFolderPath(file:String, folder = "shared")
		return 'assets/$folder/$file';

	inline public static function getSharedPath(file:String = '')
		return 'assets/shared/$file';

	inline static public function txt(key:String, ?folder:String)
		return getPath('data/$key.txt', TEXT, folder, true);

	inline static public function xml(key:String, ?folder:String)
		return getPath('data/$key.xml', TEXT, folder, true);

	inline static public function json(key:String, ?folder:String)
		return getPath('data/$key.json', TEXT, folder, true);

	inline static public function shaderFragment(key:String, ?folder:String)
		return getPath('shaders/$key.frag', TEXT, folder, true);

	inline static public function shaderVertex(key:String, ?folder:String)
		return getPath('shaders/$key.vert', TEXT, folder, true);

	#if (!flash && sys)
	public static var runtimeShaders:Map<String, Array<String>> = new Map();

	public static function loadRuntimeShader(name:String, ?logError:Bool = true):Array<String>
	{
		if (!ClientPrefs.data.shaders) return null;

		if (runtimeShaders.exists(name))
		{
			var cached:Array<String> = runtimeShaders.get(name);
			if (cached != null && (cached[0] != null || cached[1] != null))
				return cached;
		}

		var foldersToCheck:Array<String> = [getSharedPath('shaders/')];
		#if MODS_ALLOWED
		foldersToCheck.push(mods('shaders/'));
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			foldersToCheck.insert(0, mods(Mods.currentModDirectory + '/shaders/'));
		for (mod in Mods.getGlobalMods())
			foldersToCheck.insert(0, mods(mod + '/shaders/'));
		#end

		for (folder in foldersToCheck)
		{
			if (!FileSystem.exists(folder))
				continue;

			var frag:String = null;
			var vert:String = null;

			var fragPath:String = folder + name + '.frag';
			var vertPath:String = folder + name + '.vert';

			if (FileSystem.exists(fragPath))
			{
				frag = File.getContent(fragPath);
				if (logError) validateShaderSource(frag, name, 'frag');
			}

			if (FileSystem.exists(vertPath))
			{
				vert = File.getContent(vertPath);
				if (logError) validateShaderSource(vert, name, 'vert');
			}

			if (frag != null || vert != null)
			{
				runtimeShaders.set(name, [frag, vert]);
				return [frag, vert];
			}
		}

		if (logError)
			FlxG.log.error('Missing shader $name: no .frag or .vert found in any search path');
		return null;
	}

	public static function validateShaderSource(source:String, name:String, type:String):Bool
	{
		if (source == null || source.length == 0)
			return false;

		var issues:Array<String> = [];
		var lower:String = source.toLowerCase();

		// Check for void main()
		if (lower.indexOf('void main') == -1)
			issues.push('Missing void main()');

		// Check for common GLSL ES issues on mobile
		if (#if android true #else false #end)
		{
			if (lower.indexOf('precision') == -1 && lower.indexOf('#version') == -1)
				issues.push('Missing precision qualifier (add "precision mediump float;" or similar)');
		}

		// Check for deprecated texture2D (should be texture in GLSL 300+)
		// Only warn if shader explicitly targets GLSL 300/330
		var isGLSL300:Bool = lower.indexOf('#version 300') != -1 || lower.indexOf('#version 330') != -1;
		if (isGLSL300)
		{
			if (lower.indexOf('texture2d(') != -1)
				issues.push('texture2D() is deprecated in GLSL 300+, use texture() instead');
			if (lower.indexOf('gl_fragcolor') != -1)
				issues.push('gl_FragColor is deprecated in GLSL 300+, use an output variable instead');
		}

		if (issues.length > 0)
		{
			var msg:String = 'Shader "$name" ($type) warnings: ' + issues.join('; ');
			FlxG.log.warn(msg);
			trace(msg);
			return false;
		}
		return true;
	}
	#end

	inline static public function lua(key:String, ?folder:String)
		return getPath('$key.lua', TEXT, folder, true);

	static public function video(key:String)
	{
		#if MODS_ALLOWED
		var file:String = modsVideo(key);
		if(FileSystem.exists(file)) return file;
		var webmFile:String = modFolders('videos/' + key + '.webm');
		if(FileSystem.exists(webmFile)) return webmFile;
		#end
		var basicPath:String = 'assets/videos/$key.$VIDEO_EXT';
		#if sys
		if(FileSystem.exists(basicPath)) return basicPath;
		var webmPath:String = 'assets/videos/$key.webm';
		if(FileSystem.exists(webmPath)) return webmPath;
		#end
		return basicPath;
	}

	inline static public function sound(key:String, ?modsAllowed:Bool = true):Sound
		return returnSound('sounds/$key', modsAllowed);

	inline static public function music(key:String, ?modsAllowed:Bool = true):Sound
		return returnSound('music/$key', modsAllowed);

	static public function inst(song:String, ?modsAllowed:Bool = true):Sound
	{
		var cne = cneAudio(song, 'Inst');
		if (cne != null) return cne;
		return returnSound('${formatToSongPath(song)}/Inst', 'songs', modsAllowed);
	}

	/** CNE mods keep audio in songs/<song>/song/. Returns null when no CNE mod is active or the file is missing. */
	static function cneAudio(song:String, file:String):Sound
	{
		#if sys
		if (!CNEModManager.isActive()) return null;
		var path = backend.psychcne.CNESongConverter.findAudioPath(CNEModManager.modPath(CNEModManager.getActiveMod()), song, file);
		if (path == null) return null;
		if (!currentTrackedSounds.exists(path)) currentTrackedSounds.set(path, loadSoundFile(path));
		return currentTrackedSounds.get(path);
		#else
		return null;
		#end
	}

	static public function voices(song:String, postfix:String = null, ?modsAllowed:Bool = true):Sound
	{
		var cne = cneAudio(song, postfix == null ? 'Voices' : 'Voices-' + postfix);
		if (cne != null) return cne;
		var songKey:String = '${formatToSongPath(song)}/Voices';
		if(postfix != null) songKey += '-' + postfix;
		//trace('songKey test: $songKey');
		return returnSound(songKey, 'songs', modsAllowed, false);
	}

	inline static public function soundRandom(key:String, min:Int, max:Int, ?modsAllowed:Bool = true)
		return sound(key + FlxG.random.int(min, max), modsAllowed);

	public static var currentTrackedAssets:Map<String, FlxGraphic> = [];
	static public function image(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxGraphic
	{
		key = Language.getFileTranslation('images/$key') + '.png';
		var bitmap:BitmapData = null;
		if (currentTrackedAssets.exists(key))
		{
			localTrackedAssets.push(key);
			return currentTrackedAssets.get(key);
		}
		return cacheBitmap(key, parentFolder, bitmap, allowGPU);
	}

	public static function cacheBitmap(key:String, ?parentFolder:String = null, ?bitmap:BitmapData, ?allowGPU:Bool = true):FlxGraphic
	{
		if (bitmap == null)
		{
			var file:String = getPath(key, IMAGE, parentFolder, true);
			#if MODS_ALLOWED
			if (FileSystem.exists(file))
				bitmap = BitmapData.fromFile(file);
			else #end if (OpenFlAssets.exists(file, IMAGE))
				bitmap = OpenFlAssets.getBitmapData(file);

			if (bitmap == null)
			{
				trace('Bitmap not found: $file | key: $key');
				backend.HaxeLog.write('[Paths] Bitmap not found: $file (key: $key)');
				return null;
			}
		}

		if (allowGPU && ClientPrefs.data.cacheOnGPU && bitmap.image != null)
		{
			bitmap.lock();
			if (bitmap.__texture == null)
			{
				bitmap.image.premultiplied = true;
				bitmap.getTexture(FlxG.stage.context3D);
			}
			bitmap.getSurface();
			bitmap.disposeImage();
			bitmap.image.data = null;
			bitmap.image = null;
			bitmap.readable = true;
		}

		var graph:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, key);
		graph.persist = true;
		graph.destroyOnNoUse = false;

		currentTrackedAssets.set(key, graph);
		localTrackedAssets.push(key);
		return graph;
	}

	inline static public function getTextFromFile(key:String, ?ignoreMods:Bool = false):String
	{
		var path:String = getPath(key, TEXT, !ignoreMods);
		#if sys
		return (FileSystem.exists(path)) ? File.getContent(path) : null;
		#else
		return (OpenFlAssets.exists(path, TEXT)) ? Assets.getText(path) : null;
		#end
	}

	inline static public function font(key:String)
	{
		var folderKey:String = Language.getFileTranslation('fonts/$key');
		#if MODS_ALLOWED
		var file:String = modFolders(folderKey);
		if(FileSystem.exists(file)) return file;
		#end
		return 'assets/$folderKey';
	}

	public static function fileExists(key:String, type:AssetType, ?ignoreMods:Bool = false, ?parentFolder:String = null)
	{
		if(fileExistsRaw(key, type, ignoreMods, parentFolder)) return true;

		#if hxdr_libs
		// âm thanh: không có .ogg thì chấp nhận .mp3
		if(type == SOUND && key.endsWith('.$SOUND_EXT'))
		{
			var mp3Key = key.substr(0, key.length - SOUND_EXT.length) + 'mp3';
			var mp3Path = getPath(mp3Key, type, parentFolder, !ignoreMods);
			if(fileExistsRaw(mp3Key, type, ignoreMods, parentFolder) || OpenFlAssets.exists(mp3Path, SOUND)) return true;
		}
		#end
		return false;
	}

	static function fileExistsRaw(key:String, type:AssetType, ?ignoreMods:Bool = false, ?parentFolder:String = null)
	{
		#if MODS_ALLOWED
		if(!ignoreMods)
		{
			var modKey:String = key;
			if(parentFolder == 'songs') modKey = 'songs/$key';

			for(mod in Mods.getGlobalMods())
				if (FileSystem.exists(mods('$mod/$modKey')))
					return true;
				#if linux
				else if (FileSystem.exists(findFile('$mod/$modKey')))
					return true;
				#end

			if (FileSystem.exists(mods(Mods.currentModDirectory + '/' + modKey)) || FileSystem.exists(mods(modKey)))
				return true;
			#if linux
			else if (FileSystem.exists(findFile(modKey)))
				return true;
			#end
		}
		#end
		return (OpenFlAssets.exists(getPath(key, type, parentFolder, false)));
	}

	static public function getAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		var useMod = false;
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);

		var myXml:Dynamic = getPath('images/$key.xml', TEXT, parentFolder, true);
		if(OpenFlAssets.exists(myXml) #if MODS_ALLOWED || (FileSystem.exists(myXml) && (useMod = true)) #end )
		{
			#if MODS_ALLOWED
			return FlxAtlasFrames.fromSparrow(imageLoaded, (useMod ? File.getContent(myXml) : myXml));
			#else
			return FlxAtlasFrames.fromSparrow(imageLoaded, myXml);
			#end
		}
		else
		{
			var myJson:Dynamic = getPath('images/$key.json', TEXT, parentFolder, true);
			if(OpenFlAssets.exists(myJson) #if MODS_ALLOWED || (FileSystem.exists(myJson) && (useMod = true)) #end )
			{
				#if MODS_ALLOWED
				return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, (useMod ? File.getContent(myJson) : myJson));
				#else
				return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, myJson);
				#end
			}
		}
		return getPackerAtlas(key, parentFolder);
	}
	
	static public function getMultiAtlas(keys:Array<String>, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		
		var parentFrames:FlxAtlasFrames = Paths.getAtlas(keys[0].trim());
		if(keys.length > 1)
		{
			var original:FlxAtlasFrames = parentFrames;
			parentFrames = new FlxAtlasFrames(parentFrames.parent);
			parentFrames.addAtlas(original, true);
			for (i in 1...keys.length)
			{
				var extraFrames:FlxAtlasFrames = Paths.getAtlas(keys[i].trim(), parentFolder, allowGPU);
				if(extraFrames != null)
					parentFrames.addAtlas(extraFrames, true);
			}
		}
		return parentFrames;
	}

	inline static public function getSparrowAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		if(key.contains('psychic')) trace(key, parentFolder, allowGPU);
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);
		#if MODS_ALLOWED
		var xmlExists:Bool = false;

		var xml:String = modsXml(key);
		if(FileSystem.exists(xml)) xmlExists = true;

		return FlxAtlasFrames.fromSparrow(imageLoaded, (xmlExists ? File.getContent(xml) : getPath(Language.getFileTranslation('images/$key') + '.xml', TEXT, parentFolder)));
		#else
		return FlxAtlasFrames.fromSparrow(imageLoaded, getPath(Language.getFileTranslation('images/$key') + '.xml', TEXT, parentFolder));
		#end
	}

	inline static public function getPackerAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);
		#if MODS_ALLOWED
		var txtExists:Bool = false;
		
		var txt:String = modsTxt(key);
		if(FileSystem.exists(txt)) txtExists = true;

		return FlxAtlasFrames.fromSpriteSheetPacker(imageLoaded, (txtExists ? File.getContent(txt) : getPath(Language.getFileTranslation('images/$key') + '.txt', TEXT, parentFolder)));
		#else
		return FlxAtlasFrames.fromSpriteSheetPacker(imageLoaded, getPath(Language.getFileTranslation('images/$key') + '.txt', TEXT, parentFolder));
		#end
	}

	inline static public function getAsepriteAtlas(key:String, ?parentFolder:String = null, ?allowGPU:Bool = true):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, parentFolder, allowGPU);
		#if MODS_ALLOWED
		var jsonExists:Bool = false;

		var json:String = modsImagesJson(key);
		if(FileSystem.exists(json)) jsonExists = true;

		return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, (jsonExists ? File.getContent(json) : getPath(Language.getFileTranslation('images/$key') + '.json', TEXT, parentFolder)));
		#else
		return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, getPath(Language.getFileTranslation('images/$key') + '.json', TEXT, parentFolder));
		#end
	}

	inline static public function formatToSongPath(path:String) {
		final invalidChars = ~/[~&;:<>#\s]/g;
		final hideChars = ~/[.,'"%?!]/g;

		return hideChars.replace(invalidChars.replace(path, '-'), '').trim().toLowerCase();
	}

	public static var currentTrackedSounds:Map<String, Sound> = [];

	#if sys
	/**
	 * Tìm file âm thanh thật: ưu tiên .ogg, không có thì thử .mp3 (cần haxelib hxdr_libs).
	 * Trả về null nếu không có file nào. Cache vẫn dùng key .ogg nên mọi nơi khác không cần đổi.
	 */
	public static function resolveSoundFile(key:String, ?path:String, ?modsAllowed:Bool = true, ?oggFile:String = null):String
	{
		if(oggFile == null)
			oggFile = getPath(Language.getFileTranslation(key) + '.$SOUND_EXT', SOUND, path, modsAllowed);
		if(FileSystem.exists(oggFile) || OpenFlAssets.exists(oggFile, SOUND)) return oggFile;

		#if hxdr_libs
		var mp3File:String = getPath(Language.getFileTranslation(key) + '.mp3', SOUND, path, modsAllowed);
		if(FileSystem.exists(mp3File) || OpenFlAssets.exists(mp3File, SOUND)) return mp3File;
		#end
		return null;
	}

	/** Load 1 file âm thanh; .mp3 được decode bằng hxdr_libs (dr_mp3), còn lại dùng Sound.fromFile. */
	public static function loadSoundFile(file:String):Sound
	{
		#if hxdr_libs
		if(file.toLowerCase().endsWith('.mp3'))
		{
			var bytes:Bytes = null;
			try {
				if(OpenFlAssets.exists(file, SOUND) || OpenFlAssets.exists(file))
					bytes = OpenFlAssets.getBytes(file);
				else if(FileSystem.exists(file))
					bytes = File.getBytes(file);
			} catch(e:Dynamic) {}

			if(bytes != null)
			{
				var buffer = hxdr_libs.Mp3.fromBytes(bytes);
				if(buffer != null && buffer.data != null && buffer.data.length > 0)
					return Sound.fromAudioBuffer(buffer);
			}

			return Sound.fromAudioBuffer(hxdr_libs.Mp3.fromFile(file));
		}
		#end
		return Sound.fromFile(file);
	}
	#end

	public static function returnSound(key:String, ?path:String, ?modsAllowed:Bool = true, ?beepOnNull:Bool = true)
	{
		var file:String = getPath(Language.getFileTranslation(key) + '.$SOUND_EXT', SOUND, path, modsAllowed);

		//trace('precaching sound: $file');
		if(!currentTrackedSounds.exists(file))
		{
			#if sys
			var realFile:String = resolveSoundFile(key, path, modsAllowed, file);
			if(realFile != null)
				currentTrackedSounds.set(file, loadSoundFile(realFile));
			#else
			if(OpenFlAssets.exists(file, SOUND))
				currentTrackedSounds.set(file, OpenFlAssets.getSound(file));
			#end
			else if(beepOnNull)
			{
				trace('SOUND NOT FOUND: $key, PATH: $path');
				FlxG.log.error('SOUND NOT FOUND: $key, PATH: $path');
				return FlxAssets.getSound('flixel/sounds/beep');
			}
		}
		localTrackedAssets.push(file);
		return currentTrackedSounds.get(file);
	}

	#if MODS_ALLOWED
	// ===== MULTI MOD FOLDERS =====
	// Danh sách các thư mục root mod (có thể thêm mods3, mods4...)
	public static var modRootDirs:Array<String> = ['mods', 'mods1', 'mods2'];
	// Thư mục root hiện đang active (index trong modRootDirs)
	public static var currentModRoot:String = 'mods';

	inline static public function mods(key:String = '')
	{
		if (CNEModManager.isActive())
			return CNEModManager.modPath(CNEModManager.getActiveMod()) + key;
		return #if android StorageUtil.getExternalStorageDirectory() + #else Sys.getCwd() + #end currentModRoot + '/' + key;
	}

	// Trả về root path hiện tại (không có key)
	inline static public function modsRoot():String
		return #if android StorageUtil.getExternalStorageDirectory() + #else Sys.getCwd() + #end currentModRoot + '/';

	// Trả về root path theo tên
	inline static public function modsRootByName(root:String):String
		return #if android StorageUtil.getExternalStorageDirectory() + #else Sys.getCwd() + #end root + '/';

	// Switch root mod
	public static function switchModRoot(newRoot:String):Void
	{
		if (modRootDirs.contains(newRoot) && currentModRoot != newRoot)
		{
			currentModRoot = newRoot;
			// Force parseList/updateModList đọc lại modsList.txt của root mới
			Mods.updatedOnState = false;
			#if LUA_ALLOWED
			// Global mods cũng phải theo list của root mới
			Mods.pushGlobalMods();
			#end
			// Persist để engine nhớ root sau khi thoát game
			try {
				FlxG.save.data.modRoot = newRoot;
				FlxG.save.flush();
			} catch(e:Dynamic) trace(e);
		}
	}

	// Gọi lúc boot (sau FlxG.save.bind, trước Mods.loadTopMod)
	public static function restoreModRoot():Void
	{
		try {
			var saved:Dynamic = FlxG.save.data != null ? FlxG.save.data.modRoot : null;
			if(saved != null && modRootDirs.contains(Std.string(saved)))
			{
				currentModRoot = Std.string(saved);
				trace('[Mods] Restored mod root: $currentModRoot');
			}
		} catch(e:Dynamic) trace(e);
	}

	inline static public function modsJson(key:String)
		return modFolders('data/' + key + '.json');

	inline static public function modsVideo(key:String)
		return modFolders('videos/' + key + '.' + VIDEO_EXT);

	inline static public function modsSounds(path:String, key:String)
		return modFolders(path + '/' + key + '.' + SOUND_EXT);

	inline static public function modsImages(key:String)
		return modFolders('images/' + key + '.png');

	inline static public function modsXml(key:String)
		return modFolders('images/' + key + '.xml');

	inline static public function modsTxt(key:String)
		return modFolders('images/' + key + '.txt');

	inline static public function modsImagesJson(key:String)
		return modFolders('images/' + key + '.json');

	static public function modFolders(key:String)
	{
		// CNE mode resolves assets only from the selected modsCNE folder.
		if (CNEModManager.isActive())
		{
			var cneFile:String = CNEModManager.modPath(CNEModManager.getActiveMod()) + key;
			if (FileSystem.exists(cneFile)) return cneFile;
			return CNEModManager.modPath(CNEModManager.getActiveMod()) + key;
		}

		// 1. Check currentModDirectory trong TẤT CẢ root dirs
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			for (root in modRootDirs)
			{
				var fileToCheck:String = modsRootByName(root) + Mods.currentModDirectory + '/' + key;
				if(FileSystem.exists(fileToCheck))
					return fileToCheck;
			}
		}

		// 2. Check global mods trong TẤT CẢ root dirs
		for(mod in Mods.getGlobalMods())
		{
			for (root in modRootDirs)
			{
				var fileToCheck:String = modsRootByName(root) + mod + '/' + key;
				if(FileSystem.exists(fileToCheck))
					return fileToCheck;
			}
		}

		// 3. Fallback: currentModDirectory trong root hiện tại
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			var fileToCheck:String = mods(Mods.currentModDirectory + '/' + key);
			if(FileSystem.exists(fileToCheck))
				return fileToCheck;
		}

		// 4. Fallback cuối
		return mods(key);
	}

	#if linux
	static function findFile(key:String):String {
		var targetParts:Array<String> = key.replace('\\', '/').split('/');
		if (targetParts.length == 0) return null;

		var baseDir:String = targetParts.shift();
		var searchDirs:Array<String> = [
			mods(Mods.currentModDirectory + '/' + baseDir),
			mods(baseDir)
		];

		for (part in targetParts) {
			if (part == '') continue;

			var nextDir:String = findNodeInDirs(searchDirs, part);
			if (nextDir == null) {
				return null;
			}

			searchDirs = [nextDir];
		}

		return searchDirs[0];
	}

	static function findNodeInDirs(dirs:Array<String>, key:String):String {
		for (dir in dirs) {
			var node:String = findNode(dir, key);
			if (node != null) {
				return dir + '/' + node;
			}
		}
		return null;
	}

	static function findNode(dir:String, key:String):String {
		try {
			var allFiles:Array<String> = Paths.readDirectory(dir);
			var fileMap:Map<String, String> = new Map();

			for (file in allFiles) {
				fileMap.set(file.toLowerCase(), file);
			}

			return fileMap.get(key.toLowerCase());
		} catch (e:Dynamic) {
			return null;
		}
	}
	#end
	#end

	#if flxanimate
	public static function loadAnimateAtlas(spr:FlxAnimate, folderOrImg:Dynamic, spriteJson:Dynamic = null, animationJson:Dynamic = null)
	{
		var changedAnimJson = false;
		var changedAtlasJson = false;
		var changedImage = false;
		
		if(spriteJson != null)
		{
			changedAtlasJson = true;
			spriteJson = File.getContent(spriteJson);
		}

		if(animationJson != null) 
		{
			changedAnimJson = true;
			animationJson = File.getContent(animationJson);
		}

		// is folder or image path
		if(Std.isOfType(folderOrImg, String))
		{
			var originalPath:String = folderOrImg;
			for (i in 0...10)
			{
				var st:String = '$i';
				if(i == 0) st = '';

				if(!changedAtlasJson)
				{
					spriteJson = getTextFromFile('images/$originalPath/spritemap$st.json');
					if(spriteJson != null)
					{
						//trace('found Sprite Json');
						changedImage = true;
						changedAtlasJson = true;
						folderOrImg = image('$originalPath/spritemap$st');
						break;
					}
				}
				else if(fileExists('images/$originalPath/spritemap$st.png', IMAGE))
				{
					//trace('found Sprite PNG');
					changedImage = true;
					folderOrImg = image('$originalPath/spritemap$st');
					break;
				}
			}

			if(!changedImage)
			{
				//trace('Changing folderOrImg to FlxGraphic');
				changedImage = true;
				folderOrImg = image(originalPath);
			}

			if(!changedAnimJson)
			{
				//trace('found Animation Json');
				changedAnimJson = true;
				animationJson = getTextFromFile('images/$originalPath/Animation.json');
			}
		}

		//trace(folderOrImg);
		//trace(spriteJson);
		//trace(animationJson);
		spr.loadAtlasEx(folderOrImg, spriteJson, animationJson);
	}
	#end

	public static function readDirectory(directory:String):Array<String>
	{
		#if MODS_ALLOWED
		return FileSystem.readDirectory(directory);
		#else
		var dirs:Array<String> = [];
		for(dir in Assets.list().filter(folder -> folder.startsWith(directory)))
		{
			@:privateAccess
			for(library in lime.utils.Assets.libraries.keys())
			{
				if(library != 'default' && Assets.exists('$library:$dir') && (!dirs.contains('$library:$dir') || !dirs.contains(dir)))
					dirs.push('$library:$dir');
				else if(Assets.exists(dir) && !dirs.contains(dir))
					dirs.push(dir);
			}
		}
		return dirs.map(dir -> dir.substr(dir.lastIndexOf("/") + 1));
		#end
	}
}
