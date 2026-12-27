class_name Butterfly
extends Node2D
## The golden butterfly. Tap it before it flutters away.

signal left

const SIZE := 44.0

var area: Rect2
var _vel: Vector2
var _goal: Vector2
var _t := 0.0
var _life := Data.BUTTERFLY_LIFETIME
var _wings: Array[Sprite2D] = []


func setup(p_area: Rect2) -> void:
	area = p_area
	var from_left := randf() < 0.5
	position = Vector2(area.position.x - 40 if from_left else area.end.x + 40, area.position.y + randf_range(0.2, 0.8) * area.size.y)
	_vel = Vector2(60 if from_left else -60, 0)
	_goal = area.get_center()
	var glow := Sprite2D.new()
	glow.texture = preload("res://art/fx/glow.svg")
	glow.material = Garden.additive()
	glow.modulate = Color(1.0, 0.8, 0.3, 0.55)
	glow.scale = Vector2.ONE * 1.1
	add_child(glow)
	for side: float in [-1.0, 1.0]:
		var wing := Sprite2D.new()
		wing.texture = preload("res://art/fx/wing.svg")
		wing.centered = false
		wing.offset = Vector2(0, -wing.texture.get_height() * 0.53)
		wing.set_meta("side", side)
		add_child(wing)
		_wings.append(wing)
	var body := Sprite2D.new()
	body.texture = preload("res://art/fx/wing_body.svg")
	body.scale = Vector2.ONE * SIZE * 0.95 / body.texture.get_width()
	add_child(body)


func _process(delta: float) -> void:
	_t += delta
	_life -= delta
	if randf() < delta * 0.7:
		_goal = area.position + Vector2(randf_range(0.1, 0.9), randf_range(0.15, 0.85)) * area.size
	if _life < 2.5:
		_goal = Vector2(position.x + signf(_vel.x) * 400.0, area.position.y - 160.0)
	_vel = _vel.lerp((_goal - position).limit_length(95.0), minf(1.0, delta * 1.2))
	position += _vel * delta + Vector2(0, sin(_t * 4.0) * 20.0 * delta)
	rotation = lerp_angle(rotation, clampf(_vel.x / 95.0, -1, 1) * 0.35, delta * 4.0)
	var open := 0.22 + 0.78 * absf(sin(_t * 9.0))
	for wing in _wings:
		wing.scale = Vector2(wing.get_meta("side") * open, 1.0) * SIZE / wing.texture.get_width()
	if _life <= 0.0:
		left.emit()


func hit(p: Vector2, slack := 0.0) -> bool:
	return position.distance_to(p) < 38.0 * scale.x + slack
