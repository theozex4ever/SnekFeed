class_name PlayScenery
extends Node2D
## A wash of light between the player's garden and Snek. The lawn and every piece stay put.

const GLOW := preload("res://art/fx/glow.svg")
const SPARK := preload("res://art/fx/spark.svg")
# Clockwise from the upper left.
const BUBBLES := [Color("6addff75"), Color("ffa9df75"), Color("8cf8ee52"), Color("b999ff61")]
const TWILIGHT := [Color("362080b5"), Color("5e3498a8"), Color("164f8da1"), Color("492988ac")]
const BATH := [Color("82d8ed88"), Color("bcf6e770"), Color("9bd1ff80"), Color("a3f3e866")]

var night := false
var bathing := false
var bounds := Rect2()


func _init() -> void:
	hide()


func _draw() -> void:
	var corners := PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y),
	])
	draw_polygon(corners, PackedColorArray(TWILIGHT if night else (BATH if bathing else BUBBLES)))
	var unit := minf(bounds.size.x, bounds.size.y) / 540.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 412
	for i in 32:
		var at := bounds.position + Vector2(rng.randf(), rng.randf()) * bounds.size
		var size := rng.randf_range(4, 12) * unit
		var light := Color("ffde8b") if night else Color("fffef3")
		_stamp(GLOW, at, size * 4, Color(light, 0.34))
		if i % 3 == 0:
			_stamp(SPARK, at, size * 1.4, light)
		else:
			draw_circle(at, size * 0.22, Color(light, 0.8), true, -1, true)


func _stamp(texture: Texture2D, at: Vector2, size: float, tint: Color) -> void:
	draw_texture_rect(texture, Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false, tint)
