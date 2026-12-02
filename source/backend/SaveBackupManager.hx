package backend;

import flixel.FlxG;
import flixel.util.FlxSave;
import haxe.Json;
import haxe.Serializer;
import haxe.Unserializer;
import sys.FileSystem;
import sys.io.File;

/** Portable snapshots of engine save data, including control bindings. Android-focused external storage. */
class SaveBackupManager
{
    public static inline var BACKUP_DIR:String = '.backup/';
    public static inline var KEEP:Int = 5;
    public static inline var MANUAL:Int = 0;
    public static inline var EACH_LAUNCH:Int = 1;
    public static inline var THREE_DAYS:Int = 2;
    public static inline var WEEK:Int = 3;
    static function root():String return #if android mobile.backend.StorageUtil.getExternalStorageDirectory() #else Sys.getCwd() + '.PsychEngine/' #end;
    static function backupRoot():String return root() + BACKUP_DIR;
    static function settingsPath():String return root() + 'backup-settings.json';
    static function bindSave(name:String):FlxSave
    {
        var save = new FlxSave();
        save.bind(name, CoolUtil.getSavePath());
        return save;
    }

    static function copyFields(source:Dynamic, target:Dynamic, replace:Bool):Void
    {
        if (source == null || target == null) return;
        if (replace)
            for (field in Reflect.fields(target)) Reflect.deleteField(target, field);
        for (field in Reflect.fields(source))
            Reflect.setField(target, field, Reflect.field(source, field));
    }

    static function readSave(name:String):Dynamic
    {
        var save = bindSave(name);
        var data = save.data;
        save.close();
        return data;
    }

    public static function hasBackups():Bool
    {
        return listBackups().length > 0;
    }

    public static function createBackup(?reason:String='manual'):String
    {
        var dir = backupRoot();
        if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
        var stamp = Std.string(Std.int(Date.now().getTime()));
        var folder = dir + 'backup-' + stamp + '/';
        var suffix = 1;
        while (FileSystem.exists(folder)) folder = dir + 'backup-' + stamp + '-' + (suffix++) + '/';
        FileSystem.createDirectory(folder);

        var payload:Dynamic = {
            main: FlxG.save.data,
            controls: readSave('controls_v3'),
            mobileControls: mobile.backend.MobileData.save != null ? mobile.backend.MobileData.save.data : readSave('MobileControls'),
            chartEditor: readSave('chart_editor_data')
        };
        // Haxe serialization preserves StringMap/Map values used by song and week scores.
        File.saveContent(folder + 'save-data.dat', Serializer.run(payload));
        // Keep a readable JSON copy for inspection and compatibility with older snapshots.
        try File.saveContent(folder + 'save-data.json', Json.stringify(payload, null, '  ')) catch (e:Dynamic) {}

        var meta = {
            timestamp: Date.now().toString(),
            engineVersion: '1.0.4@0.2.7',
            reason: reason,
            contents: ['funkin save data (preferences, mod settings, week progress, song/week scores and ratings)', 'achievements and achievement progress', 'controls_v3', 'MobileControls', 'chart_editor_data']
        };
        File.saveContent(folder + 'metadata.json', Json.stringify(meta, null, '  '));
        rotate();
        return folder;
    }

    static function restoreLegacyMaps(mainData:Dynamic):Void
    {
        if (mainData == null) return;
        // Older JSON snapshots decode maps as anonymous objects; rebuild the StringMaps
        // expected by Highscore, StoryMenuState, Achievements and mod settings.
        for (field in ['weekScores', 'songScores', 'songRating', 'achievementsVariables', 'weekCompleted', 'modSettings', 'keyboard', 'gamepad', 'mobile'])
        {
            var value:Dynamic = Reflect.field(mainData, field);
            if (value == null || Std.isOfType(value, haxe.ds.StringMap)) continue;
            var converted:Map<String, Dynamic> = new Map();
            for (key in Reflect.fields(value)) converted.set(key, Reflect.field(value, key));
            Reflect.setField(mainData, field, converted);
        }
    }

    public static function restoreBackup(folder:String):Bool
    {
        try
        {
        var dataPath = folder + 'save-data.dat';
        var jsonPath = folder + 'save-data.json';
        if (!FileSystem.exists(dataPath) && !FileSystem.exists(jsonPath)) return false;

        var payload:Dynamic = null;
        if (FileSystem.exists(dataPath))
            payload = Unserializer.run(File.getContent(dataPath));
        else
            payload = Json.parse(File.getContent(jsonPath));
        if (payload == null || payload.main == null) return false;
        if (!FileSystem.exists(dataPath))
        {
            restoreLegacyMaps(payload.main);
            restoreLegacyMaps(payload.controls);
        }

        // Replace rather than merge: otherwise fields created after the snapshot survive a restore.
        copyFields(payload.main, FlxG.save.data, true);
        FlxG.save.flush();

        var savePairs:Array<{name:String, data:Dynamic}> = [
            {name: 'controls_v3', data: payload.controls},
            {name: 'MobileControls', data: payload.mobileControls},
            {name: 'chart_editor_data', data: payload.chartEditor}
        ];
        for (entry in savePairs)
        {
            if (entry.data == null) continue;
            if (entry.name == 'MobileControls' && mobile.backend.MobileData.save != null)
            {
                copyFields(entry.data, mobile.backend.MobileData.save.data, true);
                mobile.backend.MobileData.save.flush();
            }
            else
            {
                var save = bindSave(entry.name);
                copyFields(entry.data, save.data, true);
                save.flush();
                save.close();
            }
        }

        // Refresh runtime caches before resetting the initial state. FlxG.resetGame()
        // does not recreate Main, so these static caches would otherwise keep old values.
        ClientPrefs.loadPrefs();
        Highscore.weekScores = new Map();
        Highscore.songScores = new Map();
        Highscore.songRating = new Map();
        Highscore.load();
        states.StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted != null ? FlxG.save.data.weekCompleted : new Map<String, Bool>();
        #if ACHIEVEMENTS_ALLOWED
        Achievements.reloadSaveData();
        #end
        return true;
        }
        catch (e:Dynamic)
        {
            trace('[SaveBackup] Restore failed: ' + e);
            return false;
        }
    }
    public static function listBackups():Array<String>
    {
        if(!FileSystem.exists(backupRoot())) return [];
        var entries:Array<String> = FileSystem.readDirectory(backupRoot()).filter(function(n) return n.startsWith('backup-') && FileSystem.isDirectory(backupRoot()+n)).map(function(n) return backupRoot()+n+'/');
        entries.sort(function(a,b) return Reflect.compare(b, a));
        return entries;
    }
    static function rotate():Void
    {
        var list=listBackups(); while(list.length>KEEP) { var old=list.pop(); for(f in FileSystem.readDirectory(old)) { var path=old+f; if(FileSystem.isDirectory(path)) deleteTree(path); else FileSystem.deleteFile(path); } FileSystem.deleteDirectory(old); }
    }
    static function deleteTree(path:String):Void { for(f in FileSystem.readDirectory(path)) { var p=path+f; if(FileSystem.isDirectory(p)) deleteTree(p); else FileSystem.deleteFile(p); } FileSystem.deleteDirectory(path); }
    public static function getSchedule():Int {
        if(FileSystem.exists(settingsPath())) try { var d:Dynamic=Json.parse(File.getContent(settingsPath())); return Std.int(d.mode); } catch(e:Dynamic) {}
        return MANUAL;
    }
    public static function setSchedule(mode:Int):Void { var d={mode:mode, last:Date.now().getTime()}; File.saveContent(settingsPath(),Json.stringify(d)); }
    public static function runScheduledBackup():Void
    {
        var mode=MANUAL; var last:Float=0;
        if(FileSystem.exists(settingsPath())) try { var d:Dynamic=Json.parse(File.getContent(settingsPath())); mode=d.mode; last=d.last; } catch(e:Dynamic) {}
        // Do not snapshot an empty/reset profile before the recovery prompt can run.
        if (FlxG.save == null || FlxG.save.data == null || Reflect.field(FlxG.save.data, 'flashing') == null) return;
        var now=Date.now().getTime(); var due=mode==EACH_LAUNCH || (mode==THREE_DAYS && now-last>=3*24*60*60*1000) || (mode==WEEK && now-last>=7*24*60*60*1000);
        if(due) { createBackup('scheduled'); File.saveContent(settingsPath(),Json.stringify({mode:mode,last:now})); }
    }
}
