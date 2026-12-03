package backend.ui;

import haxe.ds.ObjectMap;
import flixel.FlxBasic;

typedef UIStyleData = {
	var bgColor:FlxColor;
	var textColor:FlxColor;
	var bgAlpha:Float;
}

class PsychUIBox extends FlxSpriteGroup
{
	public static final CLICK_EVENT = "uibox_click";
	public static final MINIMIZE_EVENT = "uibox_minimize"; //called on both minimizing and maximizing
	public static final DRAG_EVENT = "uibox_drag";
	public static final DROP_EVENT = "uibox_drop";
	public var tabs(default, null):Array<PsychUITab> = [];
	
	public var selectedTab(default, set):PsychUITab = null;
	public var selectedIndex(default, set):Int = -1;
	public var selectedName(default, set):String = null;

	public var bg:FlxSprite;
	public var resizeHandle:FlxSprite; //corner handle: drag to resize the box
	var _resizing:Bool = false;
	var _resizeStartPos:FlxPoint;
	var _resizeStartW:Float = 0;
	var _resizeStartH:Float = 0;
	public static final RESIZE_HANDLE_SIZE:Int = 14;

	public var selectedStyle:UIStyleData = {
		bgColor: FlxColor.WHITE,
		textColor: FlxColor.BLACK,
		bgAlpha: 1
	};
	public var hoverStyle:UIStyleData = {
		bgColor: FlxColor.WHITE,
		textColor: FlxColor.BLACK,
		bgAlpha: 0.6
	};
	public var unselectedStyle:UIStyleData = {
		bgColor: FlxColor.BLACK,
		textColor: FlxColor.WHITE,
		bgAlpha: 0.6
	};

	public var canMove:Bool = true;
	public var canMinimize(default, set):Bool = true;
	public var isMinimized(default, set):Bool = false;
	public var minimizeOnFocusLost:Bool = false;

	public function new(x:Float, y:Float, width:Int, height:Int, tabs:Array<String> = null)
	{
		super(x, y);
		
		bg = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		bg.color = FlxColor.BLACK;
		bg.alpha = 0.6;
		add(bg);

		resizeHandle = new FlxSprite().makeGraphic(RESIZE_HANDLE_SIZE, RESIZE_HANDLE_SIZE, FlxColor.WHITE);
		resizeHandle.alpha = 0.7;
		add(resizeHandle);

		if(tabs != null)
		{
			for (tab in tabs)
			{
				var createdTab:PsychUITab = new PsychUITab(tab);
				this.tabs.push(createdTab);
				add(createdTab);
			}
		}

		resize(width, height);
		selectedIndex = 0;
		forceCheckNext = true;
	}

	var _draggingPos:FlxPoint;
	var _draggingPoint:FlxPoint;
	var _pressedBox:Bool = false;
	var _draggingBox:Bool = false;
	var _lastTab:PsychUITab;
	var _lastClick:Float = 0;

	public var forceCheckNext:Bool = false;
	public var broadcastBoxEvents:Bool = true;
	override function update(elapsed:Float)
	{
		super.update(elapsed);

		_lastClick += elapsed;

		positionHandle();
		if(_resizing)
		{
			if(FlxG.mouse.pressed)
			{
				var p:FlxPoint = FlxG.mouse.getPositionInCameraView(camera);
				var newW:Float = Math.max(160, _resizeStartW + (p.x - _resizeStartPos.x));
				var newH:Float = Math.max(60, _resizeStartH + (p.y - _resizeStartPos.y));
				resize(Std.int(newW), Std.int(newH));
			}
			else _resizing = false;
			return;
		}
		if(!isMinimized && FlxG.mouse.justPressed && FlxG.mouse.overlaps(resizeHandle, camera))
		{
			_resizing = true;
			_resizeStartPos = FlxG.mouse.getPositionInCameraView(camera);
			_resizeStartW = bg.width;
			_resizeStartH = bg.height;
			_pressedBox = false;
			return;
		}
		if(!FlxG.mouse.released && _draggingBox && canMove)
		{
			var newPoint:FlxPoint = FlxG.mouse.getPositionInCameraView(camera);
			setPosition(_draggingPos.x - (_draggingPoint.x - newPoint.x), _draggingPos.y - (_draggingPoint.y - newPoint.y));
		}
		else
		{
			var wasDragging:Bool = _draggingBox;
			_draggingPos = null;
			_draggingPoint = null;
			_draggingBox = false;
			if(FlxG.mouse.released)
			{
				if(_pressedBox) forceCheckNext = true;
				_pressedBox = false;
			}
			if(wasDragging && broadcastBoxEvents) PsychUIEventHandler.event(DROP_EVENT, this);
		}

		for (tab in tabs)
		{
			tab.scrollFactor.set(scrollFactor.x, scrollFactor.y);
			tab.text.scrollFactor.set(scrollFactor.x, scrollFactor.y);
		}

		var _ignoreTabUpdate:Bool = false;
		if(forceCheckNext || FlxG.mouse.justMoved || FlxG.mouse.justPressed || FlxG.mouse.justReleased)
		{
			forceCheckNext = false;
			for (tab in tabs)
			{
				if(FlxG.mouse.overlaps(tab, camera))
				{
					tab.color = hoverStyle.bgColor;
					tab.alpha = hoverStyle.bgAlpha;
					tab.text.color = hoverStyle.textColor;
	
					if(FlxG.mouse.justPressed)
						_pressedBox = true;

					if(!_draggingBox && canMove && _pressedBox && FlxG.mouse.pressed && (Math.abs(FlxG.mouse.deltaScreenX) > 1 || Math.abs(FlxG.mouse.deltaScreenY) > 1))
					{
						_draggingPos = FlxPoint.weak(x, y);
						_draggingPoint = FlxG.mouse.getPositionInCameraView(camera);
						_draggingBox = true;
						if(broadcastBoxEvents) PsychUIEventHandler.event(DRAG_EVENT, this);
					}
					
					if(FlxG.mouse.justReleased && canMinimize && _lastClick < 0.15 && selectedTab == tab && _lastTab == selectedTab)
					{
						_ignoreTabUpdate = true;
						isMinimized = !isMinimized;
						_lastClick = 0;
						//trace('do minimize: $isMinimized');
					}
					
					if(FlxG.mouse.justPressed)
					{
						if(selectedTab != tab)
						{
							isMinimized = false;
							_ignoreTabUpdate = true;
						}
						_lastTab = selectedTab;
						selectedTab = tab;
						_lastClick = 0;
						if(broadcastBoxEvents) PsychUIEventHandler.event(CLICK_EVENT, this);
					}
					else if(selectedTab != tab) continue;
				}
				
				var style:UIStyleData = (selectedTab == tab) ? selectedStyle : unselectedStyle;
				tab.color = style.bgColor;
				tab.alpha = style.bgAlpha;
				tab.text.color = style.textColor;
			}
		}

		if(_ignoreTabUpdate)
		{
			if(broadcastBoxEvents)
				PsychUIEventHandler.event(MINIMIZE_EVENT, this);
		}
		else if(selectedTab != null && !isMinimized)
			selectedTab.updateMenu(this, elapsed);

		if(minimizeOnFocusLost && FlxG.mouse.justPressed && !isMinimized && !FlxG.mouse.overlaps(bg, camera))
		{
			isMinimized = true;
			if(broadcastBoxEvents)
				PsychUIEventHandler.event(MINIMIZE_EVENT, this);
		}
	}

	override function set_cameras(v:Array<FlxCamera>)
	{
		for (tab in tabs) tab.cameras = v;
		return super.set_cameras(v);
	}

	override function set_camera(v:FlxCamera)
	{
		for (tab in tabs) tab.camera = v;
		return super.set_camera(v);
	}
			
	override function draw()
	{
		super.draw();

		if(selectedTab != null && !isMinimized)
			selectedTab.drawMenu(this);
	}

	override function destroy()
	{
		tabs = null;
		selectedTab = null;
		super.destroy();
	}

	public function addTab(name:String)
	{
		var createdTab:PsychUITab = new PsychUITab(name);
		tabs.push(createdTab);
		add(createdTab);
		updateTabs();

		if(selectedTab == null)
			selectedTab = createdTab;
	}

	public var tabHeight:Int = 20;
	public function updateTabs()
	{
		var wid:Int = Std.int(bg.width / tabs.length);
		for (num => tab in tabs)
		{
			tab.x = x + wid * num;
			tab.resize(wid, tabHeight);
			tab.cameras = cameras;
		}
	}

	var _originalHeight:Int = 0;
	var _originalWidth:Int = 0;
	var _baseWidth:Float = 0;
	var _baseHeight:Float = 0;
	var _resizeObjectData:ObjectMap<FlxBasic, {x:Float, y:Float, scaleX:Float, scaleY:Float}> = new ObjectMap();

	function captureResizeObjects(group:FlxTypedGroup<Dynamic>):Void
	{
		if (group == null || group.members == null) return;
		for (item in group.members)
		{
			if (item == null) continue;
			if (Reflect.hasField(item, "x") && Reflect.hasField(item, "y") && !_resizeObjectData.exists(item))
			{
				var scale:Dynamic = Reflect.field(item, "scale");
				_resizeObjectData.set(item, {
					x: Reflect.field(item, "x"), y: Reflect.field(item, "y"),
					scaleX: scale != null ? scale.x : 1, scaleY: scale != null ? scale.y : 1
				});
			}
			if (Std.isOfType(item, FlxTypedGroup)) captureResizeObjects(cast item);
		}
	}

	function applyResizeObjects(group:FlxTypedGroup<Dynamic>, scaleX:Float, scaleY:Float):Void
	{
		if (group == null || group.members == null) return;
		for (item in group.members)
		{
			if (item == null) continue;
			var data = _resizeObjectData.get(item);
			if (data == null && Reflect.hasField(item, "x") && Reflect.hasField(item, "y"))
			{
				var scale:Dynamic = Reflect.field(item, "scale");
				data = {x: Reflect.field(item, "x"), y: Reflect.field(item, "y"),
					scaleX: scale != null ? scale.x : 1, scaleY: scale != null ? scale.y : 1};
				_resizeObjectData.set(item, data);
			}
			if (data != null)
			{
				Reflect.setField(item, "x", data.x * scaleX);
				Reflect.setField(item, "y", data.y * scaleY);
			}
			if (!Std.isOfType(item, FlxTypedGroup) && Std.isOfType(item, FlxSprite) && data != null)
			{
				var spr:FlxSprite = cast item;
				spr.scale.set(data.scaleX * scaleX, data.scaleY * scaleY);
				spr.updateHitbox();
			}
			if (Std.isOfType(item, FlxTypedGroup)) applyResizeObjects(cast item, scaleX, scaleY);
		}
	}
	public function resize(width:Int, height:Int)
	{
		if (bg == null) return;
		if (_baseWidth <= 0) _baseWidth = width;
		if (_baseHeight <= 0) _baseHeight = height;
		var scaleX:Float = width / _baseWidth;
		var scaleY:Float = height / _baseHeight;
		for (tab in tabs)
		{
			captureResizeObjects(cast tab.menu);
			applyResizeObjects(cast tab.menu, scaleX, scaleY);
			tab.text.scale.set(scaleX, scaleY);
			tab.text.updateHitbox();
		}
		_originalHeight = height;
		_originalWidth = width;
		bg.setGraphicSize(width, height);
		bg.updateHitbox();
		updateTabs();
		positionHandle();
	}

	public function positionHandle()
	{
		if(resizeHandle == null || bg == null) return;
		resizeHandle.setPosition(x + bg.width - RESIZE_HANDLE_SIZE, y + bg.height - RESIZE_HANDLE_SIZE);
		resizeHandle.visible = !isMinimized;
	}

	private function set_selectedTab(v:PsychUITab)
	{
		if(v != null)
		{
			@:bypassAccessor selectedName = v.name;
			@:bypassAccessor selectedIndex = tabs.indexOf(v);
		}
		else
		{
			@:bypassAccessor selectedName = null;
			@:bypassAccessor selectedIndex = -1;
		}
		return (selectedTab = v);
	}

	private function set_selectedName(v:String)
	{
		if(v == null || v.trim().length < 1) selectedTab = null;

		for (tab in tabs)
		{
			if(tab.name == v)
			{
				selectedTab = tab;
				return v;
			}
		}
		return null;
	}

	private function set_selectedIndex(v:Int)
	{
		v = Std.int(Math.max(Math.min(v, tabs.length-1), -1));
		if(v > -1) selectedTab = tabs[v];
		else selectedTab = null;
		return v;
	}

	public function getTab(name:String)
	{
		for (tab in tabs)
			if(tab.name == name)
				return tab;

		return null;
	}

	function set_canMinimize(v:Bool)
	{
		isMinimized = false;
		return (canMinimize = v);
	}

	function set_isMinimized(v:Bool)
	{
		if(!v)
		{
			bg.setGraphicSize(_originalWidth, _originalHeight);
			bg.updateHitbox();
		}
		else
		{
			bg.setGraphicSize(_originalWidth, tabHeight + 20);
			bg.updateHitbox();
			selectedTab = null;
		}
		return (isMinimized = v);
	}
}