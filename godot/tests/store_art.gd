extends SceneTree
## Renders the app icons and store banners with the game's own Snek and art. Needs a real renderer:
##   godot --path godot -s res://tests/store_art.gd
## Writes icon.png and splash.png (then run `--import`) and godot/store/*.png.

const STORE := "res://store/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	load("res://scripts/look.gd").fonts()
	await _icon("res://icon.png", 512, 1.0, true, true)
	await _icon("res://splash.png", 512, 1.0, false, false)
	await _icon(STORE + "icon_512.png", 512, 1.0, true, false)  # Google Play rounds the corners itself
	await _icon(STORE + "icon_192.png", 192, 1.0, true, true)
	await _icon(STORE + "icon_foreground_432.png", 432, 0.66, false, false)
	await _icon(STORE + "icon_background_432.png", 432, 0.0, true, false)
	await _banner("itch_cover_630x500.png", Vector2i(630, 500), 2.0, Vector2(0.5, 0.21), 104)
	await _banner("play_feature_1024x500.png", Vector2i(1024, 500), 1.0, Vector2(0.27, 0.42), 104)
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


## `zoom` scales Snek about the middle; Android masks an adaptive icon to its inner two thirds.
func _icon(path: String, size: int, zoom: float, ground: bool, rounded: bool) -> void:
	const BIG := 1024
	var v := _stage(Vector2i(BIG, BIG), not ground or rounded)
	if ground:
		var card := Panel.new()
		var style := StyleBoxTexture.new()
		var ramp := GradientTexture2D.new()
		ramp.gradient = Gradient.new()
		ramp.gradient.colors = PackedColorArray([Color("fff3dc"), Color("ffc9d6")])
		ramp.fill = GradientTexture2D.FILL_RADIAL
		ramp.fill_from = Vector2(0.4, 0.3)
		ramp.fill_to = Vector2(1.05, 1.05)
		ramp.width = BIG
		ramp.height = BIG
		style.texture = ramp
		card.add_theme_stylebox_override("panel", style)
		card.size = Vector2(BIG, BIG)
		if rounded:
			var mask := Panel.new()
			var shape := StyleBoxFlat.new()
			shape.bg_color = Color.WHITE
			shape.set_corner_radius_all(220)
			shape.corner_detail = 24
			mask.add_theme_stylebox_override("panel", shape)
			mask.size = card.size
			mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
			mask.add_child(card)
			v.add_child(mask)
		else:
			v.add_child(card)
	if zoom > 0.0:
		var all := Node2D.new()
		all.scale = Vector2(zoom, zoom)
		all.position = Vector2(BIG, BIG) * 0.5 * (1.0 - zoom)
		var s := _pose([
			[Vector2(480, 430), Vector2(-30, 160)],
			[Vector2(660, 790), Vector2(130, 0)],
			[Vector2(790, 610), Vector2(-60, -110)],
			[Vector2(380, 790), Vector2(-150, 10)],
			[Vector2(165, 620), Vector2(10, -70)],
		], 94.0, "mint")
		s.position.y = 20.0
		all.add_child(s)
		all.add_child(_sprite("icons/heart", Vector2(830, 230), 180, 0.25))
		v.add_child(all)
	await _save(v, path, Vector2i(size, size), ground and not rounded)


func _banner(file: String, size: Vector2i, sharp: float, title_at: Vector2, font_size: int) -> void:
	var v := _stage(Vector2i(Vector2(size) * sharp), false)
	var all := Node2D.new()
	all.scale = Vector2(sharp, sharp)
	v.add_child(all)
	var garden: Node2D = load("res://scripts/garden.gd").new()
	all.add_child(garden)
	garden.set_process(false)
	garden.snek.visible = false
	garden.fit(Vector2(size), Rect2(Vector2.ZERO, size))
	garden.scale = Vector2.ONE
	garden.position = Vector2.ZERO
	garden._ground.position = Vector2.ZERO
	garden._ground.size = size
	garden._scatter.scale = Vector2(garden.scale)

	var wide := size.x > 900
	var o := Vector2(500, 0) if wide else Vector2(60, 90)
	var props := [
		["decor/tree", Vector2(440, 105), 200], ["decor/house", Vector2(60, 95), 190],
		["decor/mush", Vector2(500, 330), 84], ["decor/fern", Vector2(20, 330), 96],
		["decor/mush", Vector2(-20, 240), 60],
	] if wide else [
		["decor/mush", Vector2(505, 215), 92], ["decor/fern", Vector2(-10, 215), 104],
		["decor/mush", Vector2(5, 345), 66], ["decor/fern", Vector2(520, 340), 92],
	]
	for p: Array in props:
		all.add_child(_sprite(p[0], o + p[1], p[2]))
	var k := Vector2(0, 40) if wide else Vector2(0, -10)
	var s := _pose([
		[o + k + Vector2(235, 215), Vector2(-10, 60)],
		[o + k + Vector2(330, 355), Vector2(80, 0)],
		[o + k + Vector2(400, 275), Vector2(-30, -60)],
		[o + k + Vector2(190, 350), Vector2(-90, 20)],
		[o + k + Vector2(60, 260), Vector2(10, -50)],
	], 42.0, "mint", "flower", Vector2(0.5, 0.3))
	all.add_child(s)
	var snacks := [["berry", Vector2(385, 190), 58, 0.2], ["cake", Vector2(85, 165), 62, -0.15],
		["mochi", Vector2(465, 400) if wide else Vector2(445, 160), 56, 0.1]]
	for n: Array in snacks:
		all.add_child(_sprite("snacks/" + n[0], o + k + n[1], n[2], n[3]))
	all.add_child(_sprite("icons/heart", o + k + Vector2(305, 95), 34, 0.3))
	all.add_child(_sprite("icons/heart", o + k + Vector2(165, 110), 24, -0.3))

	var title := Label.new()
	title.text = "Snek\nFeed" if wide else "Snek Feed"
	var font := LabelSettings.new()
	font.font = load("res://scripts/look.gd").bold
	font.font_size = 168 if wide else font_size
	font.font_color = Color.WHITE
	font.outline_size = 34
	font.outline_color = Color("6f4a72")
	font.line_spacing = -46.0
	font.shadow_color = Color(0.3, 0.2, 0.35, 0.28)
	font.shadow_offset = Vector2(0, 7)
	font.shadow_size = 34
	title.label_settings = font
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	all.add_child(title)
	title.reset_size()
	title.position = Vector2(size) * title_at - title.size * 0.5
	await _save(v, STORE + file, size, true)
