# Save Backup and Restore

Backups are stored in `.PsychEngine/.backup/` on Android. A snapshot includes the engine's primary FlxSave data (preferences, highscores, achievements and other fields stored there) and the `controls_v3` save. Each snapshot contains `save-data.json` and `metadata.json`.

The metadata records a timestamp, engine version, reason and contents. Rotation retains the five most recent snapshots and removes older snapshot folders. Restore writes the snapshot back to the main save and control-binding save; restart the game after restoring to reload values already held in memory.

Schedule modes are provided by the backup manager: manual (no automatic snapshot), each launch, every three days, and weekly. The schedule preference file is separate from snapshot folders. This initial implementation exposes scheduling and snapshot/restore methods in the engine code; a user-facing menu for selecting a schedule and browsing/restoring snapshots is not yet included. A backup folder can be copied to another device's `.PsychEngine/.backup/` to support migration, subject to matching save schema and engine compatibility.
