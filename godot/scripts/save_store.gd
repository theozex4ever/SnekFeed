class_name SaveStore
extends RefCounted
## Reads, protects and writes the save file. Rules are the ones in docs/save-recovery.md:
## a broken save is backed up before anything replaces it, and a save this version
## cannot understand disables saving instead of being overwritten.

const PATH := "user://save.json"
const EXPERIMENT_PATH := "user://pet-experiment.json"

var path: String
var can_save := true
## "", restored_backup, invalid_save, unsupported_version, read_failed, preserve_failed or checkpoint_failed
var problem := ""
var preserved_path := ""
var imported := false  ## the state came from a previous save location
var away := 0.0
var earned := 0.0


func _init(p_path := PATH) -> void:
	path = p_path


## Restore progress, credit time away once, and checkpoint it.
## `legacy` lists older save files to import when this one does not exist yet.
func recover(now: float, legacy: Array[String] = []) -> GameState:
	var source := path
	if not _exists(path) and FileAccess.file_exists(path + ".backup"):
		source = path + ".backup"
		problem = "restored_backup"
	elif not _exists(path):
		for old in legacy:
			if not FileAccess.file_exists(old):
				continue
			var old_bytes := FileAccess.get_file_as_bytes(old)
			if FileAccess.get_open_error() != OK:
				continue
			var previous := decode(old_bytes, now)
			if not previous.has("error"):
				imported = true
				return _checkpoint_recovery(previous.state, now)
		return GameState.new(now)
	var bytes := FileAccess.get_file_as_bytes(source)
	if FileAccess.get_open_error() != OK:
		return _fresh(now, "read_failed", false)
	var result := decode(bytes, now)
	if result.has("error"):
		if result.unsupported:
			return _fresh(now, "unsupported_version", false)
		if source != path:
			return _fresh(now, "read_failed", false)
		preserved_path = _preserve(bytes)
		if preserved_path == "":
			return _fresh(now, "preserve_failed", false)
		var backup := FileAccess.get_file_as_bytes(path + ".backup")
		if FileAccess.get_open_error() != OK:
			return _fresh(now, "invalid_save", true)
		result = decode(backup, now)
		if result.has("error"):
			if result.unsupported:
				return _fresh(now, "unsupported_version", false)
			return _fresh(now, "invalid_save", true)
		problem = "restored_backup"
	return _checkpoint_recovery(result.state, now)


func _checkpoint_recovery(state: GameState, now: float) -> GameState:
	away = maxf(0.0, now - state.saved_at)
	earned = state.credit_away(away)
	state.saved_at = now
	if not write(state, now):
		problem = "checkpoint_failed"
	return state


## Atomically checkpoint progress. Failure keeps the old file and timestamp.
func write(state: GameState, now: float) -> bool:
	if not can_save:
		return false
	var previous := state.saved_at
	state.saved_at = now
	var data := state.to_dict()
	state.saved_at = previous
	# Whatever we write must be something we would accept back.
	if GameState.from_dict(data).has("error"):
		return false
	var text := JSON.stringify(data, " ", true, true)
	if not _replace_file(path, text):
		return false
	state.saved_at = now
	# A second, independently replaced copy can survive a damaged primary file.
	if not _replace_file(path + ".backup", text):
		push_warning("Could not update the spare save copy")
	return true


static func _replace_file(destination: String, text: String) -> bool:
	var tmp := destination + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(text)
	file.close()
	if not stored or DirAccess.rename_absolute(tmp, destination) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true


## Turn raw save bytes into {state} or {error, unsupported}.
static func decode(bytes: PackedByteArray, now: float) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK:
		return {error = "not valid JSON", unsupported = false}
	return GameState.from_dict(parser.data, now)


## Compact text the player can copy to another device.
static func export_text(state: GameState) -> String:
	return "SNEK2:" + Marshalls.utf8_to_base64(JSON.stringify(state.to_dict(), "", true, true))


## Accepts export_text() output, or the raw contents of any save.json.
static func import_text(text: String, now: float) -> Dictionary:
	text = text.strip_edges()
	if text.begins_with("SNEK2:"):
		var raw := Marshalls.base64_to_raw(text.trim_prefix("SNEK2:"))
		return decode(raw, now)
	return decode(text.to_utf8_buffer(), now)


## Prefer a playtester’s Godot garden to any older pygame progress on the same device.
static func legacy_paths() -> Array[String]:
	var paths: Array[String] = [EXPERIMENT_PATH, EXPERIMENT_PATH + ".backup"]
	match OS.get_name():
		"Android":  # same app id and private folder as the python-for-android build
			paths.append("user://snekfeed/save.json")
		"Windows":
			paths.append(OS.get_environment("APPDATA").path_join("snekfeed/save.json"))
		"Linux":
			var root := OS.get_environment("XDG_DATA_HOME")
			if root == "":
				root = OS.get_environment("HOME").path_join(".local/share")
			paths.append(root.path_join("snekfeed/save.json"))
	return paths


func _fresh(now: float, why: String, saving: bool) -> GameState:
	problem = why
	can_save = saving
	return GameState.new(now)


static func _exists(p: String) -> bool:
	return FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(p)


func _preserve(bytes: PackedByteArray) -> String:
	var backup := ""
	for i in 1000:
		backup = "%s.rejected-%03d.bak" % [path, i]
		if not _exists(backup):
			break
	if _exists(backup):
		return ""
	var file := FileAccess.open(backup, FileAccess.WRITE)
	if file == null:
		return ""
	var stored := file.store_buffer(bytes)
	file.close()
	if not stored:
		DirAccess.remove_absolute(backup)
		return ""
	return backup
