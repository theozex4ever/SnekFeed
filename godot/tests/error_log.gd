extends Logger
## Collects script and shader errors. Godot prints these and carries on, so without this a broken
## function would leave a run looking successful.

var _errors: Array[String] = []
var _lock := Mutex.new()


func _log_error(
	_function: String, file: String, line: int, code: String, rationale: String,
	_editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]
) -> void:
	if error_type != ERROR_TYPE_SCRIPT and error_type != ERROR_TYPE_SHADER:
		return
	var at := "%s:%d" % [file, line]
	for trace in backtraces:
		if trace.get_frame_count() > 0:
			at = "%s:%d" % [trace.get_frame_file(0), trace.get_frame_line(0)]
			break
	_lock.lock()
	_errors.append("%s (%s)" % [rationale if rationale != "" else code, at])
	_lock.unlock()


## Everything collected since the last call.
func take() -> Array[String]:
	_lock.lock()
	var got := _errors.duplicate()
	_errors.clear()
	_lock.unlock()
	return got
