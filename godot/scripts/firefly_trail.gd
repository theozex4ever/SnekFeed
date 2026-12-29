class_name FireflyTrail
extends Node2D
## One stroke plants a short line of fireflies. Snek visits them in drawing order.

const SPACING := 52.0
const LIMIT := 16
const GLOW := preload("res://art/fx/glow.svg")

var active := false
var drawing := false
var points := PackedVector2Array()
var visited := 0
var _time := 0.0


func _init() -> void:
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = bright
	set_process(false)


func start() -> void:
	active = true
	points.clear()
	visited = 0
	set_process(true)
	queue_redraw()


func stop() -> void:
	active = false
	drawing = false
	points.clear()
	visited = 0
	set_process(false)
	queue_redraw()


func begin(at: Vector2) -> void:
	if visited < points.size():
		return
	start()
	drawing = true
	points.append(at)


func extend(at: Vector2) -> void:
	while points.size() < LIMIT and points[-1].distance_to(at) >= SPACING:
		points.append(points[-1].move_toward(at, SPACING))


func target() -> Vector2:
	return points[visited] if not drawing and visited < points.size() else Vector2.INF


func resize(before: Rect2, after: Rect2) -> void:
	for i in points.size():
		points[i] = after.position + (points[i] - before.position) / before.size * after.size


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if points.size() > 1:
		draw_polyline(points, Color("82673e80"), 6.0, true)
		draw_polyline(points, Color("fff6ac"), 3.0, true)
	for i in points.size():
		var at := points[i]
		var pulse := 0.5 if Prefs.calm else 0.5 + 0.5 * sin(_time * 4.0 + i)
		var lit := i < visited
		var size := (84.0 if lit else 45.0) + pulse * 14.0
		draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, Color("ffdf59"))
		for side in [-1, 1]:
			draw_circle(at + Vector2(side * 7, -6), 5.0, Color("fffdf1dc"), true, -1, true)
		draw_circle(at, 9, Color("76533e"), true, -1, true)
		draw_circle(at, 6, Color("fffcb0") if lit else Color("ffbc49"), true, -1, true)
		draw_circle(at + Vector2(-2, -2), 2.5, Color.WHITE, true, -1, true)
