class_name Bath
extends Node2D
## A close-up in the UI canvas. The garden pose and any meal in progress stay intact.

signal rinsed

const TUB := preload("res://art/menus/tub.svg")
const SPONGE := preload("res://art/icons/sponge.svg")
const SHOWER := preload("res://art/icons/shower.svg")
const BUBBLE := preload("res://art/bubbles/blue.svg")
const DUCK := preload("res://art/critters/duck.svg")
const SPARK := preload("res://art/fx/spark.svg")
const PATCHES := 9
const REACH := 70.0
const LATHER_DISTANCE := 168.0
const RINSE_DISTANCE := 64.0

var rinsing := false
var dragging := false
var spots: PackedVector2Array = []
var foam: PackedFloat32Array = []
var _snek := Snek.new()
var _surface := Node2D.new()
var _pose: PackedVector2Array = []
var _pointer := Vector2.ZERO
var _clock := 0.0
var _happy := 0.0
var _sound_wait := 0.0
var _progress := 0.0
var _dirty := false
var _spray: Array[Vector2] = []
var _spray_origin := Vector2.ZERO
var _spray_age := 1.0


func _ready() -> void:
	add_child(_snek)
	_surface.z_index = 3
	_surface.draw.connect(_draw_surface)
	add_child(_surface)


func setup(st: GameState, free: Rect2) -> void:
	_dirty = st.dirt > 0
	_snek.set_skin(st.skin)
	_snek.set_hat(st.hat)
	_snek.level = st.level
	_snek.radius = 42.0
	# Sample the curve by distance so the sponge reaches evenly spaced areas, even on bends.
	var curve := Curve2D.new()
	curve.add_point(Vector2(174, 192), Vector2.ZERO, Vector2(-42, 110))
	curve.add_point(Vector2(365, 322), Vector2(0, -96), Vector2(0, 111))
	curve.add_point(Vector2(166, 408), Vector2(92, -45), Vector2(-62, 37))
	curve.add_point(Vector2(264, 484), Vector2(-85, 12))
	for i in 28:
		_pose.append(curve.sample_baked(curve.get_baked_length() * i / 27.0))
	for i in PATCHES:
		spots.append(_pose[4 + i * 2])
	foam.resize(PATCHES)
	fit(free)
	_animate(0.0)


func fit(free: Rect2) -> void:
	release()
	var room := free.grow_individual(0, 0, 0, 60)
	# On wide screens the title and Done button sit to either side of the bath.
	if free.size.x > 800:
		room = Rect2(free.position.x, free.position.y - 64, free.size.x, free.size.y + 154)
	scale = Vector2.ONE * minf(minf(room.size.x / 510.0, room.size.y / 780.0), 1.35)
	position = room.get_center() - Vector2(250, 294) * scale
	queue_redraw()


func begin(at: Vector2) -> void:
	dragging = true
	_pointer = to_local(at)
	_surface.queue_redraw()


func release() -> void:
	dragging = false
	_surface.queue_redraw()


## Integrate distance only along the part of a stroke touching Snek. Resampling keeps
## a quick swipe from skipping over a patch on phones that deliver fewer move events.
func stroke(at: Vector2) -> void:
	if not dragging:
		return
	var to := to_local(at)
	var span := _pointer.distance_to(to)
	if span < 0.5:
		return
	var steps := ceili(span / 8.0)
	var motion := span / steps / (RINSE_DISTANCE if rinsing else LATHER_DISTANCE)
	var before := _progress
	for step in steps:
		var p := _pointer.lerp(to, (step + 0.5) / steps)
		for i in PATCHES:
			var contact := 1.0 - smoothstep(32.0, REACH, spots[i].distance_to(p))
			foam[i] = move_toward(foam[i], 0.0 if rinsing else 1.0, motion * contact)
	_pointer = to
	_progress = 0.0
	for amount in foam:
		_progress += (1.0 - amount if rinsing else amount) / PATCHES
	if _progress <= before:
		return
	_happy = 0.52
	if _sound_wait <= 0.0:
		Sfx.play("plop" if rinsing else "pop", 0.8 + _progress * 0.45)
		_sound_wait = 0.28
		Prefs.buzz(7)
		if not Prefs.calm:
			_spray_age = 0.0
			_spray_origin = to
			_spray.clear()
			for i in 6:
				_spray.append(Vector2(randf_range(-140, 140), randf_range(-215, -90)))
	# Let a nearly clean patch finish with its neighbours, avoiding a final pixel hunt.
	if _progress >= 0.95:
		if rinsing:
			release()
			rinsed.emit()
			return
		rinsing = true
		foam.fill(1.0)
		_progress = 0.0
		Sfx.play("blow")
	_surface.queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	_happy = maxf(0.0, _happy - delta)
	_sound_wait -= delta
	_spray_age += delta
	_animate(delta)
	_surface.queue_redraw()


func _animate(delta: float) -> void:
	var pose := _pose.duplicate()
	if not Prefs.calm:
		for i in pose.size():
			if dragging:
				var away := pose[i] - _pointer
				pose[i] += away.limit_length(6.0) * (1.0 - smoothstep(10.0, 75.0, away.length()))
			var wave := sin(_clock * 3.0 - i * 0.35)
			pose[i].x += wave * (2.5 + _happy * 7.0)
			pose[i].y += cos(_clock * 2.5 + i * 0.36) * 2.0
	_snek.close_up_pose(pose, _pointer if dragging else Vector2(330, 300), _happy > 0.0, delta)


func _draw() -> void:
	draw_texture_rect(TUB, Rect2(0, 0, 500, 608), false)
	draw_texture_rect(DUCK, Rect2(335, 98, 94, 94), false)


func _draw_surface() -> void:
	for i in PATCHES:
		var at := _snek.segments[4 + i * 2]
		var amount := foam[i]
		if not rinsing and amount < 1.0:
			var stain := Color("98633b") if _dirty else Color("f5fdff")
			stain.a = (0.7 if _dirty else 0.86) * (1.0 - amount)
			var offset := Vector2.from_angle(i * 2.3)
			_surface.draw_circle(at, 10 + i % 6, stain, true, -1, true)
			_surface.draw_circle(at + offset * 13, 7, stain, true, -1, true)
			_surface.draw_circle(at - offset * 18, 3, stain, true, -1, true)
		if amount > 0.0:
			for j in 6:
				var offset := Vector2.from_angle(i * 2.1 + j * 2.4) * sqrt(j) * 12.0
				var r := (22.0 - j * 2) * sqrt(amount)
				_surface.draw_circle(at + offset, r, Color("f4fdffed"), true, -1, true)
				if j % 2 == 0:
					_stamp(BUBBLE, at + offset, r * 1.9)
		elif rinsing:
			_stamp(SPARK, at, 26.0 + (0.0 if Prefs.calm else sin(_clock * 4 + i) * 6))
	if _spray_age < 0.48:
		for velocity in _spray:
			var gravity := 360.0 if rinsing else -65.0
			var drop := _spray_origin + velocity * _spray_age + Vector2.DOWN * gravity * _spray_age * _spray_age
			_stamp(SPARK if rinsing else BUBBLE, drop, 23.0 * (1.0 - _spray_age / 0.48))
	if dragging:
		if rinsing:
			_shower(_pointer)
		else:
			_stamp(SPONGE, _pointer - Vector2(0, 12), 103)
	else:
		_stamp(SHOWER if rinsing else SPONGE, Vector2(80, 494), 100)
	_draw_progress()


func _shower(at: Vector2) -> void:
	for i in 6:
		var x := (i - 2.5) * 11
		var origin := at + Vector2(x * 0.8, -62)
		var end := at + Vector2(x * 1.4, 12)
		_surface.draw_line(origin, end, Color("d0faffad"), 6, true)
		var t := 0.6 if Prefs.calm else fposmod(_clock * 3.8 + i * 0.39, 1.0)
		_surface.draw_circle(origin.lerp(end, t), 4, Color.WHITE, true, -1, true)
	_stamp(SHOWER, at + Vector2(20, -81), 118)


func _stamp(texture: Texture2D, at: Vector2, width: float) -> void:
	var size := texture.get_size() * (width / texture.get_width())
	_surface.draw_texture_rect(texture, Rect2(at - size * 0.5, size), false)


func _draw_progress() -> void:
	var label := "Rinse off the bubbles" if rinsing else "Rub Snek to make foam"
	_surface.draw_style_box(Look.box(Look.paper, 29), Rect2(8, -89, 484, 60))
	_surface.draw_string(Look.bold, Vector2(0, -47), label, HORIZONTAL_ALIGNMENT_CENTER, 500, 33, Look.ink)
	_surface.draw_style_box(Look.box(Look.paper, 22), Rect2(36, 624, 428, 50))
	for i in 2:
		var filled := clampf(float(int(rinsing) - i) + _progress, 0.0, 1.0)
		var rect := Rect2(48 + i * 206, 636, 198, 26)
		_surface.draw_style_box(Look.box(Look.inset, 13), rect)
		if filled > 0:
			rect.size.x *= filled
			_surface.draw_style_box(Look.box(Color("f4b550") if i == 0 else Color("56bbde"), 13), rect)
