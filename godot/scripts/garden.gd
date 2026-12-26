class_name Garden
extends Node2D
## The terrarium: ground, decor, time of day, dropped snacks and visitors.
##
## The garden keeps a constant area in its own units and scales to fit the free part of
## the screen, so a phone in portrait and a wide monitor hold the same amount of home.

const WORLD_AREA := 428000.0
const DAY_SECONDS := 480.0
const FLAT := ["pond"]
const LOW := ["pebble", "rock"]  # Snek always slides over these
const FIXED := {
	"house": [Vector2(0.13, 0.30)],
	"dome": [Vector2(0.64, 0.25)],
	"tree": [Vector2(0.38, 0.31), Vector2(0.92, 0.72)],
	"pond": [Vector2(0.86, 0.36), Vector2(0.20, 0.86)],
}
## Tint through one day: [time, color]. The tint skips the interface and every glow.
const SKY := [
	[0.0, Color(1.0, 0.95, 0.90)], [0.10, Color.WHITE], [0.48, Color.WHITE], [0.56, Color(1.16, 0.94, 0.92)],
	[0.62, Color(1.02, 0.78, 0.94)], [0.69, Color(0.64, 0.62, 0.92)], [0.90, Color(0.60, 0.61, 0.92)], [0.95, Color(0.90, 0.78, 0.92)], [1.0, Color(1.0, 0.95, 0.90)],
]

static var _add_material: CanvasItemMaterial

var area := Rect2(0, 0, 700, 600)
var time := 0.0  ## 0..1 through the day
var snek := Snek.new()
var fx := FX.new()
var foods := {}  ## snack id -> Food
var butterfly: Butterfly
var critter: Critter
var gift: Node2D
var bubbles := Bubbles.new()

var _ground := ColorRect.new()
var _scatter := Node2D.new()
var _flat := Node2D.new()
var _items := Node2D.new()
var _food_layer := Node2D.new()
var _air := Node2D.new()
var _tint := CanvasModulate.new()
var _fireflies := CPUParticles2D.new()
var _petals := CPUParticles2D.new()
var _sway := ShaderMaterial.new()
var _slots := {}
var _shown := {}  ## decor key -> Array of nodes
var _bowl: Node2D
var _glows: Array[Dictionary] = []
var _ponds: Array[ShaderMaterial] = []
var _noise := NoiseTexture2D.new()
var _sort_step := 0


static func additive() -> CanvasItemMaterial:
	if _add_material == null:
		_add_material = CanvasItemMaterial.new()
		_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _add_material


func _init() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.01
	noise.fractal_octaves = 2
	_noise.width = 256
	_noise.height = 256
	_noise.seamless = true
	_noise.noise = noise
	var lawn := ShaderMaterial.new()
	lawn.shader = preload("res://shaders/ground.gdshader")
	lawn.set_shader_parameter("noise", _noise)
	_ground.material = lawn
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sway.shader = preload("res://shaders/sway.gdshader")
	_items.y_sort_enabled = true
	for node: Node in [_tint, _ground, _scatter, _flat, _items, _food_layer, snek, _air, bubbles, fx]:
		add_child(node)
	_air.z_index = 2
	bubbles.z_index = 3
	fx.z_index = 3
	var bright := CanvasItemMaterial.new()  # numbers and hearts stay readable at night
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	fx.material = bright
	_food_layer.y_sort_enabled = true
	_setup_ambient()
	for d in Data.DECOR:
		_shown[d.key] = []


func _setup_ambient() -> void:
	_fireflies.texture = preload("res://art/fx/glow.svg")
	_fireflies.material = additive()
	_fireflies.amount = 26
	_fireflies.lifetime = 7.0
	_fireflies.preprocess = 7.0
	_fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_fireflies.gravity = Vector2.ZERO
	_fireflies.direction = Vector2.UP
	_fireflies.spread = 180.0
	_fireflies.initial_velocity_min = 6.0
	_fireflies.initial_velocity_max = 20.0
	_fireflies.angular_velocity_max = 40.0
	_fireflies.scale_amount_min = 0.05
	_fireflies.scale_amount_max = 0.12
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.45, 0.6, 0.8, 1.0])
	fade.colors = PackedColorArray([
		Color(1, 0.8, 0.3, 0), Color(1, 0.8, 0.3, 1), Color(1, 0.8, 0.3, 0.25),
		Color(1, 0.8, 0.3, 1), Color(1, 0.8, 0.3, 0.5), Color(1, 0.8, 0.3, 0),
	])
	_fireflies.color_ramp = fade
	_air.add_child(_fireflies)

	_petals.texture = preload("res://art/fx/petal.svg")
	_petals.amount = 14
	_petals.lifetime = 9.0
	_petals.preprocess = 9.0
	_petals.emitting = false
	_petals.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_petals.gravity = Vector2(3, 5)
	_petals.direction = Vector2(1, 0.5)
	_petals.spread = 25.0
	_petals.initial_velocity_min = 14.0
	_petals.initial_velocity_max = 34.0
	_petals.angle_max = 360.0
	_petals.angular_velocity_min = -70.0
	_petals.angular_velocity_max = 70.0
	_petals.scale_amount_min = 0.18
	_petals.scale_amount_max = 0.3
	_petals.color = Color(1.0, 0.78, 0.85, 0.9)
	_air.add_child(_petals)


# --- layout -----------------------------------------------------------------------------


## `view` is the whole screen and `free` the part no panel covers, both in canvas units.
func fit(view: Vector2, free: Rect2) -> void:
	var k := sqrt(free.size.x * free.size.y / WORLD_AREA)
	scale = Vector2(k, k)
	position = free.position
	_ground.position = -free.position / k
	_ground.size = view / k
	(_ground.material as ShaderMaterial).set_shader_parameter("size", view / k)
	var next := Rect2(Vector2.ZERO, free.size / k)
	if next.is_equal_approx(area) and not _slots.is_empty():
		return
	area = next
	bubbles.area = area
	snek.set_area(area.grow(-10))
	_place_slots()
	_scatter_plants(Rect2(_ground.position, _ground.size))
	_fireflies.position = area.get_center()
	_fireflies.emission_rect_extents = area.size * 0.5
	_petals.position = area.get_center() - Vector2(area.size.x * 0.1, area.size.y * 0.1)
	_petals.emission_rect_extents = area.size * Vector2(0.45, 0.4)
	for key: String in _shown:
		for i in _shown[key].size():
			_shown[key][i].position = _slots[key][i]
	if _bowl:
		_bowl.position = bowl_spot()
	if gift:
		gift.position = Vector2(area.size.x * 0.5, area.size.y * 0.8)
	for id: int in foods:
		foods[id].position = foods[id].position.clamp(Vector2(40, 60), area.size - Vector2(40, 30))


func bowl_spot() -> Vector2:
	return area.size - Vector2(64, 26)


func _place_slots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var taken: Array[Vector3] = [Vector3(bowl_spot().x, bowl_spot().y, 44)]  # x, y, radius
	_slots.clear()
	for key: String in FIXED:
		_slots[key] = []
		var size: float = Data.find(Data.DECOR, key).size
		for spot: Vector2 in FIXED[key]:
			var p := spot * area.size
			p.x = clampf(p.x, size * 0.5, area.size.x - size * 0.5)
			p.y = maxf(p.y, size * (0.45 if key in FLAT else 0.86))
			_slots[key].append(p)
			taken.append(Vector3(p.x, p.y - (0.0 if key in FLAT else size * 0.25), size * 0.5))
	for key: String in ["lantern", "rock", "mush", "fern", "pebble"]:
		_slots[key] = []
		var row := Data.find(Data.DECOR, key)
		var r: float = row.size * 0.5
		for i: int in row.cap:
			var best := Vector2.ZERO
			var best_room := -INF
			for _try in 60:
				var p := Vector2(
					rng.randf_range(row.size * 0.5, area.size.x - row.size * 0.5),
					rng.randf_range(row.size * 0.9, area.size.y - 14.0))
				var room := INF
				for t in taken:
					room = minf(room, Vector2(t.x, t.y).distance_to(p - Vector2(0, r * 0.5)) - t.z - r)
				if room > best_room:
					best_room = room
					best = p
				if room > rng.randf_range(4.0, 60.0):
					break
			_slots[key].append(best)
			taken.append(Vector3(best.x, best.y - r * 0.5, r))


func _scatter_plants(everywhere: Rect2) -> void:
	for child in _scatter.get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var flowers: Array[Texture2D] = [
		preload("res://art/ground/flower_white.svg"), preload("res://art/ground/flower_pink.svg"),
		preload("res://art/ground/flower_lilac.svg"),
	]
	for i in int(everywhere.get_area() / 5600.0):
		var s := Sprite2D.new()
		var tuft := rng.randf() < 0.66
		s.texture = preload("res://art/ground/tuft.svg") if tuft else flowers[rng.randi() % 3]
		s.position = everywhere.position + Vector2(rng.randf(), rng.randf()) * everywhere.size
		s.scale = Vector2.ONE * (rng.randf_range(0.28, 0.46) if tuft else rng.randf_range(0.17, 0.27))
		s.modulate.a = 0.85
		if tuft:
			s.material = _sway
		_scatter.add_child(s)


func random_drop_point() -> Vector2:
	var p := area.size * 0.5
	for _i in 10:
		p = Vector2(randf_range(0.1, 0.9), randf_range(0.24, 0.92)) * area.size
		if p.distance_to(snek.head()) > 140.0:
			break
	return p


# --- decor ---------------------------------------------------------------------------------


## Match the drawn decor to what is owned. New pieces pop in unless `quiet`.
func sync_decor(counts: Dictionary, has_bowl: bool, quiet := false) -> void:
	for d in Data.DECOR:
		var want: int = mini(counts[d.key], d.cap)
		var have: Array = _shown[d.key]
		while have.size() > want:
			_drop_item(have.pop_back())
		while have.size() < want:
			var item := _make_item(d.key, have.size())
			have.append(item)
			if not quiet:
				_pop_in(item)
	if has_bowl and _bowl == null:
		_bowl = _make_sprite("bowl", 58.0)
		_bowl.position = bowl_spot()
		_items.add_child(_bowl)
		if not quiet:
			_pop_in(_bowl)
	elif not has_bowl and _bowl != null:
		_bowl.queue_free()
		_bowl = null
	_petals.emitting = counts.tree > 0 and not Prefs.calm


func bump(key: String) -> void:
	if not _shown[key].is_empty():
		var item: Node2D = _shown[key].pick_random()
		_pop_in(item, 0.82)
		fx.sparkles(item.position - Vector2(0, 20), 8, Data.WHITE)


func _pop_in(item: Node2D, from := 0.0) -> void:
	item.scale = Vector2(from, from)
	var tween := item.create_tween()
	tween.tween_property(item, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	fx.sparkles(item.position - Vector2(0, 24), 12, Data.WHITE, 50)


func _make_sprite(art: String, size: float) -> Node2D:
	var item := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.texture = load("res://art/decor/%s.svg" % art)
	sprite.scale = Vector2.ONE * size / sprite.texture.get_width()
	sprite.offset = Vector2(0, -sprite.texture.get_height() * 0.4)  # art stands on y = 90%
	item.add_child(sprite)
	return item


func _make_item(key: String, index: int) -> Node2D:
	var size: float = Data.find(Data.DECOR, key).size
	var item: Node2D
	if key == "pond":
		item = _make_pond(size, index)
		_flat.add_child(item)
	else:
		item = _make_sprite(key, size)
		_items.add_child(item)
	item.position = _slots[key][index]
	if key in LOW:
		item.set_meta("low", true)
	match key:
		"fern", "tree":
			var sway := _sway.duplicate() as ShaderMaterial
			sway.set_shader_parameter("amount", 10.0 if key == "fern" else 7.0)
			sway.set_shader_parameter("speed", 1.5 if key == "fern" else 0.9)
			item.get_child(0).material = sway
		"mush":
			_glow(item, Vector2(0, -size * 0.45), size * 2.0, Color(1.0, 0.45, 0.62), 0.08, 0.42)
		"lantern":
			_glow(item, Vector2(size * 0.06, -size * 0.45), size * 2.7, Color(1.0, 0.58, 0.22), 0.10, 0.5)
		"rock":
			_glow(item, Vector2(0, -size * 0.25), size * 1.5, Color(1.0, 0.55, 0.32), 0.14, 0.22)
		"house":
			for x: float in [-0.21, 0.21]:
				_glow(item, Vector2(size * x, -size * 0.22), size * 0.55, Color(1.0, 0.66, 0.26), 0.0, 0.6)
			item.add_child(_make_smoke(Vector2(size * 0.215, -size * 0.78)))
		"dome":
			_glow(item, Vector2(size * 0.1, -size * 0.6), size * 1.5, Color(0.45, 0.52, 1.0), 0.0, 0.32)
	return item


func _make_smoke(at: Vector2) -> CPUParticles2D:
	var smoke := CPUParticles2D.new()
	smoke.position = at
	smoke.texture = preload("res://art/fx/glow.svg")
	smoke.amount = 7
	smoke.lifetime = 3.2
	smoke.preprocess = 3.0
	smoke.direction = Vector2(0.25, -1)
	smoke.spread = 8.0
	smoke.gravity = Vector2(3, -2)
	smoke.initial_velocity_min = 9.0
	smoke.initial_velocity_max = 14.0
	smoke.scale_amount_min = 0.16
	smoke.scale_amount_max = 0.24
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	smoke.color_ramp = fade
	return smoke


func _make_pond(size: float, index: int) -> Node2D:
	var pond := Node2D.new()
	var quad := ColorRect.new()
	quad.size = Vector2(size, size * 0.62)
	quad.position = -quad.size * 0.5
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/pond.gdshader")
	mat.set_shader_parameter("noise", _noise)
	mat.set_shader_parameter("seed", 1.7 + index * 2.3)
	quad.material = mat
	pond.add_child(quad)
	var lily := Sprite2D.new()
	lily.texture = preload("res://art/decor/lily.svg")
	lily.scale = Vector2.ONE * size * 0.62 / lily.texture.get_width()
	lily.position = Vector2(0, 2)
	pond.add_child(lily)
	_ponds.append(mat)
	pond.set_meta("water", mat)
	return pond


## A soft light that grows from `day` to `night` strength after dark.
func _glow(item: Node2D, at: Vector2, size: float, color: Color, day: float, night: float) -> void:
	var g := Sprite2D.new()
	g.texture = preload("res://art/fx/glow.svg")
	g.material = additive()
	g.position = at
	g.scale = Vector2.ONE * size / g.texture.get_width()
	g.z_index = 1
	item.add_child(g)
	_glows.append({node = g, color = color, day = day, night = night, phase = randf() * TAU})


func _drop_item(item: Node2D) -> void:
	_glows = _glows.filter(func(g: Dictionary) -> bool: return not item.is_ancestor_of(g.node))
	if item.has_meta("water"):
		_ponds.erase(item.get_meta("water"))
	item.queue_free()


# --- snacks & visitors ------------------------------------------------------------------------


## Project Feeding's snacks onto falling and waiting sprites. `on_land` receives the id.
func sync_foods(feeding: Feeding, on_land: Callable) -> void:
	for id: int in feeding.snacks:
		var s: Feeding.Snack = feeding.snacks[id]
		if not foods.has(id):
			var food := Food.new()
			var at := random_drop_point()
			var height := 260.0
			if s.source == "bowl":
				at = bowl_spot() - Vector2(66, 0)
				height = 70.0
			elif s.source == "feast":
				height = 280.0 + s.ordinal * 80.0
			food.setup(s.key, at, height)
			food.landed.connect(on_land.bind(id))
			_food_layer.add_child(food)
			foods[id] = food
		foods[id].bite = s.bite()
	for id: int in foods.keys():
		if not feeding.snacks.has(id):
			foods[id].queue_free()
			foods.erase(id)


func food_positions() -> Dictionary:
	var out := {}
	for id: int in foods:
		out[id] = foods[id].position
	return out


func summon_butterfly() -> void:
	if butterfly:
		return
	butterfly = Butterfly.new()
	butterfly.setup(area)
	butterfly.left.connect(remove_butterfly)
	_air.add_child(butterfly)


func remove_butterfly() -> void:
	if butterfly:
		butterfly.queue_free()
		butterfly = null


func invite(key: String) -> void:
	if critter:
		return
	var needs: String = Data.find(Data.CRITTERS, key).needs
	var goal := area.size * Vector2(0.5, 0.8)
	if not _shown[needs].is_empty():
		goal = _shown[needs].pick_random().position + Vector2([-1, 1].pick_random() * 46.0, 22.0)
	goal = goal.clamp(Vector2(50, 90), area.size - Vector2(50, 24))
	critter = Critter.new()
	critter.setup(key, area, goal)
	critter.left.connect(remove_critter)
	_items.add_child(critter)


func remove_critter() -> void:
	if critter:
		critter.queue_free()
		critter = null


## A wrapped present waiting to be opened.
func show_gift() -> void:
	if gift:
		return
	gift = Node2D.new()
	var box := Sprite2D.new()
	box.texture = preload("res://art/fx/gift.svg")
	box.scale = Vector2.ONE * 58.0 / box.texture.get_width()
	box.offset = Vector2(0, -box.texture.get_height() * 0.4)
	gift.add_child(box)
	gift.position = Vector2(area.size.x * 0.5, area.size.y * 0.8)
	_glow(gift, Vector2(0, -24), 130.0, Color(1.0, 0.8, 0.4), 0.3, 0.35)
	_items.add_child(gift)
	_pop_in(gift)
	if not Prefs.calm:
		var hop := box.create_tween().set_loops()
		hop.tween_interval(1.6)
		for step: Array in [[-14.0, 0.09], [0.0, 0.1], [-7.0, 0.07], [0.0, 0.08]]:
			hop.tween_property(box, "position:y", step[0], step[1])


func gift_hit(p: Vector2, slack := 0.0) -> bool:
	return gift != null and p.distance_to(gift.position - Vector2(0, 24)) < 38.0 + slack


func remove_gift() -> void:
	if gift:
		_drop_item(gift)
		gift = null


# --- time -----------------------------------------------------------------------------------------


func night() -> float:
	return smoothstep(0.58, 0.68, time) * (1.0 - smoothstep(0.90, 0.99, time))


func _process(delta: float) -> void:
	time = fposmod(time + delta / DAY_SECONDS, 1.0)
	for i in range(1, SKY.size()):
		if time <= SKY[i][0]:
			_tint.color = SKY[i - 1][1].lerp(SKY[i][1], inverse_lerp(SKY[i - 1][0], SKY[i][0], time))
			break
	var dark := night()
	# Undo part of the night tint, so glowing skins shine without a light of their own.
	var undo := Color(1.0 / _tint.color.r, 1.0 / _tint.color.g, 1.0 / _tint.color.b)
	snek.modulate = Color.WHITE.lerp(undo, dark * snek.night_glow())
	_fireflies.modulate.a = dark
	_fireflies.visible = dark > 0.01
	var now := Time.get_ticks_msec() / 1000.0
	for g in _glows:
		var pulse := 1.0 if Prefs.calm else 1.0 + 0.14 * sin(now * 1.7 + g.phase)
		g.node.modulate = Color(g.color, lerpf(g.day, g.night, dark) * pulse)
	if butterfly and randf() < delta * 14.0:
		fx.sparkles(butterfly.position, 1, Data.BUTTER, 10)
	_sort_against_snek()
	_ripple(delta)


## Snek is one long sprite, so each piece of decor decides whether it stands in front of
## the part of Snek passing by. A third of the pieces re-check each frame.
func _sort_against_snek() -> void:
	_sort_step = (_sort_step + 1) % 3
	var i := 0
	for item: Node2D in _items.get_children():
		i += 1
		if i % 3 != _sort_step or item is Critter or item.has_meta("low"):
			continue
		var best := INF
		var below := false
		for s in range(0, snek.segments.size(), 3):
			var d := absf(snek.segments[s].x - item.position.x) + maxf(0.0, absf(snek.segments[s].y - item.position.y) - 20.0)
			if d < best:
				best = d
				below = snek.segments[s].y + snek.radius * 0.4 < item.position.y
		item.z_index = 1 if below and best < 140.0 else 0


func _ripple(delta: float) -> void:
	for i in _ponds.size():
		var pond: Node2D = _shown.pond[i]
		var half := Vector2(80, 49.6)
		var local := (snek.head() - pond.position) / half
		var age: float = pond.get_meta("age", 9.0) + delta
		if age > 0.9 and local.length() < 0.8:
			age = 0.0
			_ponds[i].set_shader_parameter("ripple", local)
		pond.set_meta("age", age)
		_ponds[i].set_shader_parameter("ripple_age", age)
