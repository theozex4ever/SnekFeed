class_name Garden
extends Node2D
## The terrarium: ground, home pieces, time of day, dropped snacks and visitors.
##
## The garden has the same area on every screen and scales to fit the free part of it, so a phone
## in portrait and a wide monitor hold the same amount of home. Its origin is its middle, and it
## grows by zooming out: nothing already there has to move. Plot decides where pieces stand.

signal visitor_changed(present: bool)

const DAY_SECONDS := 480.0
const GROW_SECONDS := 1.8
const LOW := ["pebble", "rock", "fern", "mush"]  # Snek always slides over these
const RAIN_TINT := Color(0.83, 0.88, 0.96)
## Tint through one day: [time, color]. The tint skips the interface and every glow.
const SKY := [
	[0.0, Color(1.0, 0.95, 0.90)], [0.10, Color.WHITE], [0.48, Color.WHITE], [0.56, Color(1.16, 0.94, 0.92)],
	[0.62, Color(1.02, 0.78, 0.94)], [0.69, Color(0.64, 0.62, 0.92)], [0.90, Color(0.60, 0.61, 0.92)], [0.95, Color(0.90, 0.78, 0.92)], [1.0, Color(1.0, 0.95, 0.90)],
]

static var _add_material: CanvasItemMaterial

var area := Rect2(-350, -300, 700, 600)
var zoom := 1.0  ## how far the view has zoomed out, for things that keep their size on screen
var pieces := {}  ## home piece id -> the node drawing it
var time := 0.0  ## 0..1 through the day
var snek := Snek.new()
var fx := FX.new()
var foods := {}  ## snack id -> Food
var butterfly: Butterfly
var critter: Critter
var gift: Node2D
var bubbles := Bubbles.new()
var trail := FireflyTrail.new()
var weather := Weather.new()
var arranger := Arranger.new(self)
var plot := Plot.new()

var scenery := PlayScenery.new()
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
var _view := Vector2.ZERO
var _free := Rect2()
var _places := {}  # GameState.places, shared so that new pieces can be given a place
var _size := -1  # which of Data.PLOTS the garden has, or is growing towards
var _grown := 1.0
var _growth: Tween
var _settling: Tween
var _glows: Array[Dictionary] = []
var _ponds: Array[Node2D] = []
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
	for node: Node in [_tint, _ground, _scatter, _flat, _items, _food_layer, scenery, snek, _air, weather, bubbles, trail, fx, arranger]:
		add_child(node)
	_air.z_index = 2
	weather.z_index = 2
	bubbles.z_index = 3
	trail.z_index = 1  # above the path of the body, below the face
	fx.z_index = 3
	var bright := CanvasItemMaterial.new()  # numbers and hearts stay readable at night
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	fx.material = bright
	_food_layer.y_sort_enabled = true
	_setup_ambient()
	plot.shape(area.size)
	plot.resize(1.0)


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
	_view = view
	_free = free
	var reshaped := plot.shape(free.size)
	_scatter_plants()
	_frame(reshaped)
	if reshaped and gift:
		gift.position = _gift_spot()


## Lay everything out at the current size. `reshaped` means the proportions changed too.
func _frame(reshaped := false) -> void:
	plot.resize(_grown)
	area = plot.area
	zoom = maxf(1.0, _grown)
	var k := _free.size.x / area.size.x
	scale = Vector2(k, k)
	position = _free.get_center()
	_ground.position = -position / k
	_ground.size = _view / k
	var lawn: ShaderMaterial = _ground.material
	lawn.set_shader_parameter("size", _ground.size)
	lawn.set_shader_parameter("origin", _ground.position)
	scenery.bounds = _ground.get_rect()
	scenery.queue_redraw()
	bubbles.area = area
	bubbles.zoom = zoom
	fx.zoom = zoom
	weather.cover(area, _ground.get_rect())
	var before := snek.roam()
	snek.set_area(area.grow(-10), reshaped)
	trail.resize(before, snek.roam(), zoom)
	_fireflies.emission_rect_extents = area.size * 0.5
	_petals.position = area.size * -0.1
	_petals.emission_rect_extents = area.size * Vector2(0.45, 0.4)
	if reshaped:
		arranger.cancel()
	place()
	if gift:
		gift.position = plot.keep_in(gift.position, "bowl")
	for id: int in foods:
		foods[id].position = foods[id].position.clamp(area.position + Vector2(40, 60), area.end - Vector2(40, 30))


## Zoom out to one of Data.PLOTS, or back in after a shed.
func _grow_to(size: int, quiet: bool) -> void:
	if size == _size:
		return
	_size = size
	if _growth:
		_growth.kill()
	if quiet or Prefs.calm:
		_set_grown(Plot.width(size))
		return
	_growth = create_tween()
	_growth.tween_method(_set_grown, _grown, Plot.width(size), GROW_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _set_grown(width: float) -> void:
	_grown = width
	if _free.has_area():
		_frame()


## Grass and flowers for the largest garden, so growing reveals more of the same lawn.
func _scatter_plants() -> void:
	for child in _scatter.get_children():
		child.queue_free()
	var k := _free.size.x / (plot.base.x * Plot.width(Data.PLOTS.size() - 1))
	var everywhere := Rect2(-_free.get_center() / k, _view / k)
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


func _at(across: float, down: float) -> Vector2:
	return area.position + Vector2(across, down) * area.size


## Somewhere in the garden, but close enough that dinner does not get longer as it grows.
func random_drop_point() -> Vector2:
	var p := Vector2.ZERO
	for _i in 16:
		p = _at(randf_range(0.1, 0.9), randf_range(0.24, 0.92))
		var far := p.distance_to(snek.head())
		if far > 140.0 and far < 460.0:
			break
	return p


# --- home pieces ------------------------------------------------------------------------------


## Match the drawn pieces to what is owned and where it was put, and grow the terrarium to suit.
## New pieces pop in unless `quiet`, which is for a whole other save. In an arranged home they are given a clear place of their own.
func sync_home(st: GameState, quiet := false) -> void:
	if _settling and _settling.is_valid():
		place()  # some of the walking pieces may be about to go
	_places = st.places
	_grow_to(st.plot(), quiet)
	var wanted := st.home_pieces()
	for id: String in pieces.keys():
		if id not in wanted or st.is_put_away(id):
			_drop_item(pieces[id])
			pieces.erase(id)
	for id in wanted:
		if pieces.has(id) or st.is_put_away(id):
			continue
		if not _places.is_empty() and not _places.has(id):
			plot.resize(Plot.width(_size))  # the new ground counts, even while it is still growing
			_places[id] = plot.offset(plot.clear_spot(plot.spot(id, {}), Plot.key_of(id), footprints()))
			plot.resize(_grown)
		var item := _make_item(id)
		pieces[id] = item
		if not quiet:
			_pop_in(item)
	if quiet:
		place()
	_petals.emitting = st.decor.tree > 0 and not Prefs.calm


## From now on the home is the player's: whatever stands somewhere stays there.
func keep_places() -> void:
	plot.resize(Plot.width(_size))
	for id: String in pieces:
		if not _places.has(id):
			_places[id] = plot.offset(plot.spot(id, {}))
	plot.resize(_grown)


## Every piece straight to where it belongs, except the one in the player's hand.
func place() -> void:
	if _settling:
		_settling.kill()
	for id: String in pieces:
		if id != arranger.held:
			pieces[id].position = plot.spot(id, _places)


## The same at a walk, for when the arrangement changed as a whole.
func settle() -> void:
	if Prefs.calm or pieces.is_empty():
		place()
		return
	if _settling:
		_settling.kill()
	_settling = create_tween().set_parallel()
	for id: String in pieces:
		_settling.tween_property(pieces[id], "position", plot.spot(id, _places), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The drawn pieces of one kind.
func shown(key: String) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for id: String in pieces:
		if Plot.key_of(id) == key:
			found.append(pieces[id])
	return found


func footprints() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for id: String in pieces:
		out.append(Plot.footprint(pieces[id].position, Plot.key_of(id)))
	return out


func bump(key: String) -> void:
	var some := shown(key)
	if not some.is_empty():
		var item: Node2D = some.pick_random()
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


func _make_item(id: String) -> Node2D:
	var key := Plot.key_of(id)
	var size := Plot.size_of(key)
	var item: Node2D
	if key == "pond":
		item = _make_pond(size, id.get_slice(":", 1).to_int())
		_flat.add_child(item)
	else:
		item = _make_sprite(key, size)
		_items.add_child(item)
	item.position = plot.spot(id, _places)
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
	_ponds.append(pond)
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
	_ponds.erase(item)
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
			if s.source == "bowl" and pieces.has(Plot.BOWL):
				var bowl: Vector2 = pieces[Plot.BOWL].position
				at = bowl + Vector2(66.0 if bowl.x < 0.0 else -66.0, 0)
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


## A new Feeding instance reuses ids, so no old sprite can survive a save import.
func clear_foods() -> void:
	for food: Food in foods.values():
		food.queue_free()
	foods.clear()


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
	butterfly.scale = Vector2(zoom, zoom)
	butterfly.left.connect(remove_butterfly)
	_air.add_child(butterfly)


func remove_butterfly() -> void:
	if butterfly:
		butterfly.queue_free()
		butterfly = null


func invite(key: String, greetings := 0, invited := false) -> void:
	if critter:
		return
	var needs: String = Data.find(Data.CRITTERS, key).needs
	var goal := _at(0.5, 0.8)
	var favorites := shown(needs)
	if greetings >= Data.FRIEND_AT:
		# Arrive beside Snek on the side with more room, leaving both faces tappable.
		var side := -1.0 if snek.head().x > area.get_center().x else 1.0
		goal = snek.head() + Vector2(side * (snek.head_radius() + 54), 20)
	elif not favorites.is_empty():
		goal = favorites.pick_random().position + Vector2([-1, 1].pick_random() * 46.0, 22.0)
	goal = goal.clamp(area.position + Vector2(50, 90), area.end - Vector2(50, 24))
	critter = Critter.new()
	critter.visible = not scenery.visible
	critter.greetings = greetings
	critter.invited = invited
	critter.setup(key, area, goal)
	critter.left.connect(remove_critter)
	critter.answered.connect(_friend_reply)
	_items.add_child(critter)
	visitor_changed.emit(true)


func _friend_reply(at: Vector2) -> void:
	Sfx.play("pop", 1.3)
	if not Prefs.calm:
		fx.hum(at)
	if critter.greetings < Data.FRIEND_AT or snek.whim != "duet":
		return
	var face := snek.face()
	var above := face - Vector2(0, snek.head_radius())
	if critter.key == "hedgehog":
		snek.start_whim("sleepyhead")
	elif critter.key in ["frog", "bunny"]:
		snek.celebrate()
	elif critter.greetings >= Data.BEST_FRIEND_AT:
		snek.adore()
	if Prefs.calm:
		return
	match critter.key:
		"ladybug": fx.petals(at.lerp(above, 0.5), true)
		"snail":
			for i in 7:
				fx.sparkles(critter.position.lerp(face, i / 6.0), 2, Data.WHITE, 8)
		"hedgehog": fx.zzz(at)
		"frog":
			fx.ring(critter.position, Data.SKY, 56)
			fx.ring(face, Data.SKY, 40)
		"duck":
			for i in 8:
				fx.trail("bubble", at.lerp(above, i / 7.0))
		"bunny": fx.petals(above.lerp(at, 0.5), false)
		"moth":
			fx.sparkles(at, 10, Data.BUTTER, 26)
			fx.sparkles(above, 10, Data.LILAC, 26)
		"bird":
			fx.hum(above)
			fx.hum(at + Vector2(20, -12))


func remove_critter() -> void:
	if critter:
		critter.queue_free()
		critter = null
		visitor_changed.emit(false)


## Never behind the furniture, wherever the player puts it.
func _gift_spot() -> Vector2:
	return plot.clear_spot(_at(0.5, 0.8), "bowl", footprints())


## A wrapped present waiting to be opened.
func show_gift() -> void:
	if gift:
		return
	gift = Node2D.new()
	gift.visible = not scenery.visible
	var box := Sprite2D.new()
	box.texture = preload("res://art/fx/gift.svg")
	box.scale = Vector2.ONE * 58.0 / box.texture.get_width()
	box.offset = Vector2(0, -box.texture.get_height() * 0.4)
	gift.add_child(box)
	gift.position = _gift_spot()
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


func sync_playfield(bathing := false) -> void:
	var on := trail.active or bubbles.running or bathing
	if scenery.visible == on:
		return
	scenery.visible = on
	scenery.night = trail.active
	scenery.bathing = bathing
	scenery.queue_redraw()
	# The tub draws its own close-up of Snek.
	snek.visible = not bathing
	fx.visible = not bathing
	for layer: CanvasItem in [_food_layer, _air, weather, critter, gift]:
		if layer:
			layer.visible = not on
	# Cool the grass under the pink light so it keeps its color.
	var lawn: ShaderMaterial = _ground.material
	lawn.set_shader_parameter("grass", Color("bfedf6") if bubbles.running else null)
	lawn.set_shader_parameter("shade", Color("80d8db") if bubbles.running else null)
	lawn.set_shader_parameter("light", Color("ffeddf") if bubbles.running else null)
	if on:
		lift_home(false)  # even tall pieces must stay behind the path
	_update_light()


func night() -> float:
	return smoothstep(0.58, 0.68, time) * (1.0 - smoothstep(0.90, 0.99, time))


func _process(delta: float) -> void:
	time = fposmod(time + delta / DAY_SECONDS, 1.0)
	_update_light()
	if not scenery.visible:
		if butterfly and randf() < delta * 14.0:
			fx.sparkles(butterfly.position, 1, Data.BUTTER, 10)
		_sort_against_snek()
	_ripple(delta)


func _update_light() -> void:
	for i in range(1, SKY.size()):
		if time <= SKY[i][0]:
			_tint.color = SKY[i - 1][1].lerp(SKY[i][1], inverse_lerp(SKY[i - 1][0], SKY[i][0], time))
			break
	_tint.color *= Color.WHITE.lerp(RAIN_TINT, weather.wet)
	var dark := night()
	if scenery.visible:
		_tint.color = Color.WHITE
		dark = float(scenery.night)
	(_ground.material as ShaderMaterial).set_shader_parameter("wet", 0.0 if scenery.visible else weather.soaked)
	# Undo part of the night tint, so glowing skins shine without a light of their own.
	var undo := Color(1.0 / _tint.color.r, 1.0 / _tint.color.g, 1.0 / _tint.color.b)
	snek.modulate = Color.WHITE.lerp(undo, dark * snek.night_glow())
	weather.modulate = Color.WHITE.lerp(undo, dark * 0.7)
	_fireflies.modulate.a = dark * (1.0 - weather.wet)
	_fireflies.visible = _fireflies.modulate.a > 0.01
	var now := Time.get_ticks_msec() / 1000.0
	for g in _glows:
		var pulse := 1.0 if Prefs.calm else 1.0 + 0.14 * sin(now * 1.7 + g.phase)
		g.node.modulate = Color(g.color, lerpf(g.day, g.night, dark) * pulse)


## The whole body shares one layer. Keep the order chosen on approach until the
## tail clears the piece, even if a nearer coil passes on the opposite side.
func _sort_against_snek() -> void:
	if arranger.active:
		return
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
		if best > 150.0:
			item.remove_meta("crossing")
			item.z_index = 0
		elif best < 140.0 and not item.has_meta("crossing"):
			item.set_meta("crossing", true)
			item.z_index = 1 if below else 0


func _ripple(delta: float) -> void:
	for pond in _ponds:
		var water: ShaderMaterial = pond.get_meta("water")
		var half := Vector2(80, 49.6)
		var local := (snek.head() - pond.position) / half
		var age: float = pond.get_meta("age", 9.0) + delta
		if age > 0.9 and local.length() < 0.8:
			age = 0.0
			water.set_shader_parameter("ripple", local)
		elif age > 0.7 and weather.wet > 0.5:
			age = 0.0
			water.set_shader_parameter("ripple", Vector2.from_angle(randf() * TAU) * randf_range(0.1, 0.6))
		pond.set_meta("age", age)
		water.set_shader_parameter("ripple_age", age)


## While arranging, furniture stands in front of Snek so that nothing hides from the hand.
func lift_home(on: bool) -> void:
	_items.z_index = 3 if on else 0
	for item: Node2D in _items.get_children():
		item.z_index = 0
		item.remove_meta("crossing")
