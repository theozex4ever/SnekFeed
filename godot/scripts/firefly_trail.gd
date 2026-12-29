class_name FireflyTrail
extends Node2D
## A stroke plants a line of fireflies. Snek carries their light to the buds in drawing order.

const SPACING := 52.0
const LIMIT := 16
const GLOW := preload("res://art/fx/glow.svg")
const FIREFLY := preload("res://art/icons/firefly.svg")
const BUD := preload("res://art/play/bud.svg")
const BLOOM := preload("res://art/play/bloom.svg")
const SPARK := preload("res://art/fx/spark.svg")
const FLOWERS := 3

var active := false
var drawing := false
var points := PackedVector2Array()
var visited := 0
var flowers := PackedVector2Array()
var blooms := 0
var _opened := PackedFloat32Array()
var _bounds := Rect2()
var _hand := Vector2.ZERO
var _time := 0.0
var _zoom := 1.0
var _round := 0


func _init() -> void:
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = bright
	set_process(false)


func start() -> void:
	active = true
	drawing = false
	_round = 0
	points.clear()
	visited = 0
	_plant()
	set_process(true)
	queue_redraw()


func _plant() -> void:
	blooms = 0
	_opened.resize(FLOWERS)
	_opened.fill(-1.0)
	flowers.clear()
	for i in FLOWERS:
		var u := 0.16 + i * 0.34
		var v := 0.26 if (i + _round) % 2 == 0 else 0.74
		var uv := Vector2(v, u) if _bounds.size.y > _bounds.size.x else Vector2(u, v)
		flowers.append(_bounds.position + uv * _bounds.size)


func stop() -> void:
	active = false
	drawing = false
	points.clear()
	flowers.clear()
	blooms = 0
	visited = 0
	set_process(false)
	queue_redraw()


func begin(at: Vector2) -> void:
	if not active or visited < points.size():
		return
	if blooms == FLOWERS:
		_round += 1
		_plant()
	points.clear()
	visited = 0
	drawing = true
	_hand = at
	points.append(at)


func extend(at: Vector2) -> void:
	var spacing := SPACING * _zoom
	while points.size() < LIMIT and points[-1].distance_to(at) >= spacing:
		points.append(points[-1].move_toward(at, spacing))
	_hand = at if points.size() < LIMIT else points[-1]


func target() -> Vector2:
	return points[visited] if not drawing and visited < points.size() else Vector2.INF


## Only a visit by Snek opens a flower. Partial gardens persist through multiple strokes.
func visit() -> Vector2:
	var at := points[visited]
	visited += 1
	for i in flowers.size():
		if _opened[i] < 0 and flowers[i].distance_to(at) <= 59.0 * _zoom:
			_opened[i] = _time
			blooms += 1
			return flowers[i]
	return Vector2.INF


func resize(before: Rect2, after: Rect2, zoom: float) -> void:
	_zoom = zoom
	_bounds = after
	for path: PackedVector2Array in [points, flowers]:
		for i in path.size():
			path[i] = after.position + (path[i] - before.position) / before.size * after.size


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var path := points.duplicate()
	if drawing and points[-1] != _hand:
		path.append(_hand)
	if path.size() > 1:
		draw_polyline(path, Color("ffc44d47"), 13 * _zoom, true)
		draw_polyline(path, Color("ffeda8"), 3 * _zoom, true)
	for i in points.size():
		var at := points[i]
		var lit := i < visited
		var pulse := 0.5 if Prefs.calm else 0.5 + 0.5 * sin(_time * 4.0 + i)
		_stamp(GLOW, at, (92.0 if lit else 60.0) + pulse * 15, Color("ffcc61"))
		if lit:
			_stamp(SPARK, at, 25, Color("fffac9"))
		else:
			_stamp(FIREFLY, at, 36)
	for i in flowers.size():
		var at := flowers[i]
		var open := _opened[i] >= 0.0
		var age := _time - _opened[i]
		var pop := 0.0 if Prefs.calm or not open else sin(PI * minf(age * 2.6, 1.0))
		_stamp(GLOW, at, 142 + pop * 70, Color("fff18baa") if open else Color("e79fff99"))
		_stamp(BLOOM if open else BUD, at, (82 if open else 72) + pop * 24)
		if open and blooms == FLOWERS:
			for n in 5:
				var angle := n * TAU / 5 + (0.0 if Prefs.calm else _time * 0.55)
				_stamp(SPARK, at + Vector2.from_angle(angle) * 50 * _zoom, 13, Color("fffac4"))
	if drawing:
		_stamp(GLOW, _hand, 100, Color("ffe689"))
		_stamp(FIREFLY, _hand, 62)


func _stamp(texture: Texture2D, at: Vector2, size: float, tint := Color.WHITE) -> void:
	var side := Vector2.ONE * size * _zoom
	draw_texture_rect(texture, Rect2(at - side * 0.5, side), false, tint)
