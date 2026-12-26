extends SceneTree
## Headless test runner: godot --headless --path godot -s res://tests/run.gd
## Every method named test_* in the suites below runs. A failed check, a script error or a test that
## runs too long makes the exit code nonzero.

const SUITES := [
	"res://tests/test_rules.gd", "res://tests/test_saves.gd", "res://tests/test_play.gd", "res://tests/test_files.gd"
]
const TEST_LIMIT_MS := 60_000

var _log: Logger = preload("res://tests/error_log.gd").new()
var _watchdog := Thread.new()
var _lock := Mutex.new()
var _current := ""
var _deadline := 0
var _done := false


func _initialize() -> void:
	OS.add_logger(_log)
	_watchdog.start(_watch)
	_run.call_deferred()


func _run() -> void:
	var ran := 0
	var failed := 0
	for path: String in SUITES:
		_begin("loading " + path)
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			printerr("FAIL cannot load ", path)
			failed += 1
			continue
		for m in script.get_script_method_list():
			if not m.name.begins_with("test_"):
				continue
			var suite: Object = script.new()
			suite.tree = self
			_begin("%s.%s" % [path.get_file(), m.name])
			await suite.call(m.name)
			ran += 1
			var problems: Array[String] = suite.failures.slice(0, 8)
			for e: String in _log.take().slice(0, 8):
				problems.append("script error: " + e)
			if suite.checks == 0:
				problems.append("made no checks")
			if not problems.is_empty():
				failed += 1
				printerr("FAIL %s.%s" % [path.get_file(), m.name])
				for p in problems:
					printerr("     ", p)
	_lock.lock()
	_done = true
	_lock.unlock()
	_watchdog.wait_to_finish()
	var late: Array[String] = _log.take()
	for e in late:
		printerr("FAIL outside any test: ", e)
	OS.remove_logger(_log)
	print("%d tests, %d failed" % [ran, failed])
	quit(1 if failed > 0 or ran == 0 or not late.is_empty() else 0)


func _begin(what: String) -> void:
	_lock.lock()
	_current = what
	_deadline = Time.get_ticks_msec() + TEST_LIMIT_MS
	_lock.unlock()


## Runs on its own thread, because a test stuck in a loop also blocks every timer on the main one.
func _watch() -> void:
	while true:
		OS.delay_msec(100)
		_lock.lock()
		var done := _done
		var late := Time.get_ticks_msec() > _deadline and _deadline > 0
		var what := _current
		_lock.unlock()
		if done:
			return
		if late:
			printerr("FAIL %s ran longer than %d s, stopping" % [what, TEST_LIMIT_MS / 1000])
			OS.kill(OS.get_process_id())
