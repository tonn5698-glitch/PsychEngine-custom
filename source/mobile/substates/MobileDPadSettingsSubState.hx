package mobile.substates;

import flixel.input.touch.FlxTouch;
import mobile.backend.MobileData;
import mobile.objects.TouchButton;
import mobile.objects.TouchPad;

/**
 * Per-state mobile D-pad layout editor.
 * Drag a button to move it; drag its lower-right corner to scale it.
 */
class MobileDPadSettingsSubState extends MusicBeatSubstate
{
    static final STATE_PRESETS:Array<{key:String, label:String, dpad:String, action:String, ?extras:Bool}> = [
        {key:'states.editors.StageEditorState', label:'Stage Editor', dpad:'LEFT_FULL', action:'CHARACTER_EDITOR'},
        {key:'states.editors.ChartingState', label:'Chart Editor', dpad:'LEFT_FULL', action:'CHART_EDITOR'},
        {key:'states.editors.CharacterEditorState', label:'Character Editor', dpad:'LEFT_FULL', action:'CHARACTER_EDITOR'},
        {key:'states.editors.DialogueEditorState', label:'Dialogue Editor', dpad:'LEFT_FULL', action:'A_B_X_Y'},
        {key:'states.editors.DialogueCharacterEditorState', label:'Dialogue Portrait Editor', dpad:'DIALOGUE_PORTRAIT', action:'DIALOGUE_PORTRAIT'},
        {key:'states.editors.MasterEditorMenu', label:'Master Editor Menu', dpad:'LEFT_FULL', action:'A_B'},
        {key:'states.editors.MenuCharacterEditorState', label:'Menu Character Editor', dpad:'MENU_CHARACTER', action:'MENU_CHARACTER'},
        {key:'states.editors.NoteSplashEditorState', label:'Note Splash Editor', dpad:'LEFT_FULL', action:'NOTE_SPLASH_EDITOR'},
        {key:'states.editors.WeekEditorState', label:'Week Editor', dpad:'UP_DOWN', action:'B'},
        {key:'states.editors.content.EditorPlayState', label:'Editor Play Pause Button', dpad:'NONE', action:'P'},
        {key:'states.editors.content.EditorPlayState#MobileControls', label:'Editor Play D-pad', dpad:'RIGHT_FULL', action:'NONE', extras:true},
        {key:'states.StoryMenuState', label:'Story Menu', dpad:'LEFT_FULL', action:'A_B_X_Y'},
        {key:'states.FreeplayState', label:'Freeplay', dpad:'LEFT_FULL', action:'A_B_C_X_Y_Z'},
        {key:'states.MainMenuState', label:'Main Menu', dpad:'NONE', action:'E'},
        {key:'states.PlayState', label:'Gameplay Pause Button', dpad:'NONE', action:'P'},
        {key:'states.PlayState#MobileControls', label:'Gameplay D-pad', dpad:'RIGHT_FULL', action:'NONE', extras:true},
        {key:'states.ModsMenuState', label:'Mods Menu', dpad:'UP_DOWN', action:'B'},
        {key:'options.OptionsState', label:'Options Menu', dpad:'UP_DOWN', action:'A_B_C'},
        {key:'mobile.options.MobileOptionsSubState', label:'Mobile Options', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.GameplaySettingsSubState', label:'Gameplay Settings', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.GraphicsSettingsSubState', label:'Graphics Settings', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.ModSettingsSubState', label:'Mod Settings', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.OptimizationSubState', label:'Optimization Settings', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.VisualsSettingsSubState', label:'Visual Settings', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.ExperimentSubState', label:'Experimental Settings', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.ControlsSubState', label:'Controls Options', dpad:'NONE', action:'B'},
        {key:'options.GameplayChangersSubstate', label:'Gameplay Changers', dpad:'LEFT_FULL', action:'A_B_C'},
        {key:'options.LanguageSubState', label:'Language Options', dpad:'LEFT_FULL', action:'A_B'},
        {key:'options.NoteOffsetState', label:'Note Offset', dpad:'LEFT_RIGHT', action:'A_B_C'},
        {key:'options.NotesColorSubState', label:'Notes Color', dpad:'NONE', action:'B_C'},
        {key:'options.BopStyleSubState', label:'Bop Style', dpad:'LEFT_RIGHT', action:'A_B'},
        {key:'states.AchievementsMenuState', label:'Achievements', dpad:'LEFT_FULL', action:'B_C'},
        {key:'states.CreditsState', label:'Credits', dpad:'UP_DOWN', action:'A_B'},
        {key:'states.ErrorState', label:'Error Screen', dpad:'NONE', action:'A_B'},
        {key:'states.FlashingState', label:'Flashing Warning', dpad:'LEFT_RIGHT', action:'A_B'},
        {key:'states.RenderState', label:'Render State', dpad:'LEFT_FULL', action:'A_B'},
        {key:'states.RenderSettingsState', label:'Render Settings', dpad:'LEFT_FULL', action:'A_B'},
        {key:'states.RenderWorkspaceState', label:'Render Workspace', dpad:'LEFT_FULL', action:'A_B'},
        {key:'states.GameplayRecorderState', label:'Gameplay Recorder', dpad:'LEFT_FULL', action:'A_B'},
        {key:'states.RenderSongSelectState', label:'Render Song Select', dpad:'LEFT_FULL', action:'A_B'},
        {key:'states.RenderPickerState', label:'Render Picker', dpad:'UP_DOWN', action:'A_B'},
        {key:'states.SaveBackupState', label:'Save Backup', dpad:'LEFT_FULL', action:'A_B'},
        {key:'substates.GameOverSubstate', label:'Game Over', dpad:'NONE', action:'A_B'},
        {key:'substates.OutdatedSubState', label:'Outdated Prompt', dpad:'NONE', action:'A_B'},
        {key:'substates.PauseSubState', label:'Pause Menu', dpad:'UP_DOWN', action:'A'},
        {key:'substates.ResetScoreSubState', label:'Reset Score', dpad:'LEFT_RIGHT', action:'A_B'}
    ];

    var selectedIndex:Int = 0;
    var previewPad:TouchPad;
    var stateLabel:FlxText;
    var dragButton:TouchButton;
    var dragTouch:FlxTouch;
    var dragOffsetX:Float = 0;
    var dragOffsetY:Float = 0;
    var scaleMode:Bool = false;
    var startTouchX:Float = 0;
    var startTouchY:Float = 0;
    var startScaleX:Float = 1;
    var startScaleY:Float = 1;
    var handles:Array<FlxSprite> = [];

    public function new()
    {
        super();
    }

    override function create():Void
    {
        super.create();
        var dim = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
        dim.alpha = 0.88;
        dim.scale.set(FlxG.width, FlxG.height);
        dim.updateHitbox();
        add(dim);

        var heading = new FlxText(0, 18, FlxG.width, 'D-PAD SETTINGS', 24);
        heading.alignment = CENTER;
        heading.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER);
        heading.scrollFactor.set();
        add(heading);

        stateLabel = new FlxText(0, 62, FlxG.width, '', 20);
        stateLabel.alignment = CENTER;
        stateLabel.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER);
        stateLabel.scrollFactor.set();
        add(stateLabel);
        changeState(0);

        var prev = new PsychUIButton(FlxG.width / 2 - 190, 62, '<', function() changeState(-1), 45, 34);
        var next = new PsychUIButton(FlxG.width / 2 + 145, 62, '>', function() changeState(1), 45, 34);
        var saveButton = new PsychUIButton(FlxG.width / 2 + 10, FlxG.height - 66, 'Save', saveLayout, 110, 42);
        var cancelButton = new PsychUIButton(FlxG.width / 2 - 125, FlxG.height - 66, 'Cancel', close, 110, 42);
        for (button in [prev, next, saveButton, cancelButton])
        {
            button.cameras = [FlxG.camera];
            add(button);
        }
        saveButton.normalStyle.bgColor = FlxColor.GREEN;
        saveButton.normalStyle.textColor = FlxColor.WHITE;
        cancelButton.normalStyle.bgColor = FlxColor.RED;
        cancelButton.normalStyle.textColor = FlxColor.WHITE;

        var hint = new FlxText(0, FlxG.height - 112, FlxG.width,
            'Drag a D-pad button to move it. Drag its bottom-right corner to resize.', 14);
        hint.alignment = CENTER;
        hint.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, CENTER);
        hint.scrollFactor.set();
        add(hint);

    }

    function changeState(change:Int):Void
    {
        selectedIndex = (selectedIndex + change) % STATE_PRESETS.length;
        if (selectedIndex < 0) selectedIndex = STATE_PRESETS.length - 1;
        if (previewPad != null)
        {
            remove(previewPad, true);
            previewPad.destroy();
            previewPad = null;
        }
        for (handle in handles)
        {
            remove(handle, true);
            handle.destroy();
        }
        handles = [];

        var preset = STATE_PRESETS[selectedIndex];
        stateLabel.text = preset.label + '  (' + (selectedIndex + 1) + '/' + STATE_PRESETS.length + ')';
        var dpadMode:String = MobileData.dpadModes.exists(preset.dpad) ? preset.dpad : 'NONE';
        var extraMode = MobileData.extraActions.get(preset.extras == true ? ClientPrefs.data.extraButtons : 'NONE');
        previewPad = new TouchPad(dpadMode, preset.action, extraMode);
        MobileData.applyStateDPadLayout(preset.key, previewPad);
        previewPad.cameras = [FlxG.camera];
        previewPad.alpha = 0.95;
        add(previewPad);

        for (member in previewPad.members)
        {
            if (!Std.isOfType(member, TouchButton)) continue;
            var button:TouchButton = cast member;
            button.IDs = []; // Preview touches must not trigger the state's gameplay/menu inputs.
            var handle = new FlxSprite().makeGraphic(1, 1, FlxColor.YELLOW);
            handle.setGraphicSize(18, 18);
            handle.updateHitbox();
            handle.scrollFactor.set();
            handle.cameras = [FlxG.camera];
            add(handle);
            handles.push(handle);
        }
        updateHandles();
    }

    function updateHandles():Void
    {
        if (previewPad == null) return;
        var index:Int = 0;
        for (member in previewPad.members)
        {
            if (!Std.isOfType(member, TouchButton)) continue;
            var button:TouchButton = cast member;
            if (index >= handles.length) break;
            handles[index].setPosition(button.x + button.width - 18, button.y + button.height - 18);
            index++;
        }
    }

    function saveLayout():Void
    {
        if (previewPad == null) return;
        MobileData.saveStateDPadLayout(STATE_PRESETS[selectedIndex].key, previewPad);
        FlxG.sound.play(Paths.sound('confirmMenu'));
        close();
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        var activeTouch:FlxTouch = dragTouch;
        if (activeTouch == null)
        {
            for (touch in FlxG.touches.list)
            {
                if (touch.justPressed)
                {
                    activeTouch = touch;
                    break;
                }
            }
        }

        var overActionButtons:Bool = activeTouch != null && activeTouch.y >= FlxG.height - 112
            && activeTouch.x >= FlxG.width / 2 - 140 && activeTouch.x <= FlxG.width / 2 + 130;
        if (dragButton == null && activeTouch != null && activeTouch.justPressed && previewPad != null && !overActionButtons)
        {
            for (member in previewPad.members)
            {
                if (!Std.isOfType(member, TouchButton)) continue;
                var button:TouchButton = cast member;
                if (activeTouch.x < button.x || activeTouch.x > button.x + button.width
                    || activeTouch.y < button.y || activeTouch.y > button.y + button.height) continue;

                dragButton = button;
                dragTouch = activeTouch;
                startTouchX = activeTouch.x;
                startTouchY = activeTouch.y;
                startScaleX = button.scale.x;
                startScaleY = button.scale.y;
                scaleMode = activeTouch.x >= button.x + button.width - 30
                    && activeTouch.y >= button.y + button.height - 30;
                dragOffsetX = activeTouch.x - button.x;
                dragOffsetY = activeTouch.y - button.y;
                break;
            }
        }

        if (dragButton != null && dragTouch != null)
        {
            if (dragTouch.pressed)
            {
                if (scaleMode)
                {
                    var delta:Float = Math.max(dragTouch.x - startTouchX, dragTouch.y - startTouchY);
                    var factor:Float = Math.max(0.35, Math.min(2.5, 1 + delta / Math.max(40, dragButton.width)));
                    dragButton.scale.set(startScaleX * factor, startScaleY * factor);
                    dragButton.updateHitbox();
                    dragButton.setPosition(dragButton.x, dragButton.y);
                }
                else
                {
                    dragButton.setPosition(dragTouch.x - dragOffsetX, dragTouch.y - dragOffsetY);
                }
                dragButton.centerBounds();
            }
            if (dragTouch.justReleased)
            {
                dragButton = null;
                dragTouch = null;
                scaleMode = false;
            }
        }
        updateHandles();
    }

    override function destroy():Void
    {
        handles = [];
        previewPad = null;
        super.destroy();
    }
}
