package backend;

import flixel.FlxState;
import backend.PsychCamera;
import backend.ui.PsychUIBox;
import backend.Mods;
import psychlua.LuaUtils;
#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
import psychlua.PsychGlobalScript;
import psychlua.StateScriptManager;
#end
#if LUA_ALLOWED
import psychlua.FunkinLua;
#end
#if HSCRIPT_ALLOWED
import psychlua.HScript;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
import psychlua.HScript.HScriptInfos;
#end

class MusicBeatState extends FlxState
{
	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end
	#if HSCRIPT_ALLOWED public var hscriptArray:Array<HScript> = []; #end

	private var curSection:Int = 0;
	private var stepsToDo:Int = 0;

	private var curStep:Int = 0;
	private var curBeat:Int = 0;

	private var curDecStep:Float = 0;
	private var curDecBeat:Float = 0;
	public var controls(get, never):Controls;
	private function get_controls()
	{
		return Controls.instance;
	}

	public var touchPad:TouchPad;
	public var touchPadCam:FlxCamera;
	public var mobileControls:IMobileControls;
	public var mobileControlsCam:FlxCamera;

	public function addTouchPad(DPad:String, Action:String)
	{
		touchPad = new TouchPad(DPad, Action);
		MobileData.applyStateDPadLayout(Type.getClassName(Type.getClass(this)), touchPad);
		add(touchPad);
	}

	public function removeTouchPad()
	{
		if (touchPad != null)
		{
			remove(touchPad);
			touchPad = FlxDestroyUtil.destroy(touchPad);
		}

		if(touchPadCam != null)
		{
			FlxG.cameras.remove(touchPadCam);
			touchPadCam = FlxDestroyUtil.destroy(touchPadCam);
		}
	}

	public function addMobileControls(defaultDrawTarget:Bool = false):Void
	{
		var extraMode = MobileData.extraActions.get(ClientPrefs.data.extraButtons);

		switch (MobileData.mode)
		{
			case 0: // RIGHT_FULL
				mobileControls = new TouchPad('RIGHT_FULL', 'NONE', extraMode);
			case 1: // LEFT_FULL
				mobileControls = new TouchPad('LEFT_FULL', 'NONE', extraMode);
			case 2: // CUSTOM
				mobileControls = MobileData.getTouchPadCustom(new TouchPad('RIGHT_FULL', 'NONE', extraMode));
			case 3: // HITBOX
				mobileControls = new Hitbox(extraMode);
		}

		mobileControls.instance = MobileData.setButtonsColors(mobileControls.instance);
		if (Std.isOfType(mobileControls.instance, TouchPad))
			MobileData.applyStateDPadLayout(Type.getClassName(Type.getClass(this)) + '#MobileControls', cast mobileControls.instance);
		mobileControlsCam = new FlxCamera();
		mobileControlsCam.bgColor.alpha = 0;
		FlxG.cameras.add(mobileControlsCam, defaultDrawTarget);

		mobileControls.instance.cameras = [mobileControlsCam];
		mobileControls.instance.visible = false;
		add(mobileControls.instance);
	}

	public function removeMobileControls()
	{
		if (mobileControls != null)
		{
			remove(mobileControls.instance);
			mobileControls.instance = FlxDestroyUtil.destroy(mobileControls.instance);
			mobileControls = null;
		}

		if (mobileControlsCam != null)
		{
			FlxG.cameras.remove(mobileControlsCam);
			mobileControlsCam = FlxDestroyUtil.destroy(mobileControlsCam);
		}
	}

	public function addTouchPadCamera(defaultDrawTarget:Bool = false):Void
	{
		if (touchPad != null)
		{
			touchPadCam = new FlxCamera();
			touchPadCam.bgColor.alpha = 0;
			FlxG.cameras.add(touchPadCam, defaultDrawTarget);
			touchPad.cameras = [touchPadCam];
		}
	}

	override function destroy()
	{
		removeTouchPad();
		removeMobileControls();
		FunkyMode.clearCache();

		#if LUA_ALLOWED
		for (lua in luaArray)
		{
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = null;
		FunkinLua.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		for (script in hscriptArray)
			if(script != null)
			{
				if(script.exists('onDestroy')) script.call('onDestroy');
				script.destroy();
			}
		hscriptArray = null;
		#end

		super.destroy();
	}

	var _psychCameraInitialized:Bool = false;
	public static var cursorBmp:openfl.display.BitmapData = null;
	public var cursorIndicator:flixel.FlxSprite;

	public var variables:Map<String, Dynamic> = new Map<String, Dynamic>();

	/** Returns an editor UI box by its field name (for example: UI_box). */
	public function getEditorUIBox(boxField:String):PsychUIBox
	{
		if (boxField == null || boxField.length < 1 || !Reflect.hasField(this, boxField)) return null;
		var value:Dynamic = Reflect.field(this, boxField);
		return Std.isOfType(value, PsychUIBox) ? cast value : null;
	}

	/** Adds a tab to any editor PsychUIBox. Returns false when the box or tab is invalid. */
	public function addEditorExtensionTab(boxField:String, tabName:String):Bool
	{
		var box:PsychUIBox = getEditorUIBox(boxField);
		if (box == null || tabName == null || tabName.trim().length < 1 || box.getTab(tabName) != null) return false;
		box.addTab(tabName);
		return true;
	}

	/** Adds a control to a tab in any editor PsychUIBox. */
	public function addEditorExtensionControlTo(boxField:String, tabName:String, control:Dynamic):Bool
	{
		var box:PsychUIBox = getEditorUIBox(boxField);
		if (box == null || control == null || tabName == null) return false;
		var tab = box.getTab(tabName);
		if (tab == null || tab.menu == null) return false;
		tab.menu.add(control);
		return true;
	}

	/** Reads an editor field by name. Prefer editor-specific public APIs when available. */
	public function getEditorField(fieldName:String):Dynamic
	{
		if (fieldName == null || !Reflect.hasField(this, fieldName)) return null;
		return Reflect.getProperty(this, fieldName);
	}

	/** Writes an existing editor field. Returns false for unknown fields. */
	public function setEditorField(fieldName:String, value:Dynamic, markDirty:Bool = true):Bool
	{
		if (fieldName == null || !Reflect.hasField(this, fieldName)) return false;
		try
		{
			Reflect.setProperty(this, fieldName, value);
			if (markDirty) markEditorDirty();
			return true;
		}
		catch (e:Dynamic)
		{
			return false;
		}
	}

	/** Marks an editor's unsavedProgress flag when that editor uses one. */
	public function markEditorDirty():Bool
	{
		if (!Reflect.hasField(this, 'unsavedProgress')) return false;
		Reflect.setProperty(this, 'unsavedProgress', true);
		return true;
	}

	/** Lets extensions notify other global scripts about editor-specific actions. */
	public function notifyEditorExtensionEvent(eventName:String, data:Dynamic = null):Void
	{
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		PsychGlobalScript.notifyEditorEvent('onEditorEvent', this, {event: eventName, data: data});
		#end
	}

	/** Called by supported Editors immediately before serializing their save data. */
	public function notifyEditorSave(data:Dynamic = null):Void
	{
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		PsychGlobalScript.notifyEditorEvent('onEditorSave', this, data);
		#end
	}

	public static function getVariables()
		return getState().variables;

	override function create() {
		var skip:Bool = FlxTransitionableState.skipNextTransOut;
		#if MODS_ALLOWED Mods.updatedOnState = false; #end

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		PsychGlobalScript.init();
		var stateName:String = Type.getClassName(Type.getClass(this));
		PsychGlobalScript.notifyStateSwitch(stateName);
		if (stateName != null && stateName.indexOf('states.editors.') == 0)
			PsychGlobalScript.notifyEditorEvent('onEditorReady', this, null);
		#end

		if(!_psychCameraInitialized) initPsychCamera();

		// Tạo cursor indicator nếu chưa có
		if (cursorBmp != null && cursorIndicator == null)
		{
			cursorIndicator = new flixel.FlxSprite(FlxG.width - 40, FlxG.height - 50);
			cursorIndicator.loadGraphic(cursorBmp.clone());
			cursorIndicator.scrollFactor.set();
			cursorIndicator.alpha = 0.8;
			cursorIndicator.visible = false;
			add(cursorIndicator);
		}

		super.create();

		if(!skip) {
			openSubState(new CustomFadeTransition(0.5, true));
		}
		FlxTransitionableState.skipNextTransOut = false;
		timePassedOnState = 0;
	}

	public function initPsychCamera():PsychCamera
	{
		var camera = new PsychCamera();
		FlxG.cameras.reset(camera);
		FlxG.cameras.setDefaultDrawTarget(camera, true);
		_psychCameraInitialized = true;
		//trace('initialized psych camera ' + Sys.cpuTime());

		// Tạo cursor indicator (chỉ 1 lần)
		if (cursorBmp == null)
		{
			cursorBmp = new openfl.display.BitmapData(20, 20, true, 0);
			var shape = new openfl.display.Shape();
			shape.graphics.beginFill(0xFFFFFF);
			shape.graphics.moveTo(0, 0); shape.graphics.lineTo(16, 10);
			shape.graphics.lineTo(5, 10); shape.graphics.lineTo(5, 18); shape.graphics.lineTo(0, 13);
			shape.graphics.endFill();
			shape.graphics.lineStyle(1, 0x000000);
			shape.graphics.moveTo(0, 0); shape.graphics.lineTo(16, 10);
			shape.graphics.lineTo(5, 10); shape.graphics.lineTo(5, 18);
			shape.graphics.lineTo(0, 13); shape.graphics.lineTo(0, 0);
			cursorBmp.draw(shape);
		}

		return camera;
	}

	public static var timePassedOnState:Float = 0;
	override function update(elapsed:Float)
	{
		// Crash Handler: switch state an toàn từ error callback
		if (CrashHandler.checkPendingCrash)
			CrashHandler.processPendingCrash();

		// Cursor indicator nhấp nháy khi có UI interactive
		if (cursorIndicator != null)
		{
			cursorIndicator.visible = FlxG.mouse.visible;
			if (cursorIndicator.visible)
				cursorIndicator.alpha = 0.4 + Math.abs(Math.sin(FlxG.game.ticks / 500.0)) * 0.6;
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		if (PsychGlobalScript.instance != null)
		{
			PsychGlobalScript.instance.callOnScripts('onUpdate', [elapsed]);
			var currentName:String = Type.getClassName(Type.getClass(this));
			if (currentName != null && currentName.indexOf('states.editors.') == 0)
				PsychGlobalScript.notifyEditorEvent('onEditorUpdate', this, elapsed);
		}
		#end
		//everyStep();
		var oldStep:Int = curStep;
		timePassedOnState += elapsed;

		// Funky Mode: auto track beat từ menu music (bỏ qua PlayState)
		FunkyMode.autoTrackMusic();

		updateCurStep();
		updateBeat();

		if (oldStep != curStep)
		{
			if(curStep > 0)
				stepHit();

			if(PlayState.SONG != null)
			{
				if (oldStep < curStep)
					updateSection();
				else
					rollbackSection();
			}
		}

		if(FlxG.save.data != null) FlxG.save.data.fullscreen = FlxG.fullscreen;
		
		stagesFunc(function(stage:BaseStage) {
			stage.update(elapsed);
		});

		super.update(elapsed);
	}

	private function updateSection():Void
	{
		if(stepsToDo < 1) stepsToDo = Math.round(getBeatsOnSection() * 4);
		while(curStep >= stepsToDo)
		{
			curSection++;
			var beats:Float = getBeatsOnSection();
			stepsToDo += Math.round(beats * 4);
			sectionHit();
		}
	}

	private function rollbackSection():Void
	{
		if(curStep < 0) return;

		var lastSection:Int = curSection;
		curSection = 0;
		stepsToDo = 0;
		for (i in 0...PlayState.SONG.notes.length)
		{
			if (PlayState.SONG.notes[i] != null)
			{
				stepsToDo += Math.round(getBeatsOnSection() * 4);
				if(stepsToDo > curStep) break;
				
				curSection++;
			}
		}

		if(curSection > lastSection) sectionHit();
	}

	private function updateBeat():Void
	{
		curBeat = Math.floor(curStep / 4);
		curDecBeat = curDecStep/4;
	}

	private function updateCurStep():Void
	{
		var lastChange = Conductor.getBPMFromSeconds(Conductor.songPosition);

		var shit = ((Conductor.songPosition - ClientPrefs.data.noteOffset) - lastChange.songTime) / lastChange.stepCrochet;
		curDecStep = lastChange.stepTime + shit;
		curStep = lastChange.stepTime + Math.floor(shit);
	}

	public static function switchState(nextState:FlxState = null) {
		if(nextState == null) nextState = FlxG.state;
		#if (MODS_ALLOWED && (LUA_ALLOWED || HSCRIPT_ALLOWED))
		if (nextState != FlxG.state)
		{
			var requestedName:String = Type.getClassName(Type.getClass(nextState));
			nextState = StateScriptManager.resolveState(nextState);
			var resolvedName:String = Type.getClassName(Type.getClass(nextState));
			if (requestedName != resolvedName)
				trace('[MusicBeatState] state switch ' + requestedName + ' -> ' + resolvedName);
		}
		#end
		if(nextState == FlxG.state)
		{
			resetState();
			return;
		}

		if(FlxTransitionableState.skipNextTransIn) FlxG.switchState(nextState);
		else startTransition(nextState);
		FlxTransitionableState.skipNextTransIn = false;
	}

	public static function resetState() {
		if(FlxTransitionableState.skipNextTransIn) FlxG.resetState();
		else startTransition();
		FlxTransitionableState.skipNextTransIn = false;
	}

	// Custom made Trans in
	public static function startTransition(nextState:FlxState = null)
	{
		if(nextState == null)
			nextState = FlxG.state;

		FlxG.state.openSubState(new CustomFadeTransition(0.5, false));
		if(nextState == FlxG.state)
			CustomFadeTransition.finishCallback = function() FlxG.resetState();
		else
			CustomFadeTransition.finishCallback = function() FlxG.switchState(nextState);
	}

	public static function getState():MusicBeatState {
		return cast (FlxG.state, MusicBeatState);
	}

	public function stepHit():Void
	{
		stagesFunc(function(stage:BaseStage) {
			stage.curStep = curStep;
			stage.curDecStep = curDecStep;
			stage.stepHit();
		});

		if (curStep % 4 == 0)
			beatHit();
	}

	public var stages:Array<BaseStage> = [];
	public function beatHit():Void
	{
		//trace('Beat: ' + curBeat);
		stagesFunc(function(stage:BaseStage) {
			stage.curBeat = curBeat;
			stage.curDecBeat = curDecBeat;
			stage.beatHit();
		});

		// Funky Mode: bop HUD/menu members theo beat (chỉ ngoài PlayState)
		if (FunkyMode.shouldBop())
			FunkyMode.bopMembers(members);
	}

	public function sectionHit():Void
	{
		//trace('Section: ' + curSection + ', Beat: ' + curBeat + ', Step: ' + curStep);
		stagesFunc(function(stage:BaseStage) {
			stage.curSection = curSection;
			stage.sectionHit();
		});
	}

	function stagesFunc(func:BaseStage->Void)
	{
		for (stage in stages)
			if(stage != null && stage.exists && stage.active)
				func(stage);
	}

	function getBeatsOnSection()
	{
		var val:Null<Float> = 4;
		if(PlayState.SONG != null && PlayState.SONG.notes[curSection] != null) val = PlayState.SONG.notes[curSection].sectionBeats;
		return val == null ? 4 : val;
	}

	#if HSCRIPT_ALLOWED
	public function initHScript(file:String)
	{
		var newScript:HScript = null;
		try
		{
			newScript = new HScript(null, file);
			if (newScript.exists('onCreate')) newScript.call('onCreate');
			trace('initialized hscript interp successfully: $file');
			hscriptArray.push(newScript);
		}
		catch(e:IrisError)
		{
			var pos:HScriptInfos = cast {fileName: file, showLine: false};
			Iris.error(Printer.errorToString(e, false), pos);
			var newScript:HScript = cast (Iris.instances.get(file), HScript);
			if(newScript != null)
				newScript.destroy();
		}
	}
	#end

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		if(result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var arr:Array<FunkinLua> = [];
		for (script in luaArray)
		{
			if(script.closed)
			{
				arr.push(script);
				continue;
			}

			if(exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;

			if(script.closed) arr.push(script);
		}

		if(arr.length > 0)
			for (script in arr)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = new Array();
		if(excludeValues == null) excludeValues = new Array();
		excludeValues.push(LuaUtils.Function_Continue);

		var len:Int = hscriptArray.length;
		if (len < 1)
			return returnVal;

		for(script in hscriptArray)
		{
			@:privateAccess
			if(script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
				continue;

			var callValue = script.call(funcToCall, args);
			if(callValue != null)
			{
				var myValue:Dynamic = callValue.returnValue;

				if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
				{
					returnVal = myValue;
					break;
				}

				if(myValue != null && !excludeValues.contains(myValue))
					returnVal = myValue;
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		if(exclusions == null) exclusions = [];
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in luaArray) {
			if(exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in hscriptArray) {
			if(exclusions.contains(script.origin))
				continue;

			script.set(variable, arg);
		}
		#end
	}
}
