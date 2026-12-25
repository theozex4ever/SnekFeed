extends Node
## Autoload "Sfx": music and pooled sound effects, rendered by tools/make_godot_audio.py.

const VOICES := 10
const NAMES: Array[String] = [
	"pet", "plop", "buy", "munch", "level", "flutter", "deny", "shed", "tap", "badge", "greet",
]
## Quick sounds vary in pitch so repeats never grate.
const VARIED: Array[String] = ["pet", "plop", "munch", "tap", "greet"]
const PET_STEPS: Array[float] = [1.0, 1.122, 1.26, 1.498, 1.682]  # a pentatonic ladder

var muted := false:
	set(value):
		muted = value
		AudioServer.set_bus_mute(0, value)

var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _music := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in NAMES:
		_sounds[key] = load("res://audio/%s.wav" % key)
	for _i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects"
		add_child(voice)
		_voices.append(voice)
	var stream: AudioStreamOggVorbis = load("res://audio/music.ogg")
	stream.loop = true
	_music.stream = stream
	_music.bus = &"Music"
	_music.volume_db = -40.0
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", -4.0, 2.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)


func play(key: String) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _sounds[key]
	voice.pitch_scale = 1.0
	if key == "pet":
		voice.pitch_scale = PET_STEPS.pick_random()
	elif key in VARIED:
		voice.pitch_scale = randf_range(0.92, 1.1)
	voice.play()


func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
