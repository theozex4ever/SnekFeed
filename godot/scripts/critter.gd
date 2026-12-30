class_name Critter
extends Node2D
## A visitor that hops in, looks around, and leaves happier if greeted.

signal left
signal answered(at: Vector2)

var key: String
var greeted := false
var invited := false
var greetings := 0
var _nap := 0.0
var _size: float
var _goal: Vector2
var _exit: Vector2
var _wait := 0.0
var _leaving := false
var _t := 0.0
var _hop := 0.0
var _reply_in := 0.0
var _joy := 0.0
var _blink := randf_range(1.0, 3.5)
var _facing := 1.0
var _flight := 0.0
var _open: Texture2D
var _closed: Texture2D
var _shadow := Sprite2D.new()
var _wing: Sprite2D
var _sprite := Sprite2D.new()
var _bubble := Sprite2D.new()


func setup(p_key: String, area: Rect2, goal: Vector2) -> void:
	key = p_key
	_size = Data.find(Data.CRITTERS, key).size * 1.25
	_goal = goal
	_wait = Data.CRITTER_STAY
	var from_left := goal.x < area.get_center().x
	_exit = Vector2(area.position.x - 90 if from_left else area.end.x + 90, goal.y + randf_range(-30, 30))
	position = _exit
	_facing = 1.0 if from_left else -1.0
	_shadow.texture = preload("res://art/fx/glow.svg")
	_shadow.modulate = Color(0.2, 0.32, 0.3, 0.4)
	add_child(_shadow)
	var art := "res://art/critters/" + key
	var body := art + "_body" if _flies() else art
	_open = load(body + ".svg")
	_closed = load(body + "_blink.svg")
	add_child(_sprite)
	if _flies():
		_wing = Sprite2D.new()
		_sprite.add_child(_wing)
		if key == "moth":
			_wing.texture = load(art + "_wings.svg")
			_wing.show_behind_parent = true
		else:
			_wing.texture = load(art + "_wing.svg")
			# Rotate around the shoulder, at (30, 65) in the SVG.
			_wing.position = Vector2(-0.2, 0.15) * _open.get_width()
			_wing.offset = -_wing.position
	_pose(0.0, true)
	_bubble.texture = preload("res://art/icons/heart.svg")
	_bubble.scale = Vector2.ONE * 22.0 / _bubble.texture.get_width()
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_bubble.material = bright
	add_child(_bubble)


func _flies() -> bool:
	return key == "moth" or key == "bird"


func _process(delta: float) -> void:
	_t += delta
	_joy = maxf(0.0, _joy - delta)
	_nap = maxf(0.0, _nap - delta)
	if _reply_in > 0.0:
		_reply_in -= delta
		if _reply_in <= 0.0:
			if greetings >= Data.FRIEND_AT and key == "hedgehog":
				_nap = 2.6
				_joy = 0.0
			else:
				_joy = 1.2
			answered.emit(position + _sprite.position - Vector2(0, _size))
	var target := _exit if _leaving else _goal
	var gap := target - position
	var moving := gap.length() > 4.0
	if moving:
		_facing = -1.0 if gap.x < 0.0 else 1.0
		var speed := 34.0 if key == "snail" else 90.0 if _flies() else 62.0
		position += gap.normalized() * minf(gap.length(), (speed * (2.0 if _leaving else 1.4)) * delta)
		_hop += delta * (3.0 if key == "snail" else 9.0)
	elif _leaving:
		left.emit()
	else:
		_wait -= delta
		if _wait <= 0.0:
			_leaving = true
	_pose(delta, moving)


func _pose(delta: float, moving: bool) -> void:
	var calm := Prefs.calm
	var sleepy := key == "moth"
	var lift := 0.0
	var stretch := 0.0
	var angle := 0.0
	if not calm:
		_blink -= delta
		if _blink <= -0.14:
			_blink = randf_range(2.0, 4.8)
		stretch = 0.03 * sin(_t * 3.2)
		if moving and not _flies():
			var step := absf(sin(_hop))
			var crawl := key in ["snail", "ladybug"]
			lift = step * (1.0 if crawl else 9.0)
			stretch = (step - 0.6) * (0.08 if crawl else 0.22)
		else:
			angle = 0.06 * sin(_t * 1.6) if sleepy else 0.15 * pow(maxf(0.0, sin(_t * 2.2)), 3)
		if _joy > 0.0:
			var jump := 1.0 - _joy / 1.2
			if greetings >= Data.FRIEND_AT and key in ["bunny", "frog"]:
				lift += absf(sin(jump * PI * (2 if key == "bunny" else 1))) * (38.0 if key == "bunny" else 54.0)
			else:
				lift += sin(jump * PI) * (17.0 if sleepy else 32.0)
				angle += TAU * smoothstep(0.1, 0.9, jump)
			stretch += 0.09 * sin(jump * TAU)
	_sprite.texture = _closed if _nap > 0 or (not calm and (_blink < 0.0 or _joy > 0.7)) else _open
	if _flies():
		if sleepy:
			lift += 34.0 if calm else 34.0 + sin(_t * 1.9) * 3.0
			_wing.scale.x = 1.0 if calm else 0.8 + 0.2 * cos(_t * 6.0)
		else:
			_flight = move_toward(_flight, 1.0 if moving else 0.0, delta * 4.0)
			_wing.scale = Vector2.ONE * (0.7 if calm else 0.7 + 0.3 * _flight)
			lift += 0.0 if calm else _flight * (34.0 + sin(_t * 3.0) * 5.0)
			_wing.rotation = -1.15 if calm else lerpf(-1.15, -0.45 + sin(_t * 18.0) * 0.65, _flight)
	_sprite.rotation = angle * _facing
	_sprite.scale = Vector2(_facing * (1.0 - stretch), 1.0 + stretch) * _size / _open.get_width()
	_sprite.position.y = -lift - _size * 0.4 * (1.0 + stretch)
	var near := 1.0 - lift / 120.0
	_shadow.scale = Vector2(1.1, 0.28) * _size * near / _shadow.texture.get_width()
	_shadow.modulate.a = 0.45 * near
	_bubble.visible = not greeted and not _leaving
	_bubble.position.y = -_size - lift - 6.0 + (0.0 if calm else sin(_t * 4.0) * 3.0)


func hit(p: Vector2, slack := 0.0) -> bool:
	return not greeted and p.distance_to(position + _sprite.position) < _size * 0.7 + slack


func can_reply() -> bool:
	return not _leaving and position.distance_to(_goal) <= 4.0


## A social response leaves the player's greeting and gift available.
func reply(to: Vector2) -> void:
	_facing = -1.0 if to.x < position.x else 1.0
	_reply_in = 0.48
	_wait = maxf(_wait, 2.0)


func greet(total: int) -> void:
	greeted = true
	greetings = total
	_nap = 0.0
	_joy = 1.2
	# Give friends enough time to finish a shared routine even if tapped on arrival.
	if greetings >= Data.FRIEND_AT:
		_wait = 20.0 if greetings >= Data.BEST_FRIEND_AT else 14.0
	else:
		_wait = minf(_wait, 3.0)
