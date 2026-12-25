class_name Snek
extends Node2D
## Snek: movement, moods, and the (very important) cute rendering.
## Behaviour is ported from snekfeed/snek.py. The body is a MultiMesh of overlapping discs
## shaded as one continuous tube by shaders/snek_body.gdshader; the head is drawn here.

const MAX_DISCS := 1400
const OUTLINE := 2.4
const GLOW := preload("res://art/fx/glow.svg")
const HEART := preload("res://art/icons/heart.svg")
const EYE := Color8(62, 48, 68)
const MOUTH := Color8(92, 66, 84)

enum Mood { IDLE, WANDER, SEEK, EAT, SLEEP }

var area := Rect2(0, 0, 700, 600)
var level := 1
var radius := 18.0
var heading := -0.3
var segments: PackedVector2Array = []
var state := Mood.IDLE
var hat := ""
var night := false  ## Snek dozes off more easily after dark
var blessed := 0.0  ## golden shimmer while a butterfly blessing lasts
var pointer := Vector2.INF  ## where the player's cursor is, in garden space
var curiosity := Vector2.INF  ## a butterfly or critter worth watching

var _trail: PackedVector2Array = []
var _state_t := 1.5
var _target := Vector2.ZERO
var _t := 0.0
var _wiggle := 0.0
var _happy := 0.0
var _love := 0.0  ## heart eyes
var _yawn := 0.0
var _blink := 2.0
var _tongue := 0.0
var _tongue_cd := 3.0
var _chew := 0.0
var _food := -1
var _bulges: Array[float] = []
var _grow_cd := 0.0
var _look := Vector2.RIGHT
var _zzz_cd := 0.0
var _sleepy := false
var _squash := 0.0
var _squash_v := 0.0
var _skin: Dictionary = Data.SKINS[0]

var _shadow := Line2D.new()
var _body := MultiMeshInstance2D.new()
var _head := Node2D.new()
var _hat_sprite := Sprite2D.new()
var _material := ShaderMaterial.new()
var _buffer := PackedFloat32Array()


static func target_length(at_level: int) -> int:
	return mini(64, 10 + 2 * (at_level - 1))


static func body_radius(at_level: int) -> float:
	return 18.0 + minf(at_level, 30) * 0.3


func _init() -> void:
	_shadow.default_color = Color(0.2, 0.32, 0.3, 0.16)
	_shadow.joint_mode = Line2D.LINE_JOINT_ROUND
	_shadow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_shadow.end_cap_mode = Line2D.LINE_CAP_ROUND
	var curve := Curve.new()
	for i in 9:
		curve.add_point(Vector2(i / 8.0, _taper(i / 8.0)))
	_shadow.width_curve = curve
	add_child(_shadow)

	var quad := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_DISCS
	mm.visible_instance_count = 0
	_buffer.resize(MAX_DISCS * 12)
	_body.multimesh = mm
	_material.shader = preload("res://shaders/snek_body.gdshader")
	_body.material = _material
	add_child(_body)

	_head.draw.connect(_draw_head)
	_head.z_index = 2  # nothing in the garden ever covers the face
	_hat_sprite.z_index = 2
	add_child(_head)
	add_child(_hat_sprite)


func _ready() -> void:
	set_skin("mint")


## Fatness along the body, 0 at the head and 1 at the tail tip.
static func _taper(u: float) -> float:
	return 1.0 - 0.74 * pow(u, 2.3)


func reset(at_level: int) -> void:
	level = at_level
	radius = body_radius(level)
	heading = -0.3
	_trail = _coil(target_length(level) * _gap() + 20.0)
	segments.clear()
	for i in target_length(level):
		segments.append(_trail[0])
	_follow()
	state = Mood.IDLE
	_state_t = 1.5
	_food = -1
	_bulges.clear()
	_happy = 0.0


## A resting spiral, so even a very long Snek starts fully inside the garden.
func _coil(length: float) -> PackedVector2Array:
	var path: PackedVector2Array = []
	var center := area.get_center() + Vector2(0, 20)
	var angle := 0.0
	var walked := 0.0
	while walked < length:
		var r := 34.0 + angle * (radius * 2.0 + 10.0) / TAU
		path.append(center + Vector2.from_angle(angle) * r * Vector2(1.15, 0.9))
		angle += 5.0 / r
		walked += 5.0
	heading = path[1].angle_to_point(path[0])
	return path


func set_level(at_level: int) -> void:
	level = at_level


## Keep Snek inside after the garden changes shape (rotation, window resize).
func set_area(rect: Rect2) -> void:
	var old := area
	area = rect
	if segments.is_empty() or old == rect:
		return
	var move := func(p: Vector2) -> Vector2: return rect.position + (p - old.position) / old.size * rect.size
	for i in segments.size():
		segments[i] = move.call(segments[i])
	for i in _trail.size():
		_trail[i] = move.call(_trail[i])
	if state == Mood.WANDER:
		state = Mood.IDLE


func set_skin(key: String) -> void:
	_skin = Data.find(Data.SKINS, key)
	_material.set_shader_parameter("body", _skin.body)
	_material.set_shader_parameter("belly", _skin.belly)
	_material.set_shader_parameter("mark", _skin.mark)
	_material.set_shader_parameter("pattern", _skin.pattern)


func set_hat(key: String) -> void:
	hat = key
	_hat_sprite.visible = key != ""
	if key != "":
		_hat_sprite.texture = load("res://art/hats/%s.svg" % key)


func head() -> Vector2:
	return segments[0]


func _gap() -> float:
	return radius * 0.62


# --- interaction ---------------------------------------------------------------------


## `slack` widens the target for fingers.
func hit(p: Vector2, slack := 0.0) -> bool:
	var r := radius * 1.25 + slack
	for i in range(0, segments.size(), 2):
		if p.distance_squared_to(segments[i]) < r * r:
			return true
	return false


func petted() -> void:
	_happy = 0.9
	_squash_v += 3.4
	if state == Mood.SLEEP:
		state = Mood.IDLE
		_state_t = 1.0


func celebrate() -> void:
	_happy = 1.6
	_squash_v += 6.0


func adore() -> void:
	_love = 2.2
	_squash_v += 5.0


func swallow() -> void:
	_bulges.append(0.0)
	_squash_v += 2.0


# --- behaviour --------------------------------------------------------------------------


## `foods` maps snack ids to garden positions. Feeding owns claims and the meal clock.
func advance(dt: float, feeding: Feeding, foods: Dictionary, tummy_full: bool) -> void:
	_t += dt
	_happy = maxf(0.0, _happy - dt)
	_love = maxf(0.0, _love - dt)
	_yawn = maxf(0.0, _yawn - dt)
	_state_t -= dt
	radius = lerpf(radius, body_radius(level), 1.0 - exp(-3.0 * dt))
	_squash_v += (-190.0 * _squash - 11.0 * _squash_v) * dt
	_squash += _squash_v * dt
	_blink_and_tongue(dt)
	_grow(dt)
	for i in _bulges.size():
		_bulges[i] += dt * 11.0
	_bulges = _bulges.filter(func(b: float) -> bool: return b < segments.size() + 4)
	_watch(dt)
	_act(dt, feeding, foods, tummy_full)
	_follow()
	_render()


func _watch(dt: float) -> void:
	var want := Vector2.from_angle(heading)
	for p: Vector2 in [curiosity, pointer]:
		if p.is_finite() and head().distance_to(p) < 280.0 and head().distance_to(p) > 1.0:
			want = head().direction_to(p)
			break
	_look = _look.lerp(want, 1.0 - exp(-12.0 * dt))


func _act(dt: float, feeding: Feeding, foods: Dictionary, tummy_full: bool) -> void:
	if state == Mood.EAT:
		if feeding.snacks.has(_food):
			_chew = feeding.snacks[_food].chewed
		else:
			_food = -1
			_go_idle(randf_range(0.6, 1.4))
		return
	if not (state == Mood.SLEEP and tummy_full):  # in a food coma, snacks wait
		var best := INF
		for id: int in feeding.snacks:
			if feeding.snacks[id].phase == Feeding.Phase.WAITING and foods.has(id):
				var d := head().distance_squared_to(foods[id])
				if d < best:
					best = d
					_food = id
					state = Mood.SEEK
	match state:
		Mood.SEEK:
			if not feeding.snacks.has(_food) or not foods.has(_food):
				_go_idle(0.5)
			else:
				var to: Vector2 = foods[_food]
				var dist := head().distance_to(to)
				if dist < radius * 1.4 + 6.0:
					if feeding.claim(_food):
						state = Mood.EAT
						_chew = 0.0
				else:
					# Slow down and turn tighter near the snack, so Snek never orbits it.
					var k := clampf(dist / 90.0, 0.4, 1.0)
					_slither(to, dt, 135.0 * k, 5.0 / k)
		Mood.WANDER:
			_slither(_target, dt, 62.0, 2.6)
			if head().distance_to(_target) < 18.0 or _state_t <= 0.0:
				_go_idle(randf_range(1.2, 3.5))
		Mood.IDLE:
			if _state_t <= 0.0:
				if _sleepy:
					_sleepy = false
					state = Mood.SLEEP
					_state_t = randf_range(8, 14)
				elif randf() < (0.55 if tummy_full else 0.3 if night else 0.0):
					_sleepy = true  # one big yawn first
					_yawn = 1.3
					_state_t = 1.5
				else:
					state = Mood.WANDER
					_state_t = 9.0
					_target = _random_point()
		Mood.SLEEP:
			_zzz_cd -= dt
			if _state_t <= 0.0:
				_go_idle(1.0)


func _go_idle(seconds: float) -> void:
	_sleepy = false
	state = Mood.IDLE
	_state_t = seconds


func _random_point() -> Vector2:
	var inner := area.grow(-radius * 2.5)
	var p := inner.get_center()
	for _i in 8:
		p = inner.position + Vector2(randf(), randf()) * inner.size
		if p.distance_to(head()) > 120.0:
			break
	return p


func _slither(target: Vector2, dt: float, speed: float, turn: float) -> void:
	heading += clampf(angle_difference(heading, head().angle_to_point(target)), -turn * dt, turn * dt)
	_wiggle += dt * speed / 11.0
	var step := Vector2.from_angle(heading + sin(_wiggle) * 0.55) * speed * dt
	var inner := area.grow(-radius * 1.3)
	segments[0] = (head() + step).clamp(inner.position, inner.end)


## Lay the body along the path the head actually travelled. Following the trail rather
## than chaining segments preserves the S-curves instead of pulling the body taut.
func _follow() -> void:
	if _trail.is_empty() or _trail[0].distance_to(head()) >= 1.5:
		_trail.insert(0, head())
	var gap := _gap()
	var want := gap
	var walked := 0.0
	var prev := head()
	var i := 1
	var used := 0
	for p in _trail:
		used += 1
		var d := prev.distance_to(p)
		while i < segments.size() and d > 0.0 and walked + d >= want:
			segments[i] = prev.lerp(p, minf(1.0, (want - walked) / d))
			i += 1
			want += gap
		walked += d
		prev = p
		if i >= segments.size():
			break
	for j in range(i, segments.size()):  # trail too short (fresh growth): chain behind
		var delta := segments[j] - segments[j - 1]
		if delta.length() > gap:
			segments[j] = segments[j - 1] + delta.limit_length(gap)
	if _trail.size() > used + 40:
		_trail.resize(used + 40)


func _grow(dt: float) -> void:
	_grow_cd -= dt
	if _grow_cd > 0.0:
		return
	var want := target_length(level)
	if segments.size() < want:
		segments.append(segments[-1])
		_grow_cd = 0.07
	elif segments.size() > want:
		segments.resize(segments.size() - 1)
		_grow_cd = 0.02


func _blink_and_tongue(dt: float) -> void:
	_blink -= dt
	if _blink < -0.12:
		_blink = randf_range(2.0, 5.0)
	_tongue_cd -= dt
	_tongue = maxf(0.0, _tongue - dt)
	if _tongue_cd <= 0.0 and state in [Mood.IDLE, Mood.WANDER, Mood.SEEK]:
		_tongue = 0.35
		_tongue_cd = randf_range(2.5, 6.0)


func wants_zzz() -> bool:
	if state == Mood.SLEEP and _zzz_cd <= 0.0:
		_zzz_cd = 0.9
		return true
	return false


# --- drawing ----------------------------------------------------------------------------


func _render() -> void:
	var n := segments.size()
	# Smooth samples from tail to head: position, tailward angle, radius, distance from head.
	var pts: PackedVector2Array = []
	var angles: PackedFloat32Array = []
	var radii: PackedFloat32Array = []
	var dists: PackedFloat32Array = []
	var gap := _gap()
	var breath := 1.0 + 0.025 * sin(_t * 2.0)
	for i in range(n - 2, -1, -1):
		var a := segments[i + 1]
		var b := segments[i]
		var before := segments[mini(i + 2, n - 1)]
		var after := segments[maxi(i - 1, 0)]
		var r_mid := radius * _taper((i + 0.5) / maxf(1.0, n - 1.0))
		var steps := clampi(ceili(gap / (r_mid * 0.25)), 2, 12)
		for s in steps:
			var k := float(s) / steps
			var at := i + 1.0 - k
			var r := radius * _taper(at / maxf(1.0, n - 1.0)) * breath
			for bulge in _bulges:
				r *= 1.0 + 0.38 * exp(-(at - bulge) * (at - bulge) / 3.0)
			var p := a.cubic_interpolate(b, before, after, k)
			pts.append(p)
			radii.append(r)
			dists.append(at * gap)
	# Paint each outline disc a body-width ahead of the fills. Fills then cover the outline
	# inside the body, but the rim survives where Snek crosses over itself.
	var count := pts.size()
	for i in count:  # from the neighbours on both sides, so the shine bends smoothly
		angles.append(pts[mini(i + 1, count - 1)].angle_to_point(pts[maxi(i - 1, 0)]))
	var lag := radius * breath + OUTLINE
	var slot := 0
	var fill := 0
	for s in count:
		slot = _disc(slot, pts[s], angles[s], radii[s] + OUTLINE, dists[s], 1.0)
		while fill < s and dists[fill] - dists[s] >= lag:
			slot = _disc(slot, pts[fill], angles[fill], radii[fill], dists[fill], 0.0)
			fill += 1
	while fill < count:
		slot = _disc(slot, pts[fill], angles[fill], radii[fill], dists[fill], 0.0)
		fill += 1
	_body.multimesh.buffer = _buffer
	_body.multimesh.visible_instance_count = slot
	_material.set_shader_parameter("clock", 0.0 if Prefs.calm else _t)
	_material.set_shader_parameter("shine", blessed)

	_shadow.position = Vector2(4, radius * 0.62)
	_shadow.width = radius * 2.0
	_shadow.points = segments
	_head.queue_redraw()


func _disc(slot: int, p: Vector2, angle: float, r: float, dist: float, outline: float) -> int:
	if slot >= MAX_DISCS:
		return slot
	var o := slot * 12
	var c := cos(angle) * r
	var s := sin(angle) * r
	_buffer[o] = c
	_buffer[o + 1] = -s
	_buffer[o + 3] = p.x
	_buffer[o + 4] = s
	_buffer[o + 5] = c
	_buffer[o + 7] = p.y
	_buffer[o + 8] = dist / radius
	_buffer[o + 9] = outline
	_buffer[o + 10] = fposmod(angle / TAU, 1.0)
	_buffer[o + 11] = r
	return slot + 1


func _head_color() -> Color:
	var c: Color = _skin.body
	if _skin.pattern == 4:
		c = Color.WHITE.lerp(Color.from_hsv(fposmod(-(0.0 if Prefs.calm else _t) * 0.05, 1.0), 1.0, 1.0), 0.42)
	return c.lerp(Color(1.0, 0.88, 0.5), blessed * 0.35)


func _draw_head() -> void:
	var body := _head_color()
	var rim := body.darkened(0.36)
	rim.s = minf(1.0, rim.s * 1.25)
	var belly: Color = _skin.belly
	var fwd := segments[1].direction_to(segments[0]) if segments[1] != segments[0] else Vector2.RIGHT
	var side := fwd.orthogonal()
	# Babies are mostly head. The proportions even out by Lv 14.
	var hr := radius * (1.3 + 0.32 * clampf(1.0 - (level - 1) / 13.0, 0.0, 1.0))
	var sq := clampf(_squash, -0.22, 0.22)
	var c := head() + fwd * radius * 0.15
	var dir := fwd.x

	# Tongue flicks out from under the chin.
	if _tongue > 0.0 and state != Mood.SLEEP:
		var k := sin(_tongue / 0.35 * PI)
		var base := c + fwd * hr * 0.8
		var tip := base + fwd * radius * 0.95 * k
		_head.draw_line(base, tip, Data.PINK_DEEP, 3.4, true)
		for s: float in [-1.0, 1.0]:
			_head.draw_line(tip, tip + (fwd * 0.6 + side * 0.55 * s) * radius * 0.36 * k, Data.PINK_DEEP, 2.6, true)

	# Everything after this squashes and stretches with the spring.
	_head.draw_set_transform(c, clampf(fwd.y, -1, 1) * 0.12 * signf(dir + 0.001), Vector2(1.0 + sq, 1.0 - sq))
	_disc_aa(Vector2.ZERO, hr + OUTLINE, rim)
	_disc_aa(Vector2.ZERO, hr, body)
	var soft := belly
	soft.a = 0.8
	_soft(Vector2(-hr * 0.22, -hr * 0.42), hr * 0.8, soft)
	_soft(Vector2(0, hr * 0.62), hr * 0.62, Color(belly, 0.55))
	_soft(Vector2(-hr * 0.42, -hr * 0.58), hr * 0.26, Color(1, 1, 1, 0.9))

	# Upright chibi face: always looks at you, leaning toward where Snek is going.
	var f := fwd * hr * 0.2
	for s: float in [-1.0, 1.0]:
		_soft(f + Vector2(s * hr * 0.62, hr * 0.26), hr * 0.3, Color(1.0, 0.45, 0.58, 0.75))
	var eye_r := hr * 0.34
	for s: float in [-1.0, 1.0]:
		var e := f + Vector2(s * hr * 0.42, -hr * 0.08)
		if _love > 0.0 and state != Mood.EAT:
			var beat := eye_r * (2.1 + 0.25 * sin(_t * 12.0))
			_head.draw_texture_rect(HEART, Rect2(e - Vector2(beat, beat) * 0.5, Vector2(beat, beat)), false)
		elif _yawn > 0.0:
			_head.draw_line(e - Vector2(eye_r * 0.7, 0), e + Vector2(eye_r * 0.7, 0), EYE, hr * 0.11, true)
		elif _happy > 0.0:
			_head.draw_arc(e + Vector2(0, eye_r * 0.35), eye_r * 0.72, PI * 1.08, PI * 1.92, 14, EYE, hr * 0.12, true)
		elif state == Mood.SLEEP:
			_head.draw_arc(e - Vector2(0, eye_r * 0.2), eye_r * 0.66, PI * 0.12, PI * 0.88, 14, EYE, hr * 0.11, true)
		elif _blink < 0.0:
			_head.draw_line(e - Vector2(eye_r * 0.7, 0), e + Vector2(eye_r * 0.7, 0), EYE, hr * 0.11, true)
		else:
			_disc_aa(e, eye_r + 1.2, rim)
			_disc_aa(e, eye_r, Color.WHITE)
			var pupil := e + _look * eye_r * 0.24
			_disc_aa(pupil, eye_r * 0.76, EYE)
			_soft(pupil + Vector2(0, eye_r * 0.36), eye_r * 0.44, Color(0.62, 0.5, 0.8, 0.85))
			_disc_aa(pupil + Vector2(-eye_r * 0.26, -eye_r * 0.3), eye_r * 0.27, Color.WHITE)
			_disc_aa(pupil + Vector2(eye_r * 0.26, eye_r * 0.22), eye_r * 0.12, Color.WHITE)

	var mouth := f + Vector2(0, hr * 0.4)
	if state == Mood.EAT:
		_disc_aa(mouth, hr * (0.12 + 0.12 * absf(sin(_chew * 18.0))), Color8(150, 72, 100))
	elif _yawn > 0.0:
		_disc_aa(mouth, hr * 0.27 * sin(minf(1.0, _yawn / 1.3) * PI), Color8(150, 72, 100))
	elif state == Mood.SLEEP:
		_disc_aa(mouth, hr * 0.07, MOUTH)
	elif _happy > 0.0:
		_head.draw_arc(mouth - Vector2(0, hr * 0.06), hr * 0.16, 0.0, PI, 14, MOUTH, hr * 0.08, true)
	else:
		for s: float in [-1.0, 1.0]:
			_head.draw_arc(mouth + Vector2(s * hr * 0.1, -hr * 0.05), hr * 0.1, 0.1, PI - 0.1, 10, MOUTH, hr * 0.075, true)
	_head.draw_set_transform(Vector2.ZERO)
	if hat != "":
		_place_hat(c, hr, sq, fwd)


func _place_hat(c: Vector2, hr: float, sq: float, fwd: Vector2) -> void:
	var tex := _hat_sprite.texture.get_width()
	var tilt := clampf(fwd.x, -1, 1) * 0.12
	var at := Vector2(0, -hr * 0.62)
	var width := 1.75
	match hat:
		"bow":
			at = Vector2(hr * 0.5, -hr * 0.66)
			tilt += 0.35
			width = 1.25
		"halo":
			at = Vector2(0, -hr * (1.05 + (0.0 if Prefs.calm else 0.06 * sin(_t * 2.6))))
			width = 1.5
		"flower":
			at.y = -hr * 0.5
			width = 2.0
		"frog", "beanie":
			at.y = -hr * 0.4
			width = 2.12
		"party", "crown":
			width = 1.3
			at.y = -hr * 0.74
	_hat_sprite.offset = Vector2(0, -0.34 * tex)  # art puts the brim at 84% of its height
	_hat_sprite.scale = Vector2.ONE * (hr * width / tex) * Vector2(1.0 + sq, 1.0 - sq)
	_hat_sprite.rotation = tilt
	_hat_sprite.position = c + at * Vector2(1.0 + sq, 1.0 - sq)


func _disc_aa(at: Vector2, r: float, color: Color) -> void:
	_head.draw_circle(at, r, color, true, -1.0, true)


func _soft(at: Vector2, r: float, color: Color) -> void:
	_head.draw_texture_rect(GLOW, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, color)
