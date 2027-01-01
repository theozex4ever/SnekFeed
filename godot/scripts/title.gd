extends Node2D
## Keep the garden (and its offline credit) untouched until the player enters.

var _snek := Snek.new()
var _pose := PackedVector2Array()
var _berry: Sprite2D
var _hearts := Node2D.new()
var _heart: Sprite2D
var _logo := Node2D.new()
var _start: Button
var _sound: Button
var _time := 0.0
var _joy := 0.0
var _left := Node2D.new()
var _right := Node2D.new()
var _bunny: Sprite2D
var _frog: Sprite2D
var _meadow := Sprite2D.new()
var _foreground := Node2D.new()


func _ready() -> void:
	Prefs.load_all()
	Look.fonts()
	# Phone browsers count physical pixels, three or so to a point.
	var density := maxf(1.0, DisplayServer.screen_get_scale())
	Look.compact = OS.has_feature("mobile") or minf(get_window().size.x, get_window().size.y) / density < 560
	_build_meadow()
	_build_snek()
	_build_menu()
	get_viewport().size_changed.connect(_fit)
	_fit()
	_animate(0.0)


func _build_meadow() -> void:
	_meadow.texture = preload("res://art/ground/meadow.svg")
	add_child(_meadow)
	add_child(_left)
	add_child(_right)
	add_child(_foreground)
	_prop(_left, "decor/house", Vector2(65, -4), 218)
	_prop(_left, "decor/mush", Vector2(-12, 132), 76)
	_bunny = _visitor("bunny", 110)
	_prop(_right, "decor/tree", Vector2(-52, -36), 286)
	_prop(_right, "decor/mush", Vector2(10, 132), 95)
	_frog = _visitor("frog", 92)
	for side in [_left, _right]:
		var dir := 1 if side == _left else -1
		var corner := Node2D.new()
		_foreground.add_child(corner)
		_prop(corner, "decor/fern", Vector2(-44 * dir, 0), 230)
		_prop(corner, "ground/flower_white", Vector2(60 * dir, -8), 54)
		_prop(corner, "ground/flower_pink", Vector2(110 * dir, 17), 38)
		_prop(side, "ground/tuft", Vector2(190 * dir, 212), 55)
		_prop(side, "ground/flower_white", Vector2(195 * dir, 165), 30)
		_prop(side, "ground/tuft", Vector2(197 * dir, 51), 34)


func _visitor(art: String, width: float) -> Sprite2D:
	var visitor := _prop(self, "critters/" + art, Vector2.ZERO, width)
	# Match the garden visitors, with the shadow following the feet on resize.
	var size := visitor.texture.get_width()
	var shade := _prop(visitor, "fx/glow", Vector2(0, size * 0.4), size * 1.1)
	shade.scale.y *= 0.25
	shade.modulate = Color(0.2, 0.32, 0.3, 0.45)
	shade.show_behind_parent = true
	return visitor


func _build_snek() -> void:
	add_child(_snek)
	_snek.radius = 48.0
	_snek.toy = Vector2.ZERO
	var curve := Curve2D.new()
	curve.add_point(Vector2(-32, 36), Vector2.ZERO, Vector2(-8, 94))
	curve.add_point(Vector2(98, 149), Vector2(-92, 0), Vector2(100, 0))
	curve.add_point(Vector2(180, 39), Vector2(54, 66), Vector2(-60, -74))
	curve.add_point(Vector2(-32, 106), Vector2(108, -54), Vector2(-103, 52))
	curve.add_point(Vector2(-238, 96), Vector2(46, 40))
	for i in 49:
		_pose.append(curve.sample_baked(curve.get_baked_length() * i / 48.0))
	_berry = _prop(self, "snacks/berry", Vector2(100, -84), 84)
	_berry.rotation = 0.24
	add_child(_hearts)
	_heart = _prop(_hearts, "icons/heart", Vector2(-172, -50), 50)
	_heart.rotation = -0.32
	_prop(_hearts, "icons/heart", Vector2(-205, -8), 27)


func _build_menu() -> void:
	add_child(_logo)
	_word("Snek", Color("fffaf0"))
	_word("Feed", Color("ffe285"))
	_start = Look.button("Continue" if FileAccess.file_exists(SaveStore.PATH) else "Meet Snek", Color("ffacb8"), _enter)
	_start.add_theme_font_size_override("font_size", 38)
	_start.size = Vector2(310, 88)
	Look.paint(_start, Color("ffacb8"), 44)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := _start.get_theme_stylebox(state) as StyleBoxFlat
		box.set_border_width_all(5)
		box.border_color = Color("70425c")
		box.shadow_color = Color("70425c")
		box.shadow_offset.y = 6
		box.shadow_size = 1
	add_child(_start)
	_sound = Look.round_button("icons/mute" if Sfx.muted else "icons/sound", _mute, "Toggle sound")
	add_child(_sound)


func _prop(parent: Node, art: String, at: Vector2, width: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://art/%s.svg" % art)
	sprite.scale = Vector2.ONE * width / sprite.texture.get_width()
	sprite.position = at
	parent.add_child(sprite)
	return sprite


func _word(word: String, color: Color) -> void:
	var label := Look.label(word, "huge", color, true)
	label.add_theme_font_size_override("font_size", 146)
	label.add_theme_color_override("font_outline_color", Color("674262"))
	label.add_theme_constant_override("outline_size", 26)
	label.add_theme_color_override("font_shadow_color", Color("674262"))
	label.add_theme_constant_override("shadow_outline_size", 26)
	label.add_theme_constant_override("shadow_offset_y", 8)
	_logo.add_child(label)
	label.reset_size()
	label.pivot_offset = label.size * 0.5


func _fit() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0 or view.y <= 0:
		return
	position = view * 0.5
	var tall := view.y > view.x * 1.2
	scale = Vector2.ONE * minf(view.x / (600.0 if tall else 780.0), view.y / (960.0 if tall else 720.0))
	var half := position / scale
	var edge := minf(half.x - 76, 570)
	_left.position = Vector2(-edge, 0)
	_right.position = Vector2(edge, 0)
	_left.scale = Vector2.ONE * clampf((edge - 220) / 280, 0.5, 1.0)
	_right.scale = _left.scale
	for i in 2:
		var corner: Node2D = _foreground.get_child(i)
		corner.scale = Vector2.ONE * (0.75 if tall else _left.scale.x)
		corner.position = Vector2((i * 2 - 1) * edge, half.y - 64 * corner.scale.y)
	var inset := clampf(510 - edge, 0, 165)
	_bunny.position = Vector2(-edge + 65 - inset * 0.33, 145 + inset * 0.56)
	_frog.position = Vector2(edge - 96 + inset * 0.48, 155 + inset * 0.56)
	_bunny.scale = Vector2.ONE * (92 if tall else 110) / _bunny.texture.get_width()
	if tall:
		_left.position.y = -85
		_right.position.y = -85
		_bunny.position = Vector2(-half.x + 74, 276)
		_frog.position = Vector2(half.x - 74, 286)
	# The lawn begins about 6% below the middle of the meadow. Keep it
	# under the cottage even when portrait mode lifts the scenery.
	var lift := maxf(0, (half.y * 0.06 - _left.position.y) / 0.94)
	_meadow.position.y = -lift
	_meadow.scale = Vector2(maxf(half.x, half.y * 1.12) / 900, (half.y + lift) / 450)
	_hearts.position.y = 58 if tall else 0
	_logo.position.y = -minf(half.y * 0.6, 355) if tall else -223.0
	_logo.scale = Vector2.ONE * (0.95 if tall else minf(1.0, half.x / 445))
	for i in 2:
		var word: Label = _logo.get_child(i)
		var sign_x := i * 2 - 1
		word.rotation = sign_x * 0.045
		word.position = -word.pivot_offset + (Vector2(0, sign_x * 68) if tall else Vector2(sign_x * 177, 0))
	_start.position = Vector2(-155, 302 if tall else 226)
	var margin := Vector2(24, 24)
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		if safe.has_area():
			var px := Vector2(get_window().size)
			margin += Vector2(maxf(0, px.x - safe.end.x), maxf(0, safe.position.y)) * view.x / px.x / scale.x
	_sound.position = Vector2(half.x - margin.x - _sound.size.x, -half.y + margin.y)


func _process(delta: float) -> void:
	if not Prefs.calm:
		_animate(delta)
	elif _joy > 0:
		_joy = maxf(0, _joy - delta)
		if _joy == 0:
			_animate(0.0)


func _animate(delta: float) -> void:
	_time += delta
	_joy = maxf(0, _joy - delta)
	_berry.position.y = -84 + 7 * sin(_time * 2.5)
	_heart.position.y = -50 + 6 * cos(_time * 2.8)
	_snek.close_up_pose(_pose, _berry.position, _joy > 0, delta)


func _mute() -> void:
	Sfx.muted = not Sfx.muted
	_sound.get_node("Icon").texture = load("res://art/icons/%s.svg" % ("mute" if Sfx.muted else "sound"))


func _enter() -> void:
	Sfx.play("greet")
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_enter()
	elif event.is_action_pressed("ui_cancel") and not OS.has_feature("web"):
		get_tree().quit()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _snek.face().distance_to(to_local(event.position)) < _snek.head_radius():
			_joy = 0.7
			_animate(0.0)
			Sfx.play("pet")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		get_tree().quit()
