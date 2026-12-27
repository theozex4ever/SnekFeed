class_name Weather
extends Node2D
## A passing shower: drops that splash where they land, wet ground, and a rainbow afterwards if
## the sun is out. Purely for looks and sound; Game decides when it rains.

signal cleared

const DROPS := 170
const FALL_SECONDS := 0.42
const SPLASH_SECONDS := 0.4
const HEIGHT := 430.0
const SLANT := Vector2(-0.16, 1.0)
const RAINBOW_SECONDS := 16.0
const DROP := preload("res://art/fx/drop.svg")
const SPLASH := preload("res://art/fx/splash.svg")


class Drop:
	var at: Vector2  ## where it lands
	var age: float
	var size: float


var raining := false
var wet := 0.0  ## how hard it rains, 0 to 1
var soaked := 0.0  ## how wet the ground is; it dries slowly
var sunny := true  ## only daylight makes a rainbow

var _left := 0.0
var _drops: Array[Drop] = []
var _where := Rect2(0, 0, 1, 1)
var _zoom := 1.0
var _bow := ColorRect.new()
var _bow_age := RAINBOW_SECONDS


func _init() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/rainbow.gdshader")
	_bow.material = paint
	_bow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bow.visible = false
	add_child(_bow)


## `garden` holds the rainbow. Rain falls on `ground`, everything the screen shows.
func cover(garden: Rect2, ground: Rect2) -> void:
	_where = ground
	_zoom = garden.size.length() / 930.0
	_bow.size = Vector2(garden.size.x, garden.size.x * 0.5)
	_bow.position = Vector2(garden.position.x, garden.position.y + garden.size.y * 0.1)


func start(seconds: float) -> void:
	raining = true
	_left = seconds
	_bow_age = RAINBOW_SECONDS


## Clear skies at once, without a rainbow.
func stop() -> void:
	raining = false
	wet = 0.0
	soaked = 0.0
	_drops.clear()
	_bow_age = RAINBOW_SECONDS
	_bow.visible = false
	queue_redraw()


func _process(delta: float) -> void:
	advance(minf(delta, 0.1))


func advance(dt: float) -> void:
	if raining:
		_left -= dt
		if _left <= 0.0:
			raining = false
			if sunny:
				_bow_age = 0.0
			cleared.emit()
	wet = move_toward(wet, 1.0 if raining else 0.0, dt / 4.0)
	soaked = move_toward(soaked, 1.0 if raining else 0.0, dt / (14.0 if raining else 28.0))
	_shine(dt)
	if wet <= 0.0 and _drops.is_empty():
		return
	for d in _drops:
		d.age += dt
	_drops = _drops.filter(func(d: Drop) -> bool: return d.age < FALL_SECONDS + SPLASH_SECONDS)
	# Reduced motion keeps the splashes and leaves out the falling streaks.
	var most := DROPS / 3 if Prefs.calm else DROPS
	var fresh := mini(int(wet * most) - _drops.size(), ceili(dt * most * 1.6))
	for _i in fresh:
		var d := Drop.new()
		d.at = _where.position + Vector2(randf_range(-0.02, 1.08), randf()) * _where.size
		d.age = FALL_SECONDS if Prefs.calm else randf() * dt
		d.size = randf_range(0.75, 1.2) * _zoom
		_drops.append(d)
	queue_redraw()


func _shine(dt: float) -> void:
	_bow.visible = _bow_age < RAINBOW_SECONDS
	if _bow.visible:
		_bow_age += dt
		_bow.modulate.a = smoothstep(0.0, 4.0, _bow_age) * (1.0 - smoothstep(RAINBOW_SECONDS - 6.0, RAINBOW_SECONDS, _bow_age))


func _draw() -> void:
	var tilt := SLANT.angle() - PI * 0.5
	for d in _drops:
		if d.age >= FALL_SECONDS:
			continue
		var k := d.age / FALL_SECONDS
		draw_set_transform(d.at - SLANT * HEIGHT * _zoom * (1.0 - k), tilt, Vector2(d.size, d.size))
		draw_texture_rect(DROP, Rect2(-4, -40, 8, 40), false, Color(1, 1, 1, minf(1.0, k * 4.0)))
	for d in _drops:
		var k := (d.age - FALL_SECONDS) / SPLASH_SECONDS
		if k < 0.0:
			continue
		var wide := d.size * (12.0 + 24.0 * k)
		draw_set_transform(d.at)
		draw_texture_rect(SPLASH, Rect2(-wide * 0.5, -wide * 0.3, wide, wide * 0.6), false, Color(1, 1, 1, 1.0 - k))
	draw_set_transform(Vector2.ZERO)
