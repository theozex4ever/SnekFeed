class_name Critter
extends Node2D
## A visitor that hops in, looks around, and leaves happier if greeted.

signal left

var key: String
var greeted := false
var _row: Dictionary
var _goal: Vector2
var _exit: Vector2
var _wait := 0.0
var _leaving := false
var _t := 0.0
var _hop := 0.0
var _joy := 0.0
var _sprite := Sprite2D.new()
var _bubble := Sprite2D.new()


func setup(p_key: String, area: Rect2, goal: Vector2) -> void:
	key = p_key
	_row = Data.find(Data.CRITTERS, key)
	_goal = goal
	_wait = Data.CRITTER_STAY
	var from_left := goal.x < area.get_center().x
	_exit = Vector2(area.position.x - 90 if from_left else area.end.x + 90, goal.y + randf_range(-30, 30))
	position = _exit
	_sprite.texture = load("res://art/critters/%s.svg" % key)
	_sprite.offset = Vector2(0, -_sprite.texture.get_height() * 0.4)
	add_child(_sprite)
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
	var target := _exit if _leaving else _goal
	var gap := target - position
	var moving := gap.length() > 4.0
	if moving:
		var speed := 34.0 if key == "snail" else 90.0 if _flies() else 62.0
		position += gap.normalized() * minf(gap.length(), (speed * (2.0 if _leaving else 1.4)) * delta)
		_hop += delta * (3.0 if key == "snail" else 9.0)
	elif _leaving:
		left.emit()
	else:
		_wait -= delta
		if _wait <= 0.0:
			_leaving = true
	var facing := -1.0 if moving and gap.x < 0.0 else 1.0 if moving else signf(_sprite.scale.x)
	var lift := absf(sin(_hop)) * (0.0 if key in ["snail", "ladybug"] else 9.0) if moving else 0.0
	if _flies():
		lift = 34.0 + sin(_t * 3.0) * 6.0 if moving or key == "moth" else 0.0
	lift += absf(sin(_joy * 10.0)) * 16.0 * minf(1.0, _joy)
	var breath := 0.03 * sin(_t * 3.2)
	var k: float = _row.size / _sprite.texture.get_width()
	var flap := 0.55 + 0.45 * absf(sin(_t * 7.0)) if key == "moth" else 1.0
	_sprite.scale = Vector2(facing * flap * (1.0 - breath), 1.0 + breath) * k
	_sprite.position.y = -lift
	_bubble.visible = not greeted and not _leaving
	_bubble.position = Vector2(0, -_row.size * 1.05 - lift - 6.0 + (0.0 if Prefs.calm else sin(_t * 4.0) * 3.0))


func hit(p: Vector2, slack := 0.0) -> bool:
	return not greeted and p.distance_to(position - Vector2(0, _row.size * 0.45)) < _row.size * 0.7 + slack


func greet() -> void:
	greeted = true
	_joy = 1.2
	_wait = minf(_wait, 3.0)
