class_name Prefs
extends RefCounted
## Player settings, kept apart from progress so resetting one never touches the other.

const PATH := "user://settings.cfg"

static var music := 0.7
static var sound := 0.9
static var haptics := true
static var dark := false
static var calm := false  ## reduced motion: no sway, drift, bobbing or screen flourishes


static func load_all(path := PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		music = clampf(float(cfg.get_value("audio", "music", music)), 0.0, 1.0)
		sound = clampf(float(cfg.get_value("audio", "sound", sound)), 0.0, 1.0)
		haptics = bool(cfg.get_value("play", "haptics", haptics))
		dark = bool(cfg.get_value("play", "dark", false))
		calm = bool(cfg.get_value("play", "calm", calm))
	apply()


static func save_all(path := PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sound", sound)
	cfg.set_value("play", "haptics", haptics)
	cfg.set_value("play", "calm", calm)
	cfg.set_value("play", "dark", dark)
	cfg.save(path)
	apply()


static func apply() -> void:
	for pair: Array in [["Music", music], ["Effects", sound]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, pair[1])))
			AudioServer.set_bus_mute(bus, pair[1] <= 0.0)
	RenderingServer.global_shader_parameter_set("motion", 0.0 if calm else 1.0)


static func buzz(ms: int) -> void:
	if haptics and DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms)
