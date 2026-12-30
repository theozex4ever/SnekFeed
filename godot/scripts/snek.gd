class_name Snek
extends Node2D
## Snek: movement, moods, and the (very important) cute rendering.
## Behaviour is ported from snekfeed/snek.py. The body is a MultiMesh of overlapping discs
## shaded as one continuous tube by shaders/snek_body.gdshader; SnekFace draws the head.

signal expressed(kind: String)

const MAX_DISCS := 1400
const OUTLINE := 2.4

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
var following := false
var bathing := false
var toy := Vector2.INF  ## something to chase and bump, like a bubble

var whim := ""  ## a brief detour followed by an expression
var _approaching := false
var _must_arrive := false
var _whim_time := 0.0
var _interest := Vector2.INF

var _trail: PackedVector2Array = []
var _state_t := 1.5
var _target := Vector2.ZERO
var _t := 0.0
var _wiggle := 0.0
var _happy := 0.0
var _booped := 0.0
var _sneeze := 0.0
var _love := 0.0  ## heart eyes
var _yawn := 0.0
var _blink := 2.0
var _tongue := 0.0
var _tongue_cd := 3.0
var _near_food := false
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
var _tail := Sprite2D.new()
var _tail_size := 2.1
var _pose := SnekFace.Pose.new()
var _material := ShaderMaterial.new()
var _buffer := PackedFloat32Array()
var _sampled := PackedVector2Array()
var _sample_radius := 0.0
var _points := PackedVector2Array()
var _angles := PackedFloat32Array()
var _widths := PackedFloat64Array()
var _offsets := PackedFloat64Array()
var _dists := PackedFloat32Array()
var _radii := PackedFloat32Array()
var _pixel_body := false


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
	add_child(_tail)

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
	add_child(_head)


func _ready() -> void:
	set_skin("mint")


## Fatness along the body, 0 at the head and 1 at the tail tip: a neck, a tummy, a point.
static func _taper(u: float) -> float:
	return (0.8 + 0.2 * smoothstep(0.0, 0.2, u)) * (1.0 - 0.72 * pow(u, 2.3))


func reset(at_level: int) -> void:
	end_whim()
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


## Keep Snek inside the garden. A new shape (rotation, window resize) stretches the pose to fit;
## a new size alone leaves Snek where they are.
func set_area(rect: Rect2, reshaped := true) -> void:
	var old := area
	area = rect
	if segments.is_empty() or old == rect:
		return
	if reshaped:
		end_whim()
	var move := func(p: Vector2) -> Vector2:
		return rect.position + (p - old.position) / old.size * rect.size if reshaped else p.clamp(rect.position, rect.end)
	for i in segments.size():
		segments[i] = move.call(segments[i])
	for i in _trail.size():
		_trail[i] = move.call(_trail[i])
	if reshaped and state == Mood.WANDER:
		state = Mood.IDLE


func set_skin(key: String) -> void:
	_skin = Data.find(Data.SKINS, key)
	for part: String in ["body", "belly", "mark", "rim", "pattern"]:
		_material.set_shader_parameter(part, _skin[part])
	_material.set_shader_parameter("mark2", _skin.get("mark2", _skin.mark))
	_material.set_shader_parameter("light", _skin.get("light", (_skin.body as Color).lerp(Color.WHITE, 0.5)))
	_material.set_shader_parameter("dark", _skin.get("dark", (_skin.body as Color).lerp(_skin.rim, 0.45)))
	_head.texture_filter = SnekFace.filter(_skin)
	_tail.visible = _skin.get("tail", false)
	if _tail.visible:
		_tail.texture = load("res://art/tails/%s.svg" % key)
		_tail.offset = Vector2(0.2, 0) * _tail.texture.get_width()  # the art joins at 30%
		_tail_size = _skin.get("tail_size", 2.1)


func set_hat(key: String) -> void:
	hat = key


## How strongly this skin shines after dark, 0 to 1.
func night_glow() -> float:
	return _skin.get("glow", 0.0)


## What drifts off this skin: "spark", "bubble" or nothing.
func trail() -> String:
	return _skin.get("trail", "")


func is_retro() -> bool:
	return SnekFace.is_pixel(_skin)


func head() -> Vector2:
	return segments[0]


func _gap() -> float:
	return radius * 0.62


## Babies are mostly head. The proportions even out by Lv 14, but never entirely.
func head_radius() -> float:
	return radius * (1.78 + 0.3 * clampf(1.0 - (level - 1) / 13.0, 0.0, 1.0))


func face() -> Vector2:
	return head() + _forward() * radius * 0.2


func _forward() -> Vector2:
	return segments[1].direction_to(segments[0]) if segments[1] != segments[0] else Vector2.RIGHT


## Where the head may go. Ears and hats need headroom.
func roam() -> Rect2:
	var side := radius * 1.7
	return area.grow_individual(-side, -radius * 2.6, -side, -radius * 1.7)


# --- interaction ---------------------------------------------------------------------


## `slack` widens the target for fingers.
func hit(p: Vector2, slack := 0.0) -> bool:
	if p.distance_to(face()) < head_radius() + slack:
		return true
	var r := radius * 1.25 + slack
	for i in range(0, segments.size(), 2):
		if p.distance_squared_to(segments[i]) < r * r:
			return true
	return false


## Is this the snoot?
func snoot_hit(p: Vector2, slack := 0.0) -> bool:
	return p.distance_to(face() + Vector2(0, head_radius() * 0.2)) < head_radius() * 0.42 + slack


func booped() -> void:
	_booped = 0.55
	_squash_v += 7.5
	if state == Mood.SLEEP:
		_go_idle(1.0)


func petted() -> void:
	end_whim()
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


func can_start_whim() -> bool:
	return state in [Mood.IDLE, Mood.WANDER] and not _sleepy and _sneeze <= 0 and _happy <= 0 and _love <= 0


func start_whim(kind: String, at := Vector2.INF, must_arrive := false) -> void:
	_go_idle(0.5)
	whim = kind
	_interest = at
	_approaching = true
	_whim_time = 4.0
	_must_arrive = must_arrive
	if must_arrive:
		_whim_time += head().distance_to(at) / 52.0


func end_whim() -> void:
	whim = ""
	_interest = Vector2.INF
	_approaching = false


func _act_whim(dt: float) -> void:
	_whim_time -= dt
	if _approaching and _interest.is_finite():
		if whim == "playful":
			_interest = segments[-1]
		elif whim == "curious" and curiosity.is_finite():
			_interest = curiosity
		elif whim == "cuddly" and area.has_point(pointer):
			_interest = pointer
		var bounds := roam()
		var goal := _interest.clamp(bounds.position, bounds.end)
		var gap := head().distance_to(goal)
		var nearby := whim in ["curious", "sleepyhead"] or (_must_arrive and whim != "splash")
		var stop := head_radius() * (1.45 if nearby else 0.55)
		if gap > stop and _whim_time <= 0 and _must_arrive:
			end_whim()
			return
		if gap > stop and _whim_time > 0:
			var speed := 135.0 if whim in ["playful", "mischievous"] else 82.0
			if Prefs.calm:
				speed = 62.0
			_slither(goal, dt, speed * clampf(gap / 70, 0.45, 1.0), 5.0)
			return
	if _approaching:
		_approaching = false
		_whim_time = 3.2 if whim in ["sleepyhead", "sunbeam"] else 1.7
		if not Prefs.calm:
			_squash_v += 4.0
		expressed.emit(whim)
	elif _whim_time <= 0.0:
		end_whim()
		_go_idle(0.6)


## `foods` maps snack ids to garden positions. Feeding owns claims and the meal clock.
func advance(dt: float, feeding: Feeding, foods: Dictionary, tummy_full: bool) -> void:
	_t += dt
	_happy = maxf(0.0, _happy - dt)
	_love = maxf(0.0, _love - dt)
	_booped = maxf(0.0, _booped - dt)
	_sneeze = maxf(0.0, _sneeze - dt)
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
	for p: Vector2 in [toy, _interest, curiosity, pointer]:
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
	if bathing:
		_go_idle(0.4)
		return
	if following and toy.is_finite():
		_go_idle(0.4)
		var approach := clampf(head().distance_to(toy) / 72.0, 0.36, 1.0)
		_slither(toy, dt, 160.0 * approach, 6.0 / approach)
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
	if toy.is_finite() and state in [Mood.IDLE, Mood.WANDER, Mood.SLEEP]:
		_go_idle(0.4)
		_slither(toy, dt, 120.0, 4.0)
		return
	_near_food = state == Mood.SEEK and foods.has(_food) and head().distance_to(foods[_food]) < 130.0
	if whim != "" and state == Mood.IDLE:
		_act_whim(dt)
		return
	match state:
		Mood.SEEK:
			if not feeding.snacks.has(_food) or not foods.has(_food):
				_go_idle(0.5)
			else:
				var to: Vector2 = foods[_food]
				var dist := head().distance_to(to)
				if dist < head_radius() + 8.0:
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
	var inner := roam()
	var p := inner.get_center()
	for _i in 8:
		p = inner.position + Vector2(randf(), randf()) * inner.size
		if p.distance_to(head()) > 120.0:
			break
	return p


func _slither(target: Vector2, dt: float, speed: float, turn: float) -> void:
	heading += clampf(angle_difference(heading, head().angle_to_point(target)), -turn * dt, turn * dt)
	_wiggle += dt * speed / (radius * 0.95)  # long, lazy curves however big Snek gets
	var step := Vector2.from_angle(heading + sin(_wiggle) * 0.6) * speed * dt
	var inner := roam()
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
		_tongue = 0.9
		_tongue_cd = randf_range(2.5, 6.0)


## A tiny sneeze, when there is nothing better to do. Returns whether Snek could.
func sneeze() -> bool:
	if whim != "" or state not in [Mood.IDLE, Mood.WANDER] or _yawn > 0.0:
		return false
	_sneeze = 0.75
	return true


func wants_zzz() -> bool:
	if state == Mood.SLEEP and _zzz_cd <= 0.0:
		_zzz_cd = 0.9
		return true
	return false


# --- drawing ----------------------------------------------------------------------------


## Resting, blinking and chewing change the surface but not the spine.
## Keep the unsnapped samples so switching skins never rounds the original path.
func _sample_spine() -> void:
	_sampled = segments.duplicate()
	_sample_radius = radius
	_points.clear()
	_angles.clear()
	_widths.clear()
	_offsets.clear()
	_dists.clear()
	var n := segments.size()
	var gap := _gap()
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
			_points.append(a.cubic_interpolate(b, before, after, k))
			_widths.append(radius * _taper(at / maxf(1.0, n - 1.0)))
			_offsets.append(at)
			_dists.append(at * gap)
	var count := _points.size()
	for i in count:
		_angles.append(_points[mini(i + 1, count - 1)].angle_to_point(_points[maxi(i - 1, 0)]))
	_radii.resize(count)


func _render() -> void:
	var n := segments.size()
	if _sample_radius != radius or _sampled != segments:
		_sample_spine()
		_shadow.points = segments
	var pts := _points
	var count := pts.size()
	var breath := 1.0 + 0.025 * sin(_t * 2.0)
	for i in count:
		var r := _widths[i] * breath
		for bulge in _bulges:
			var delta := _offsets[i] - bulge
			r *= 1.0 + 0.38 * exp(-delta * delta / 3.0)
		_radii[i] = r
	_pixel_body = is_retro()
	var cell := 0.0
	var line := OUTLINE
	if _pixel_body:
		pts = _points.duplicate()
		cell = SnekFace.pixel_size(head_radius())
		line = cell
		for i in count:
			var girth := maxf(2.0, roundf(_radii[i] / cell))
			_radii[i] = girth * cell
			pts[i] = (pts[i] / cell).round() * cell
	_material.set_shader_parameter("cell", cell)
	# Offset outlines so the rim survives where the body crosses itself.
	var lag := radius * breath + line
	var slot := 0
	var fill := 0
	for s in count:
		slot = _disc(slot, pts[s], _angles[s], _radii[s] + line, _dists[s], 1.0)
		while fill < s and _dists[fill] - _dists[s] >= lag:
			slot = _disc(slot, pts[fill], _angles[fill], _radii[fill], _dists[fill], 0.0)
			fill += 1
	while fill < count:
		slot = _disc(slot, pts[fill], _angles[fill], _radii[fill], _dists[fill], 0.0)
		fill += 1
	_body.multimesh.buffer = _buffer
	_body.multimesh.visible_instance_count = slot
	_material.set_shader_parameter("clock", 0.0 if Prefs.calm else _t)
	_material.set_shader_parameter("shine", blessed)

	if _tail.visible:
		_tail.position = segments[-1]
		_tail.rotation = segments[mini(2, n - 1) * -1].angle_to_point(segments[-1]) + (0.0 if Prefs.calm else sin(_t * 3.0) * 0.16)
		_tail.scale = Vector2.ONE * radius * _tail_size / _tail.texture.get_width()
	# A close-up magnifies the body, but a scaled-up shadow would lift the tail off the lawn.
	_shadow.position = Vector2(4, minf(radius * 0.62, 17.0))
	_shadow.width = radius * 2.0
	_head.queue_redraw()


func _disc(slot: int, p: Vector2, angle: float, r: float, dist: float, outline: float) -> int:
	if slot >= MAX_DISCS:
		return slot
	var o := slot * 12
	var turn := 0.0 if _pixel_body else angle  # pixels never rotate
	var c := cos(turn) * r
	var s := sin(turn) * r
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


func _draw_head() -> void:
	var fwd := _forward()
	_pose.lean = _pose.lean.lerp(fwd, 0.2)
	_pose.look = _look
	_pose.squash = clampf(_squash, -0.2, 0.2)
	_pose.clock = 0.0 if Prefs.calm else _t
	_pose.glow = blessed
	_pose.lid = clampf(1.0 - absf(_blink + 0.06) / 0.07, 0.0, 1.0) if _blink < 0.02 else 0.0
	_pose.mouth_open = 1.0
	_pose.eyes = "open"
	_pose.mouth = "blep" if _tongue > 0.0 else "cat"
	if _sneeze > 0.0:
		var ah := _sneeze > 0.3  # a - a - a ... tchi!
		_pose.eyes = "squint"
		_pose.mouth = "open" if ah else "chew"
		_pose.mouth_open = 0.5 + (0.75 - _sneeze)
	elif _booped > 0.0:
		_pose.eyes = "squint"
		_pose.mouth = "blep"
	elif state == Mood.EAT:
		_pose.eyes = "happy"
		_pose.mouth = "open" if sin(_chew * 18.0) > 0.2 else "chew"
		_pose.mouth_open = 0.6
	elif _love > 0.0:
		_pose.eyes = "love"
		_pose.mouth = "smile"
	elif _yawn > 0.0:
		_pose.eyes = "squint"
		_pose.mouth = "open"
		_pose.mouth_open = maxf(0.25, sin(minf(1.0, _yawn / 1.3) * PI) * 1.25)
	elif _happy > 0.0:
		_pose.eyes = "happy"
		_pose.mouth = "smile"
	elif state == Mood.SLEEP:
		_pose.eyes = "sleep"
		_pose.mouth = "tiny"
	elif _near_food:
		_pose.eyes = "star"
		_pose.mouth = "open"
		_pose.mouth_open = 0.85
	elif toy.is_finite():
		_pose.mouth = "smile"
	elif whim != "":
		_pose.mouth = "smile"
		if not _approaching:
			match whim:
				"cuddly", "welcome": _pose.eyes = "love"
				"raindrops", "tickle":
					_pose.eyes = "squint"
					_pose.mouth = "blep"
				"splash", "duet":
					_pose.eyes = "happy"
					_pose.mouth = "open"
					_pose.mouth_open = 0.55 + 0.3 * sin(_whim_time * 10.0)
				"foodie":
					_pose.eyes = "star"
					_pose.mouth = "blep" if _whim_time < 0.65 else "smile"
				"curious", "firelight", "petals": _pose.eyes = "star"
				"sleepyhead", "sunbeam":
					_pose.eyes = "sleep"
					_pose.mouth = "tiny"
				"mischievous":
					_pose.eyes = "squint"
					_pose.mouth = "blep"
				_: _pose.eyes = "happy"
			if not Prefs.calm and whim not in ["sleepyhead", "sunbeam"]:
				_pose.lean.x = sin(_whim_time * 5.0) * 0.85
	SnekFace.draw(_head, _skin, hat, face(), head_radius(), _pose)


## The title and bath close-ups use the same body, skin, expressions and hat as the roaming Snek.
func close_up_pose(points: PackedVector2Array, hand: Vector2, happy: bool, delta: float) -> void:
	_shadow.antialiased = true
	segments = points
	_t += delta
	_happy = 1.0 if happy else 0.0
	_look = _look.lerp(face().direction_to(hand), 1.0 - exp(-12.0 * delta))
	_blink_and_tongue(delta)
	_render()
