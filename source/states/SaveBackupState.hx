package states;

import backend.MusicBeatState;
import backend.SaveBackupManager;
import flixel.FlxG;
import flixel.text.FlxText;
import objects.Alphabet;
import haxe.Json;
import sys.FileSystem;
import sys.io.File;

class SaveBackupState extends MusicBeatState
{
    static var selected:Int = 0;
    static var confirmed:String = '';
    var rows:Array<Alphabet> = [];
    var values:Array<Alphabet> = [];
    var desc:FlxText;
    var backups:Array<String> = [];
    var schedule:Int = 0;
    var rowCount:Int = 2;

    override function create():Void
    {
        RenderUI.background(this, 0xFF467B91);
        RenderUI.centered(this, 'SAVE BACKUPS', 55);
        addRow('CREATE BACKUP', 160);
        addRow('AUTOMATIC BACKUP', 245);
        desc = RenderUI.description(this, 560, '');
        desc.alignment = CENTER;
        schedule = SaveBackupManager.getSchedule();
        refreshBackups();
        RenderUI.footer(this, 'UP / DOWN SELECT     ENTER ACTION     LEFT / RIGHT CHANGE     ESC BACK');
        addTouchPad('LEFT_FULL', 'A_B');
        updateUI();
        super.create();
    }

    function addRow(label:String, y:Float):Void
    {
        rows.push(RenderUI.at(this, label, 100, y));
        values.push(RenderUI.at(this, '', 700, y));
    }

    function refreshBackups():Void
    {
        for (i in rows.length...2) { remove(rows[i]); remove(values[i]); }
        rows.resize(2); values.resize(2);
        backups = SaveBackupManager.listBackups();
        rowCount = 2 + backups.length;
        for (i in 0...backups.length)
        {
            var label = backups[i].substr(backups[i].lastIndexOf('/') + 1);
            var y = 330 + i * 42;
            rows.push(RenderUI.at(this, label, 100, y));
            values.push(RenderUI.at(this, 'RESTORE', 700, y));
        }
    }

    function updateUI():Void
    {
        var list = SaveBackupManager.listBackups();
        for (i in 0...list.length)
        {
            var metaPath = list[i] + 'metadata.json';
            if (FileSystem.exists(metaPath)) try {
                var m:Dynamic = Json.parse(File.getContent(metaPath));
                rows[2+i].text = list[i].substr(list[i].lastIndexOf('/') + 1) + '  ' + (m.timestamp != null ? m.timestamp : '');
            } catch (e:Dynamic) {}
        }
        rows[1].text = 'AUTOMATIC BACKUP';
        values[0].text = 'CREATE';
        values[1].text = scheduleLabel(schedule);
        RenderUI.highlight(rows, selected);
        RenderUI.highlight(values, selected);
        desc.text = selected == 0 ? 'Create a snapshot now. The last 5 backups are retained.' : selected == 1 ? 'LEFT / RIGHT or ENTER changes the automatic backup interval.' : (confirmed == backups[selected-2] ? 'ENTER again to confirm restoring this backup. This replaces current save data.' : 'ENTER selects a backup to restore. Restore requires a second confirmation.');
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
        if (controls.UI_UP_P) { selected = (selected + rowCount - 1) % rowCount; confirmed = ''; updateUI(); }
        if (controls.UI_DOWN_P) { selected = (selected + 1) % rowCount; confirmed = ''; updateUI(); }
        if (selected == 1 && (controls.UI_LEFT_P || controls.UI_RIGHT_P)) changeSchedule(controls.UI_LEFT_P ? -1 : 1);
        if (controls.ACCEPT)
        {
            if (selected == 0) { SaveBackupManager.createBackup('manual'); refreshBackups(); selected = 0; }
            else if (selected == 1) changeSchedule(1);
            else
            {
                var folder = backups[selected-2];
                if (confirmed == folder) { SaveBackupManager.restoreBackup(folder); confirmed = ''; }
                else confirmed = folder;
            }
            updateUI();
        }
        if (controls.BACK) MusicBeatState.switchState(new options.OptionsState());
    }
}
