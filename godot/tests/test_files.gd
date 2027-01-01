extends "res://tests/suite.gd"
## Checks on shaders and store images that no gameplay test would notice.

const SHADERS := "res://shaders/"
const STORE := "res://store/"
const SHOTS := STORE + "screenshots/"


## GLSL leaves smoothstep undefined when the first edge is not the lower one. Some GPUs draw it as
## hoped and others do not. Write 1.0 - smoothstep(low, high, x) for a falling edge.
func test_shader_edges_rise() -> void:
	var call := RegEx.create_from_string("smoothstep\\(\\s*(-?[0-9.]+)\\s*,\\s*(-?[0-9.]+)\\s*,")
	for file in DirAccess.get_files_at(SHADERS):
		if file.get_extension() != "gdshader":
			continue
		var lines := FileAccess.get_file_as_string(SHADERS + file).split("\n")
		ok(lines.size() > 1, file + " is readable")
		for i in lines.size():
			for m in call.search_all(lines[i]):
				ok(m.get_string(1).to_float() < m.get_string(2).to_float(), "%s:%d falling edges in %s" % [file, i + 1, m.get_string()])


## Stores refuse or crop images of the wrong size, and a small screen can shrink a screenshot.
func test_store_images_have_their_size() -> void:
	var scenes: Dictionary = load("res://tests/shots.gd").SCENES
	for file: String in _pngs(SHOTS):
		var scene: String = file.get_basename().trim_prefix("itch_")
		ok(scenes.has(scene), file + " has a scene in shots.gd")
		if scenes.has(scene):
			eq(_size(SHOTS + file), scenes[scene][0], file)
	var named := RegEx.create_from_string("_(\\d+)(?:x(\\d+))?$")
	for file: String in _pngs(STORE):
		var m := named.search(file.get_basename())
		ok(m != null, file + " names its size")
		if m:
			var wide := m.get_string(1).to_int()
			var high := m.get_string(2).to_int() if m.get_string(2) != "" else wide
			eq(_size(STORE + file), Vector2i(wide, high), file)


## The page and scripts/web_page.gd only meet in a browser, where no test runs.
func test_web_page_has_what_the_game_calls() -> void:
	var presets := ConfigFile.new()
	eq(presets.load("res://export_presets.cfg"), OK, "presets")
	var path: String = presets.get_value("preset.0.options", "html/custom_html_shell")
	var shell := FileAccess.get_file_as_string(path)
	for word: String in ["$GODOT_URL", "$GODOT_CONFIG", "$GODOT_HEAD_INCLUDE", "$GODOT_THREADS_ENABLED", "$GODOT_SPLASH\""]:
		ok(shell.contains(word), "the page uses " + word)
	ok(shell.contains("window.snek = "), "the page offers snek")
	var offered := shell.get_slice("return { ", shell.count("return { ")).get_slice("};", 0)
	var calls := RegEx.create_from_string("_page\\.(\\w+)\\(").search_all(FileAccess.get_file_as_string("res://scripts/web_page.gd"))
	ok(calls.size() >= 3, "calls found")
	for m in calls:
		ok(offered.contains(m.get_string(1)), "snek offers " + m.get_string(1))


## The engine plays the sample at the loop point too, before it jumps back. In a file that ends there it reads
## past the end, which closes the whole game on Android. So looping sounds go on a little after their loop.
func test_looping_sounds_go_on_past_the_loop() -> void:
	var loops := 0
	for f in DirAccess.get_files_at("res://audio"):
		if f.get_extension() != "wav":
			continue
		var sound: AudioStreamWAV = load("res://audio/" + f)
		if sound.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			continue
		loops += 1
		eq(sound.format, AudioStreamWAV.FORMAT_16_BITS, f + " is uncompressed, so its samples can be counted")
		var data := sound.data
		var spare := data.size() / (4 if sound.stereo else 2) - sound.loop_end
		ok(spare >= 16, "%s goes on for %d samples after its loop" % [f, spare])
		for i in mini(spare, 64):
			if data.decode_s16((sound.loop_end + i) * 2) != data.decode_s16((sound.loop_begin + i) * 2):
				ok(false, "%s sounds the same after the loop as at its start" % f)
				break
	ok(loops > 0, "the purr loops")


func _pngs(folder: String) -> Array:
	var found := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.get_extension() == "png")
	ok(not found.is_empty(), "images in " + folder)
	return found


func _size(path: String) -> Vector2i:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return image.get_size()
