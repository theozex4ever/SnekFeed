class_name FX
extends Node2D
## Juice: floating hearts, sparkles, crumbs, zZz and popup numbers, drawn in one node.

const MAX := 220

const HEART := preload("res://art/icons/heart.svg")
const SPARK := preload("res://art/fx/spark.svg")
const NOTE := preload("res://art/icons/song.svg")
const PETAL := preload("res://art/fx/petal.svg")
const DOT := preload("res://art/fx/dot.svg")
const BUBBLE := preload("res://art/bubbles/blue.svg")
const RING_POINTS := 40


class Bit:
	var kind: String
	var pos: Vector2
	var vel: Vector2
	var life: float
	var span: float
	var size: float
	var color: Color
	var text := ""
	var phase := randf() * TAU


var font: Font
var zoom := 1.0  ## keeps words readable when the garden zooms out
var _bits: Array[Bit] = []


func _add(kind: String, pos: Vector2, vel: Vector2, life: float, size: float, color: Color, text := "") -> void:
	if _bits.size() >= MAX:
		_bits.pop_front()
	var b := Bit.new()
	b.kind = kind
	b.pos = pos
	b.vel = vel
	b.life = life
	b.span = life
	b.size = size
	b.color = color
	b.text = text
	_bits.append(b)


func hearts(at: Vector2, n := 4) -> void:
	for _i in n:
		var from := at + Vector2(randf_range(-12, 12), randf_range(-6, 6))
		_add("heart", from, Vector2(randf_range(-30, 30), randf_range(-95, -55)), randf_range(0.8, 1.3), randf_range(12, 21), Color.WHITE)


func sparkles(at: Vector2, n := 8, color := Data.BUTTER, spread := 40.0) -> void:
	for _i in n:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(20, spread * 2.5)
		_add("spark", at, v, randf_range(0.5, 1.0), randf_range(9, 18), color)


func crumbs(at: Vector2, color: Color, n := 6) -> void:
	for _i in n:
		_add("crumb", at, Vector2(randf_range(-70, 70), randf_range(-120, -40)), randf_range(0.4, 0.7), randf_range(4, 8), color)


## What drifts off a special skin.
func trail(kind: String, at: Vector2) -> void:
	if kind == "bubble":
		_add("bubble", at, Vector2(randf_range(-10, 10), randf_range(-34, -20)), randf_range(1.2, 2.0), randf_range(7, 14), Color.WHITE)
	elif kind == "spark":
		_add("spark", at, Vector2(randf_range(-14, 14), randf_range(-30, -6)), randf_range(0.6, 1.1), randf_range(9, 17), Color(1.0, 0.93, 0.62))


func petals(at: Vector2, leaves: bool) -> void:
	var spread := 18.0 if leaves else 52.0
	for i in (5 if leaves else 14):
		var pos := at + Vector2(randf_range(-spread, spread), randf_range(-16, 12))
		var color := Data.MINT_DEEP if leaves else Data.PINK.lerp(Data.WHITE, randf() * 0.65)
		_add("petal", pos, Vector2(randf_range(-20, 20), randf_range(32, 48)), 1.2 if leaves else 2.5, randf_range(10, 18), color)


func ring(at: Vector2, color := Data.WHITE, size := 60.0) -> void:
	_add("ring", at, Vector2.ZERO, 0.5, size, color)


func popup(at: Vector2, text: String, color := Data.PINK_DEEP, size := 24.0) -> void:
	_add("text", at, Vector2(randf_range(-8, 8), -55), 1.2, size, color, text)


func hum(at: Vector2) -> void:
	_add("note", at, Vector2(randf_range(-14, 22), -34), 1.7, 24.0, Color.WHITE)


func zzz(at: Vector2) -> void:
	_add("text", at, Vector2(14, -22), 2.2, 20.0, Data.LILAC_DEEP, "z")


func _process(delta: float) -> void:
	if _bits.is_empty():
		return
	for b in _bits:
		b.life -= delta
		b.pos += b.vel * delta
		match b.kind:
			"crumb": b.vel.y += 420.0 * delta
			"spark": b.vel *= maxf(0.0, 1.0 - 3.0 * delta)
			"heart", "note", "bubble", "petal": b.pos.x += sin(b.life * 6.0 + b.phase) * 20.0 * delta
	_bits = _bits.filter(func(b: Bit) -> bool: return b.life > 0.0)
	queue_redraw()


func _draw() -> void:
	for b in _bits:
		var k := b.life / b.span
		var c := b.color
		c.a *= minf(1.0, k * 2.0)
		match b.kind:
			"heart":
				# Pops in past full size, then settles.
				var grow := minf(1.0, (1.0 - k) * 6.0)
				_stamp(HEART, b.pos, b.size * (0.4 + 0.6 * grow + 0.25 * sin(grow * PI)), sin(b.life * 5.0 + b.phase) * 0.25, c)
			"note":
				_stamp(NOTE, b.pos, b.size, sin(b.life * 4.0 + b.phase) * 0.3, c)
			"spark":
				_stamp(SPARK, b.pos, b.size * (0.4 + k), b.life * 3.0, c)
			"bubble":
				_stamp(BUBBLE, b.pos, b.size * minf(1.0, (1.0 - k) * 5.0), 0.0, c)
			"petal":
				_stamp(PETAL, b.pos, b.size, b.phase + 2.8 * b.life, c)
			"crumb":
				_stamp(DOT, b.pos, b.size * k + 1.0, 0.0, b.color)
			"ring":
				var e := 1.0 - k * k
				c.a = k * 0.8
				draw_arc(b.pos, b.size * e, 0, TAU, RING_POINTS, c, 5.0 * k + 1.0, true)
			"text":
				var size := int(b.size * zoom * (1.0 + 0.35 * maxf(0.0, 1.0 - (1.0 - k) * 8.0)))
				var at := b.pos - Vector2(font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 0)
				draw_string_outline(font, at, b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(7 * zoom), Color(1, 1, 1, c.a))
				draw_string(font, at, b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


func _stamp(tex: Texture2D, at: Vector2, size: float, angle: float, color: Color) -> void:
	draw_set_transform(at, angle, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size * 0.5, -size * 0.5, size, size), false, color)
	draw_set_transform(Vector2.ZERO)
