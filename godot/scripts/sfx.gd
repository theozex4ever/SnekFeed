extends Node
## Autoload "Sfx": music, garden ambience and pooled sound effects, all rendered by
## tools/make_godot_audio.py. Day and night have their own music, in step with each other.

const VOICES := 12
## Every effect with the volume that sits well over the music, in dB.
const LEVELS := {
	pet = -5.0, plop = -5.0, buy = -3.0, munch = -4.0, level = -4.0, flutter = -5.0, deny = -4.0, shed = -5.0,
	tap = -7.0, badge = -3.0, greet = -6.0, boop = -6.0, pop = -5.0, blow = -3.0, yawn = -4.0, sneeze = -4.0,
	hat = -3.0, chime = -6.0, finale = -3.0, toasty = -1.0, chip_pet = -3.0, chip_munch = -2.0, chip_tap = -4.0, chip_boop = -2.0,
	chip_level = -2.0,
}
## Quick sounds vary in pitch so repeats never grate.
const VARIED: Array[String] = ["plop", "munch", "tap", "greet", "boop", "yawn", "sneeze", "hat"]
const PET_STEPS: Array[float] = [1.0, 1.122, 1.26, 1.498, 1.682]  # a pentatonic ladder
const RETRO: Array[String] = ["pet", "munch", "tap", "boop", "level"]  # these have a chip version
const MUSIC_DB := -6.0
const AIR_DB := -5.0
const RAIN_DB := -7.0
const SILENT := -60.0

var muted := false:
	set(value):
		muted = value
		AudioServer.set_bus_mute(0, value)
var retro := false  ## pixel skins sound like a pixel game
var night := 0.0  ## 0 by day, 1 after dark
var rain := 0.0  ## how hard it rains
var hush := 0.0  ## 1 while something else is playing the tune
var purring := false

var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _loops := {}
var _fade_in := 0.0
var _hush_now := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key: String in LEVELS:
		_sounds[key] = load("res://audio/%s.wav" % key)
	for _i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects"
		add_child(voice)
		_voices.append(voice)
	for key: String in ["music", "music_night", "amb_day", "amb_night", "amb_rain", "purr"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://audio/%s.%s" % [key, "wav" if key == "purr" else "ogg"])
		player.bus = &"Music" if key.begins_with("music") else &"Effects"
		player.volume_db = SILENT
		add_child(player)
		_loops[key] = player
	for key: String in _loops:
		if key != "purr":
			_loops[key].play()


func _process(delta: float) -> void:
	_fade_in = minf(1.0, _fade_in + delta / 2.5)
	_hush_now = move_toward(_hush_now, hush, delta * 1.5)
	var music := MUSIC_DB - 13.0 * _hush_now
	_set_level("music", cos(night * PI * 0.5) * _fade_in, music)
	_set_level("music_night", sin(night * PI * 0.5) * _fade_in, music)
	_set_level("amb_day", cos(night * PI * 0.5) * _fade_in, AIR_DB)
	_set_level("amb_night", sin(night * PI * 0.5) * _fade_in, AIR_DB)
	_set_level("amb_rain", rain * _fade_in, RAIN_DB)
	var purr: AudioStreamPlayer = _loops.purr
	if purring and not purr.playing:
		purr.play()
	purr.volume_db = move_toward(purr.volume_db, 2.0 if purring else SILENT, delta * (160.0 if purring else 45.0))
	if not purring and purr.playing and purr.volume_db <= SILENT + 1.0:
		purr.stop()


func _set_level(key: String, share: float, db: float) -> void:
	_loops[key].volume_db = maxf(SILENT, linear_to_db(maxf(0.0001, share)) + db)


func play(key: String, pitch := 1.0) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	var sound := "chip_" + key if retro and key in RETRO else key
	voice.stream = _sounds[sound]
	voice.volume_db = LEVELS[sound]
	voice.pitch_scale = pitch
	if key == "pet":
		voice.pitch_scale = PET_STEPS.pick_random()
	elif key in VARIED:
		voice.pitch_scale = randf_range(0.93, 1.09)
	voice.play()


func _exit_tree() -> void:
	for player: AudioStreamPlayer in _loops.values():
		player.stop()
		player.stream = null
