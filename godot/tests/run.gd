extends SceneTree
## Headless test runner: godot --headless --path godot -s res://tests/run.gd
## Every method named test_* in the suites below runs; any failed check exits 1.

const SUITES := ["res://tests/test_rules.gd", "res://tests/test_saves.gd", "res://tests/test_play.gd"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ran := 0
	var failed := 0
	for path: String in SUITES:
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
			await suite.call(m.name)
			ran += 1
			if not suite.failures.is_empty() or suite.checks == 0:
				failed += 1
				printerr("FAIL %s.%s" % [path.get_file(), m.name])
				for f: String in suite.failures.slice(0, 8):
					printerr("     ", f)
				if suite.checks == 0:
					printerr("     made no checks (script error?)")
	print("%d tests, %d failed" % [ran, failed])
	quit(1 if failed > 0 or ran == 0 else 0)
