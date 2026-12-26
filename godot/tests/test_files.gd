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


func _pngs(folder: String) -> Array:
	var found := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.get_extension() == "png")
	ok(not found.is_empty(), "images in " + folder)
	return found


func _size(path: String) -> Vector2i:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return image.get_size()
