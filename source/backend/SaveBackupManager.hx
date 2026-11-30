package backend;

import flixel.FlxG;
import flixel.util.FlxSave;
import haxe.Json;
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
    public static function createBackup(?reason:String='manual'):String
    {
        var dir=backupRoot(); if(!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
        var stamp=Std.string(Std.int(Date.now().getTime()));
        var folder=dir+'backup-'+stamp+'/'; FileSystem.createDirectory(folder);
        var controls=new FlxSave(); controls.bind('controls_v3', CoolUtil.getSavePath());
        var payload={main:FlxG.save.data, controls:controls.data};
        File.saveContent(folder+'save-data.json', Json.stringify(payload, null, '  '));
        var meta={timestamp:Date.now().toString(), engineVersion:"1.0.4c0.2.3", reason:reason, contents:['funkin save data','controls_v3']};
        File.saveContent(folder+'metadata.json', Json.stringify(meta,null,'  '));
        controls.close(); rotate(); return folder;
    }
    public static function restoreBackup(folder:String):Bool
    {
        var file=folder+'save-data.json'; if(!FileSystem.exists(file)) return false;
        var obj:Dynamic=Json.parse(File.getContent(file));
        if(obj.main!=null) { for (field in Reflect.fields(obj.main)) Reflect.setField(FlxG.save.data, field, Reflect.field(obj.main, field)); FlxG.save.flush(); }
        if(obj.controls!=null) { var c=new FlxSave(); c.bind('controls_v3', CoolUtil.getSavePath()); for (field in Reflect.fields(obj.controls)) Reflect.setField(c.data, field, Reflect.field(obj.controls, field)); c.flush(); c.close(); }
        return true;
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
        var now=Date.now().getTime(); var due=mode==EACH_LAUNCH || (mode==THREE_DAYS && now-last>=3*24*60*60*1000) || (mode==WEEK && now-last>=7*24*60*60*1000);
        if(due) { createBackup('scheduled'); File.saveContent(settingsPath(),Json.stringify({mode:mode,last:now})); }
    }
}
