class_name Bubbles
extends Node2D
## Bubble time: bubbles drift up through the garden and every pop plays the next note of a
## tune. There is no way to lose. Snek joins in and bumps bubbles too.

signal popped(at: Vector2, golden: bool, combo: int, by_snek: bool)
signal finished(count: int)

const KINDS: Array[String] = ["blue", "pink", "mint"]
const RADIUS := Vector2(19, 34)
const POP_SECONDS := 0.22
## Nursery tunes everyone knows and nobody owns, as semitones above C5.
const TUNES := [
	[0, 0, 7, 7, 9, 9, 7, 5, 5, 4, 4, 2, 2, 0, 7, 7, 5, 5, 4, 4, 2, 7, 7, 5, 5, 4, 4, 2, 0, 0, 7, 7, 9, 9, 7, 5, 5, 4, 4, 2, 2, 0],
	[4, 4, 5, 7, 7, 5, 4, 2, 0, 0, 2, 4, 4, 2, 2, 4, 4, 5, 7, 7, 5, 4, 2, 0, 0, 2, 4, 2, 0, 0],
	[0, 0, 0, 2, 4, 4, 2, 4, 5, 7, 12, 12, 12, 7, 7, 7, 4, 4, 4, 0, 0, 0, 7, 5, 4, 2, 0],
]


class Bubble:
	var pos: Vector2
	var radius: float
	var speed: float
	var kind: String
	var phase := randf() * TAU
	var age := 0.0
	var gone := -1.0  ## seconds since the pop, or negative while whole


var area := Rect2():
	set(next):  # keep live bubbles in reach when the screen turns
		if area.has_area():
			for b in _bubbles:
				b.pos = next.position + (b.pos - area.position) / area.size * next.size
		area = next
var zoom := 1.0  ## bubbles float in front of the garden, so they stay as easy to pop when it grows
var running := false
var paused := false  ## while a dialog covers the garden
var count := 0
var combo := 0

var _bubbles: Array[Bubble] = []
var _left := 0.0
var _next := 0.0
var _calm_for := 0.0
var _tune: Array = TUNES[0]
var _tune_no := -1
var _note := 0
var _art := {}


func _init() -> void:
	for kind: String in KINDS + ["gold"]:
		_art[kind] = load("res://art/bubbles/%s.svg" % kind)
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # they glow a little at night
	material = bright
	set_process(false)


func start() -> void:
	running = true
	count = 0
	combo = 0
	_left = Data.BUBBLE_SECONDS
	_next = 0.0
	_note = 0
	_tune_no = (_tune_no + 1) % TUNES.size()
	_tune = TUNES[_tune_no]
	_bubbles.clear()
	set_process(true)


func stop() -> void:
	running = false
	_bubbles.clear()
	set_process(false)
	queue_redraw()


## Pitch of the note the latest pop plays.
func pitch() -> float:
	return pow(2.0, _tune[(_note - 1) % _tune.size()] / 12.0)


## Pops whatever is under `p`. Returns whether anything was.
func touch(p: Vector2, slack := 0.0, by_snek := false) -> bool:
	for i in range(_bubbles.size() - 1, -1, -1):
		var b := _bubbles[i]
		if b.gone < 0.0 and b.age > 0.25 and p.distance_to(b.pos) < b.radius + slack:
			_pop(b, by_snek)
			return true
	return false


func _pop(b: Bubble, by_snek: bool) -> void:
	b.gone = 0.0
	count += 1
	combo += 1
	_calm_for = 0.0
	_note += 1
	popped.emit(b.pos, b.kind == "gold", combo, by_snek)


## The bubble Snek would most like to bump, or INF.
func nearest(to: Vector2) -> Vector2:
	var best := Vector2.INF
	for b in _bubbles:
		if b.gone < 0.0 and area.grow(-20).has_point(b.pos) and (not best.is_finite() or to.distance_squared_to(b.pos) < to.distance_squared_to(best)):
			best = b.pos
	return best


func _process(delta: float) -> void:
	advance(minf(delta, 0.1))


func advance(dt: float) -> void:
	if not running or paused:
		return
	_left -= dt
	_next -= dt
	_calm_for += dt
	if _calm_for > Data.BUBBLE_STREAK_GAP:
		combo = 0
	if _left > 0.0 and _next <= 0.0:
		_next = randf_range(0.2, 0.5)
		_blow()
	for b in _bubbles:
		b.age += dt
		if b.gone >= 0.0:
			b.gone += dt
		else:
			b.pos += Vector2(0.0 if Prefs.calm else sin(b.age * 1.7 + b.phase) * 20.0, -b.speed) * dt
	_bubbles = _bubbles.filter(func(b: Bubble) -> bool:
		return b.gone < POP_SECONDS and b.pos.y > area.position.y - b.radius * 2.0)
	if _left <= 0.0 and _bubbles.is_empty():
		running = false
		set_process(false)
		finished.emit(count)
	queue_redraw()


func _blow() -> void:
	var b := Bubble.new()
	b.radius = randf_range(RADIUS.x, RADIUS.y) * zoom
	b.kind = "gold" if randf() < 0.07 else KINDS.pick_random()
	b.speed = randf_range(52.0, 88.0) * zoom * (1.25 if b.kind == "gold" else 1.0)
	# Half rise from the bottom edge, half appear mid-garden so the first pop comes at once.
	var low := randf() < 0.5
	b.pos = area.position + Vector2(randf_range(0.08, 0.92), 1.0 if low else randf_range(0.45, 0.9)) * area.size
	_bubbles.append(b)


func _draw() -> void:
	for b in _bubbles:
		var tex: Texture2D = _art[b.kind]
		if b.gone >= 0.0:
			var k := b.gone / POP_SECONDS
			draw_set_transform(b.pos)
			for i in 8:
				var out := Vector2.from_angle(TAU * i / 8.0 + b.phase) * b.radius
				draw_line(out * (0.8 + k * 0.5), out * (1.0 + k * 0.7), Color(1, 1, 1, 1.0 - k), 3.0 * (1.0 - k) + 0.5, true)
			continue
		var grow := minf(1.0, b.age / 0.35)
		grow = 1.0 - pow(1.0 - grow, 3.0)
		var wobble := 0.0 if Prefs.calm else sin(b.age * 5.0 + b.phase) * 0.05
		var r := b.radius * grow
		draw_set_transform(b.pos, 0.0 if Prefs.calm else sin(b.age + b.phase) * 0.2, Vector2(1.0 + wobble, 1.0 - wobble))
		draw_texture_rect(tex, Rect2(-r, -r, r * 2.0, r * 2.0), false)
	draw_set_transform(Vector2.ZERO)
