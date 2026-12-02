package states;

import backend.MusicBeatState;
import backend.SaveBackupManager;
import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxTimer;
import objects.Alphabet;

class SaveBackupState extends MusicBeatState
{
    static var selected:Int = 0;
    static var confirmed:String = '';
    var rows:Array<Alphabet> = [];
    var values:Array<Alphabet> = [];
    var desc:FlxText;
    var backups:Array<String> = [];
    var schedule:Int = 0;
    var rowCount:Int = 0;
    var recoveryMode:Bool = false;
    var restartPending:Bool = false;

    public function new(recoveryMode:Bool = false)
    {
        super();
        this.recoveryMode = recoveryMode;
        if (recoveryMode) selected = 0;
    }

    override function create():Void
    {
        RenderUI.background(this, 0xFF467B91);
        RenderUI.centered(this, recoveryMode ? 'BACKUP DETECTED' : 'SAVE BACKUPS', 42);
        if (!recoveryMode)
        {
            addRow('CREATE BACKUP', 135);
            addRow('AUTOMATIC BACKUP', 215);
        }
        desc = RenderUI.description(this, FlxG.height - 88, '');
        desc.alignment = CENTER;
        schedule = SaveBackupManager.getSchedule();
        refreshBackups();
        RenderUI.footer(this, recoveryMode ? 'UP / DOWN SELECT     ENTER LOAD     B / ESC BACK' : 'UP / DOWN SELECT     ENTER ACTION     LEFT / RIGHT CHANGE     ESC BACK');
        addTouchPad('LEFT_FULL', 'A_B');
        updateUI();
        super.create();
    }

    function addRow(label:String, y:Float):Void
    {
        rows.push(RenderUI.at(this, label, 100, y));
        values.push(RenderUI.at(this, '', FlxG.width - 330, y));
    }

    function refreshBackups():Void
    {
        var fixedRows = recoveryMode ? 0 : 2;
        for (i in fixedRows...rows.length) { remove(rows[i]); remove(values[i]); }
        rows.resize(fixedRows); values.resize(fixedRows);
        backups = SaveBackupManager.listBackups();
        rowCount = fixedRows + backups.length;
        if (selected >= rowCount) selected = rowCount > 0 ? rowCount - 1 : 0;
        var startY:Float = recoveryMode ? 175 : 295;
        for (i in 0...backups.length)
        {
            var y = startY + i * 58;
            rows.push(RenderUI.at(this, '', 70, y));
            values.push(RenderUI.at(this, recoveryMode ? 'LOAD' : 'RESTORE', FlxG.width - 330, y));
        }
        if (recoveryMode && backups.length == 0)
            desc.text = 'No valid backup was found. Press B to continue.';
    }

    function updateUI():Void
    {
        if (restartPending) return;
        for (i in 0...backups.length)
        {
            var label = backups[i].substr(backups[i].lastIndexOf('/') + 1);
            var dateLabel = label;
            var stampText = label.substr('backup-'.length).split('-')[0];
            var stamp = Std.parseFloat(stampText);
            if (stamp > 0) dateLabel = DateTools.format(Date.fromTime(stamp), '%Y-%m-%d %H:%M');
            rows[(recoveryMode ? 0 : 2) + i].text = dateLabel;
        }
        if (!recoveryMode)
        {
            rows[1].text = 'AUTOMATIC BACKUP';
            values[0].text = 'CREATE';
            values[1].text = scheduleLabel(schedule);
            RenderUI.highlight(rows, selected);
            RenderUI.highlight(values, selected);
            desc.text = selected == 0 ? 'Create a complete snapshot. The last 5 backups are retained.' : selected == 1 ? 'LEFT / RIGHT or ENTER changes the automatic backup interval.' : (confirmed == backups[selected-2] ? 'ENTER again to restore. The engine will restart to apply the backup.' : 'ENTER selects a backup. Press ENTER again to restore it.');
        }
        else
        {
            RenderUI.highlight(rows, selected);
            RenderUI.highlight(values, selected);
            if (!restartPending)
                desc.text = backups.length == 0 ? 'No backup is available. Press B to return to the flashlight warning.' : 'A backup was detected. Which backup would you like to load? The engine will restart after loading.';
        }
    }

    function restoreAndRestart(folder:String):Void
    {
        if (!SaveBackupManager.restoreBackup(folder))
        {
            desc.text = 'Could not load this backup. Choose another one.';
            confirmed = '';
            return;
        }
        restartPending = true;
        desc.text = 'Backup loaded successfully. Restarting engine to apply changes...';
        new FlxTimer().start(1.5, function(_)
        {
            FlxG.resetGame();
        });
    }

    function scheduleLabel(mode:Int):String return switch(mode) { case 1: 'EVERY LAUNCH'; case 2: 'EVERY 3 DAYS'; case 3: 'WEEKLY'; default: 'MANUAL'; };

    function changeSchedule(dir:Int):Void
    {
        schedule = (schedule + dir + 4) % 4;
        SaveBackupManager.setSchedule(schedule);
        updateUI();
    }

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if (restartPending) return;
        if (rowCount > 0 && controls.UI_UP_P) { selected = (selected + rowCount - 1) % rowCount; confirmed = ''; updateUI(); }
        if (rowCount > 0 && controls.UI_DOWN_P) { selected = (selected + 1) % rowCount; confirmed = ''; updateUI(); }
        if (!recoveryMode && selected == 1 && (controls.UI_LEFT_P || controls.UI_RIGHT_P)) changeSchedule(controls.UI_LEFT_P ? -1 : 1);
        if (controls.ACCEPT && rowCount > 0)
        {
            if (!recoveryMode && selected == 0)
            {
                SaveBackupManager.createBackup('manual');
                refreshBackups();
                selected = 0;
            }
            else if (!recoveryMode && selected == 1) changeSchedule(1);
            else
            {
                var index = selected - (recoveryMode ? 0 : 2);
                if (index >= 0 && index < backups.length)
                {
                    var folder = backups[index];
                    if (recoveryMode || confirmed == folder)
                    {
                        restoreAndRestart(folder);
                    }
                    else confirmed = folder;
                }
            }
            updateUI();
        }
        if (controls.BACK)
        {
            if (recoveryMode) MusicBeatState.switchState(new FlashingState());
            else MusicBeatState.switchState(new options.OptionsState());
        }
    }

}
