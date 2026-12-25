class_name SkinPreview
extends Control
## A tiny Snek in one skin, for the wardrobe.

const EYE := Color8(62, 48, 68)

var skin: Dictionary
var known := true


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var u := minf(size.x, size.y) / 60.0
	var mid := size * 0.5
	if not known:
		draw_circle(mid, 22 * u, Color8(234, 228, 238), true, -1, true)
		draw_string(Look.bold, mid + Vector2(-6, 9) * u, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * u), Data.INK_SOFT)
		return
	for outline: bool in [true, false]:
		for i in range(22, -1, -1):
			var at := mid + Vector2(14 - i * 1.55, 4 + sin(i * 0.36) * 7.0) * u
			var r := (8.0 - 5.2 * pow(i / 22.0, 2.0)) * u
			var c := _color(i)
			if outline:
				draw_circle(at, r + 1.6 * u, c.darkened(0.36), true, -1, true)
			else:
				if i % 5 == 3 and skin.pattern != 4:
					c = skin.mark
				draw_circle(at, r, c, true, -1, true)
	var head := mid + Vector2(15, 0) * u
	draw_circle(head, 12.4 * u, _color(0).darkened(0.36), true, -1, true)
	draw_circle(head, 11 * u, _color(0), true, -1, true)
	for s: float in [-1.0, 1.0]:
		draw_circle(head + Vector2(s * 4.4, -1) * u, 3.1 * u, EYE, true, -1, true)
		draw_circle(head + Vector2(s * 4.4 - 1, -2.2) * u, 1.1 * u, Color.WHITE, true, -1, true)
		draw_circle(head + Vector2(s * 7.0, 3.6) * u, 1.7 * u, Color(1, 0.5, 0.6, 0.6), true, -1, true)


func _color(i: int) -> Color:
	if skin.pattern == 4:
		return Color.WHITE.lerp(Color.from_hsv(i / 24.0, 1.0, 1.0), 0.45)
	return skin.body
