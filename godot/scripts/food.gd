class_name Food
extends Node2D
## A snack falling into, or waiting in, the garden. Feeding owns whether it exists.

signal landed

const SIZE := 42.0

var bite := 0.0
var _drop: float
var _fall := 0.0
var _down := false
var _t := randf() * 5.0
var _squash := 0.0
var _shadow := Sprite2D.new()
var _sprite := Sprite2D.new()


func setup(key: String, at: Vector2, height: float) -> void:
	position = at
	_drop = height
	_shadow.texture = preload("res://art/fx/glow.svg")
	_shadow.modulate = Color(0.2, 0.32, 0.3, 0.4)
	_sprite.texture = load("res://art/snacks/%s.svg" % key)
	add_child(_shadow)
	add_child(_sprite)
	_pose()  # a new snack can draw before its first physics update


func _process(delta: float) -> void:
	_t += delta
	_squash = move_toward(_squash, 0.0, delta * 2.2)
	if not _down:
		_fall += 900.0 * delta
		_drop -= _fall * delta
		if _drop <= 0.0:
			_drop = 0.0
			_squash = clampf(_fall / 1500.0, 0.0, 0.35)
			if _fall > 220.0:
				_fall *= -0.35
			else:
				_down = true
				landed.emit()
	_pose()


func _pose() -> void:
	var near := clampf(1.0 - _drop / 260.0, 0.3, 1.0)
	var size := SIZE * (1.0 - 0.8 * bite)
	var bob := sin(_t * 3.0) * 1.5 if _down and not Prefs.calm else 0.0
	_shadow.position = Vector2(0, SIZE * 0.36)
	_shadow.scale = Vector2(0.42, 0.16) * near * (1.0 - 0.7 * bite)
	_sprite.position = Vector2(0, bob - _drop + size * _squash * 0.4)
	_sprite.scale = Vector2(1.0 + _squash, 1.0 - _squash) * size / _sprite.texture.get_width()
