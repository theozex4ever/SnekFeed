extends SceneTree
## Renders the app icons and store banners with the game's own Snek and art. Needs a real renderer:
##   godot --path godot -s res://tests/store_art.gd
## Writes icon.png and splash.png (then run `--import`), godot/store/*.png and the README banner.
## Only Sprout, the first skin, appears here. The others are for players to discover.

const STORE := "res://store/"

## Every banner is the game's own garden. `props` are [art, middle, width, turn], drawn from the back.
## `snek` is a curve as in _pose, and `front` is drawn over Snek.
const BANNERS := {
	"res://../docs/images/banner.webp": {
		size = Vector2i(1280, 440), sharp = 2.0, title = Vector2(592, 118), font = 146, round = 36,
		girth = 37.0,
		snek = [
			[Vector2(1000, 272), Vector2(20, 70)], [Vector2(840, 372), Vector2(-90, 0)],
			[Vector2(640, 296), Vector2(-90, 0)], [Vector2(440, 372), Vector2(-90, 0)],
			[Vector2(262, 296), Vector2(-60, -30)],
		],
		props = [
			["decor/tree", Vector2(1190, 112), 220], ["decor/house", Vector2(118, 122), 190],
			["decor/lantern", Vector2(306, 226), 84],
			["decor/pond", Vector2(1130, 350), 210], ["decor/fern", Vector2(60, 262), 84],
			["decor/mush", Vector2(196, 236), 62], ["decor/rock", Vector2(700, 408), 78],
			["critters/bird", Vector2(908, 38), 54], ["critters/bunny", Vector2(150, 330), 92],
		],
		front = [
			["decor/mush", Vector2(1246, 268), 72], ["decor/fern", Vector2(1010, 420), 88],
			["decor/pebble", Vector2(540, 424), 54], ["critters/duck", Vector2(1140, 340), 70],
			["critters/frog", Vector2(1218, 398), 66], ["critters/hedgehog", Vector2(352, 404), 74],
			["decor/fern", Vector2(34, 412), 96], ["critters/ladybug", Vector2(500, 268), 34],
			["snacks/berry", Vector2(1124, 250), 58, 0.2], ["snacks/cake", Vector2(560, 384), 58, -0.1],
			["snacks/dump", Vector2(748, 376), 48, 0.1], ["snacks/blue", Vector2(238, 400), 46, 0.0],
			["icons/heart", Vector2(912, 214), 30, -0.3], ["icons/heart", Vector2(1072, 120), 24, 0.3],
		],
	},
	"res://store/play_feature_1024x500.png": {
		size = Vector2i(1024, 500), sharp = 2.0, title = Vector2(270, 200), font = 160, stacked = true, round = 0,
		girth = 46.0,
		snek = [
			[Vector2(730, 236), Vector2(10, 90)], [Vector2(850, 408), Vector2(90, -20)],
			[Vector2(860, 300), Vector2(-60, -60)], [Vector2(640, 392), Vector2(-90, 40)],
			[Vector2(440, 420), Vector2(-80, -20)],
		],
		props = [
			["decor/tree", Vector2(930, 104), 210], ["decor/house", Vector2(548, 100), 180],
			["decor/mush", Vector2(556, 262), 70], ["decor/lantern", Vector2(806, 84), 84],
			["critters/bunny", Vector2(500, 322), 84],
		],
		front = [
			["decor/fern", Vector2(60, 440), 110], ["decor/mush", Vector2(980, 320), 84],
			["critters/hedgehog", Vector2(236, 436), 78], ["critters/frog", Vector2(964, 450), 72],
			["snacks/berry", Vector2(862, 214), 60, 0.2], ["snacks/cake", Vector2(338, 440), 60, -0.1],
			["snacks/dump", Vector2(620, 462), 50, 0.1],
			["icons/heart", Vector2(640, 130), 32, -0.3], ["icons/heart", Vector2(826, 150), 24, 0.3],
		],
	},
	"res://store/itch_cover_630x500.png": {
		size = Vector2i(630, 500), sharp = 2.0, title = Vector2(315, 84), font = 116, round = 0,
		girth = 37.0,
		snek = [
			[Vector2(306, 352), Vector2(-6, 60)], [Vector2(400, 446), Vector2(80, 0)],
			[Vector2(478, 352), Vector2(-40, -60)], [Vector2(300, 392), Vector2(-90, 40)],
			[Vector2(110, 372), Vector2(-40, -40)],
		],
		props = [
			["decor/house", Vector2(84, 206), 140], ["decor/tree", Vector2(560, 218), 160],
			["critters/bunny", Vector2(196, 262), 66],
		],
		front = [
			["decor/fern", Vector2(36, 452), 96], ["decor/mush", Vector2(596, 368), 72],
			["critters/frog", Vector2(572, 456), 68], ["critters/hedgehog", Vector2(150, 464), 70],
			["snacks/berry", Vector2(424, 274), 56, 0.2], ["snacks/cake", Vector2(262, 464), 50, -0.1],
			["icons/heart", Vector2(236, 196), 26, -0.3], ["icons/heart", Vector2(382, 206), 20, 0.3],
		],
	},
}

## Surrounds what a texture shows with a white edge, like a sticker.
const STICKER := """
shader_type canvas_item;
uniform float edge = 0.02;
void fragment() {
	float a = 0.0;
	for (int ring = 1; ring <= 3; ring++) {
		for (int i = 0; i < 32; i++) {
			float turn = float(i) * 6.28318 / 32.0;
			a = max(a, texture(TEXTURE, UV + vec2(cos(turn), sin(turn)) * edge * float(ring) / 3.0).a);
		}
	}
	COLOR = vec4(vec3(1.0), smoothstep(0.35, 0.75, a));
}
"""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	load("res://scripts/look.gd").fonts()
	await _icon("res://icon.png", 512, 1.0, true, true)
	await _icon("res://splash.png", 512, 1.0, false, false)
	await _icon(STORE + "icon_512.png", 512, 1.0, true, false)  # Google Play rounds the corners itself
	await _icon(STORE + "icon_192.png", 192, 1.0, true, true)
	await _icon(STORE + "icon_foreground_432.png", 432, 0.68, false, false)
	await _icon(STORE + "icon_background_432.png", 432, 0.0, true, false)
	for file: String in BANNERS:
		await _banner(file, BANNERS[file])
	quit()


func _stage(size: Vector2i, clear: bool) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.transparent_bg = clear
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	return v


func _save(v: SubViewport, path: String, size: Vector2i, opaque: bool) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := v.get_texture().get_image()
	if image.get_size() != size:
		image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8 if opaque else Image.FORMAT_RGBA8)
	if not opaque:  # drawing over nothing leaves colors multiplied by alpha, PNG wants them plain
		for y in size.y:
			for x in size.x:
				var c := image.get_pixel(x, y)
				if c.a > 0.0:
					image.set_pixel(x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a))
	if path.get_extension() == "webp":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		image.save_webp(ProjectSettings.globalize_path(path), true, 0.92)
	else:
		image.save_png(path)
	print(path, " ", image.get_size())
	v.queue_free()


## A Snek posed along a curve, head first. Points are [position, handle toward the tail].
func _pose(points: Array, girth: float, skin: String, hat := "", look := Vector2(0.3, 0.2)) -> Node2D:
	var curve := Curve2D.new()
	curve.bake_interval = 1.5
	for p: Array in points:
		curve.add_point(p[0], -p[1], p[1])
	var s: Node2D = load("res://scripts/snek.gd").new()
	root.add_child(s)
	s.level = 1  # baby proportions
	s.radius = girth
	s.set_skin(skin)
	s.set_hat(hat)
	s._trail = curve.get_baked_points()
	s.segments.clear()
	for i in int(curve.get_baked_length() / s._gap()):
		s.segments.append(points[0][0])
	s._follow()
	s.heading = (-points[0][1] as Vector2).angle()
	s._look = look
	s._blink = 9.0
	s._render()
	root.remove_child(s)
	return s


func _sprite(art: String, at: Vector2, size: float, turn := 0.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://art/%s.svg" % art)
	s.scale = Vector2.ONE * size / s.texture.get_width()
	s.position = at
	s.rotation = turn
	return s


## Clips a card of this size to rounded corners.
func _rounded(size: Vector2, radius: int) -> Panel:
	var mask := Panel.new()
	var shape := StyleBoxFlat.new()
	shape.bg_color = Color.WHITE
	shape.set_corner_radius_all(radius)
	shape.corner_detail = 24
	mask.add_theme_stylebox_override("panel", shape)
	mask.size = size
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	return mask


## Snek up close, hungry, with the strawberry they are about to eat.
func _portrait() -> Node2D:
	var all := Node2D.new()
	all.scale = Vector2(1.07, 1.07)
	all.position = Vector2(-32, -162)
	# Posed small and scaled up, so that the body's outline is as bold as the head's.
	const UP := 4.0
	var s := _pose([
		[Vector2(512, 676) / UP, Vector2(70, 60) / UP],
		[Vector2(770, 800) / UP, Vector2(20, 80) / UP],
		[Vector2(520, 890) / UP, Vector2(-170, 0) / UP],
		[Vector2(222, 770) / UP, Vector2(-30, -90) / UP],
		[Vector2(120, 560) / UP, Vector2(-20, -60) / UP],
	], 112.0 / UP, "mint", "", Vector2(0.35, 0.3))
	s.scale = Vector2(UP, UP)
	s._shadow.visible = false
	s.toy = Vector2.ZERO  # a smile with wide open eyes
	all.add_child(s)
	all.add_child(_sprite("snacks/berry", Vector2(812, 836), 270, 0.2))
	return all


## `zoom` scales Snek about the middle; Android masks an adaptive icon to its inner two thirds.
func _icon(path: String, size: int, zoom: float, ground: bool, rounded: bool) -> void:
	const BIG := 1024
	var v := _stage(Vector2i(BIG, BIG), not ground or rounded)
	var under: Node = v
	if ground:
		if rounded:
			under = _rounded(Vector2(BIG, BIG), 220)
			v.add_child(under)
		var ramp := GradientTexture2D.new()
		ramp.gradient = Gradient.new()
		ramp.gradient.colors = PackedColorArray([Color("ffd98f"), Color("ff9fb4"), Color("f0709c")])
		ramp.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		ramp.fill = GradientTexture2D.FILL_RADIAL
		ramp.fill_from = Vector2(0.45, 0.35)
		ramp.fill_to = Vector2(1.1, 1.1)
		ramp.width = BIG
		ramp.height = BIG
		var card := TextureRect.new()
		card.texture = ramp
		under.add_child(card)
	if zoom > 0.0:
		var cut := _stage(Vector2i(BIG, BIG), true)
		cut.add_child(_portrait())
		var white := Sprite2D.new()
		white.texture = cut.get_texture()
		var shader := Shader.new()
		shader.code = STICKER
		var sticker := ShaderMaterial.new()
		sticker.shader = shader
		white.material = sticker
		var all := Node2D.new()
		all.scale = Vector2(zoom, zoom)
		all.position = Vector2(BIG, BIG) * 0.5
		all.add_child(white)
		var snek := Sprite2D.new()
		snek.texture = cut.get_texture()
		var plain := CanvasItemMaterial.new()
		plain.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		snek.material = plain
		all.add_child(snek)
		under.add_child(all)
	await _save(v, path, Vector2i(size, size), ground and not rounded)


func _banner(path: String, o: Dictionary) -> void:
	var size: Vector2 = Vector2(o.size)
	var v := _stage(Vector2i(size * o.sharp), o.round > 0)
	var all := Node2D.new()
	all.scale = Vector2(o.sharp, o.sharp)
	v.add_child(all)
	var card: Node = all
	if o.round > 0:
		card = _rounded(size, o.round)
		all.add_child(card)
	var garden: Node2D = load("res://scripts/garden.gd").new()
	card.add_child(garden)
	garden.set_process(false)
	garden.snek.visible = false
	garden.fit(size, Rect2(Vector2.ZERO, size))
	garden.scale = Vector2.ONE
	garden.position = Vector2.ZERO
	garden._ground.position = Vector2.ZERO
	garden._ground.size = size
	garden._scatter.scale = Vector2(garden.scale)
	for p: Array in o.props:
		_prop(card, p)
	var s := _pose(o.snek, o.girth, "mint", "", Vector2(0.7, 0.1))
	s.toy = Vector2.ZERO
	card.add_child(s)
	for p: Array in o.front:
		_prop(card, p)

	var title := Label.new()
	title.text = "Snek\nFeed" if o.has("stacked") else "Snek Feed"
	var font := LabelSettings.new()
	font.font = load("res://scripts/look.gd").bold
	font.font_size = o.font
	font.font_color = Color.WHITE
	font.outline_size = 34
	font.outline_color = Color("6f4a72")
	font.line_spacing = -46.0
	font.shadow_color = Color(0.3, 0.2, 0.35, 0.28)
	font.shadow_offset = Vector2(0, 7)
	font.shadow_size = 34
	title.label_settings = font
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(title)
	title.reset_size()
	title.position = o.title - title.size * 0.5
	await _save(v, path, o.size * (2 if o.round > 0 else 1), o.round == 0)


## Things that stand on the ground get a soft shadow.
func _prop(on: Node, p: Array) -> void:
	var art := _sprite(p[0], p[1], p[2], p[3] if p.size() > 3 else 0.0)
	if not p[0].begins_with("icons/") and not p[0] in ["decor/pond", "critters/bird"]:
		var shade := _sprite("fx/glow", p[1] + Vector2(0, art.texture.get_height() * art.scale.y * 0.42), p[2] * 1.15)
		shade.scale.y *= 0.3
		shade.modulate = Color(0.2, 0.32, 0.3, 0.35)
		on.add_child(shade)
	on.add_child(art)
