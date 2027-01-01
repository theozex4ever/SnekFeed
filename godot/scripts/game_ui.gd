class_name GameUI
extends CanvasLayer
## HUD, shop, wardrobe, journal, settings, toasts and the welcome-back card.
##
## The interface never changes the game itself: presses leave as `action(kind, key, count)`
## and Game answers. It is rebuilt whenever the screen changes shape or size class.

signal action(kind: String, key: String, count: int)
signal import_requested(text: String)
signal reset_requested

const DOCK := [
	["snack", "Feed", "snacks/berry"], ["decor", "Home", "decor/house"],
	["play", "Play", "icons/ball"], ["care", "Care", "icons/bath"], ["shed", "Style", "hats/bow"],
]
const TITLES := {snack = "Pantry", decor = "Home", play = "Playtime", care = "Care", shed = "Wardrobe", menu = "Menu", stats = "My Snek", daily = "Daily Wishes"}
const PERSONALITY := {
	cuddly = ["Cuddly", "icons/heart", "I like to come back for another pet."],
	foodie = ["Foodie", "snacks/berry", "I daydream about my favorite snack."],
	curious = ["Curious", "critters/bunny", "I like to sniff around and meet visitors."],
	playful = ["Playful", "icons/ball", "Sometimes I try to catch my own tail!"],
	mischievous = ["Mischievous", "icons/sparkle", "I dash off and stick my tongue out!"],
	sleepyhead = ["Sleepyhead", "icons/bath", "I love a bath and a cozy nap."],
}
const CONFIRM_SECONDS := 3.0
const ACCENTS := {snack = Color("ffc4b9"), decor = Color("b3e6bb"), play = Color("ffda85"), care = Color("a6e4eb"), shed = Color("dbbff5")}
const TASTY_FACE := "res://art/toasty.png"  ## put a picture here to replace Snek in the Tasty! joke

var visitor_present := false
var tab := "snack"
var bulk := 1
var portrait := false
var backup_text := ""  ## filled by Game when the settings card asks for it
var free_rect := Rect2()  ## the part of the screen the garden may use, after build()
var panel_rect := Rect2()  ## the shop panel, where arranged pieces can be put away

var _root := Control.new()
var _view := Vector2(1280, 720)
var _safe := Vector4.ZERO  # left, top, right, bottom insets
var _st: GameState
var _feeding: Feeding

var _hearts: Label
var _heart_icon: TextureRect
var _rate: Label
var _level: Label
var _level_disc: Control
var _xp: ProgressBar
var _xp_text: Label
var _tummy: ProgressBar
var _mood: ProgressBar
var _mute: Button
var _hud: Control
var _dock: Control
var _shade: Control
var _title_label: Label
var _portrait_icon: SkinPreview
var _balance: Label
var _shop_wallet: PanelContainer
var _footer: PanelContainer
var _style_tabs: HBoxContainer
var _style_page := 0
var _style_pages: Array[Control] = []
var _navigation: HBoxContainer
var _context: Label
var _cleanliness: Label
var _snack_space: ProgressBar
var _play_note: Label
var _cleanup: Button
var _tummy_label: Label
var _activity_hint := ""
var _details: Control
var _arrange_bar: Control
var _basket: Button
var _done: Button
var _game_hint: Label
var _guide: Control
var _arrange_button: Button
var _sheet_rect: Rect2
var _swipe_start := Vector2.INF
var _activity := ""
var sheet_open := false
var _bubble_button: Button
var _bath_button: Button
var _mood_label: Label
var _mood_meter: ProgressBar
var _snack_bulk := 1
var _dots := {}
var _name_label: Label
var _more: Label
var _bulk_line: Control
var _panel: PanelContainer
var _arranging := false
var _basket_note: Label
var _basket_offered := false
var _arrange_hint := false
var _size_note: Label
var _size_bar: ProgressBar
var _scroll: ScrollContainer
var _list: VBoxContainer
var _rows: Array[ShopRow] = []
var _shed_button: Button
var _shed_scales: Label
var _goals: Array[Array] = []  ## [label, reward row] for everything still to earn
var _shed_confirm := 0.0
var _toast_queue: Array[Dictionary] = []
var _toast: PanelContainer
var _tasty: Control
var _hint: PanelContainer
var _hint_text: Label
var _hint_icon: TextureRect
var _hint_message := ""
var _hint_left := 0.0
var _frenzy: PanelContainer
var _frenzy_bar: ProgressBar
var _wand: Button
var _score: PanelContainer
var _score_icon: TextureRect
var _score_text: Label
var _play_bar: ProgressBar
var _play_tip: PanelContainer
var _tip_icon: TextureRect
var _tip_text: Label
var _modal: Control
var _modal_kind := ""
var _welcome := Vector2.ZERO  # seconds away, hearts earned
var _journal_tab := "snacks"
var _shown_hearts := 0.0
var _tick := 0.0


func _init() -> void:
	layer = 5
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)


func bind(st: GameState, feeding: Feeding) -> void:
	_st = st
	_hint_message = ""
	_feeding = feeding
	_shown_hearts = st.hearts


# --- building ----------------------------------------------------------------------------


func build(view: Vector2, safe: Vector4, compact: bool) -> void:
	_view = view
	_safe = safe
	portrait = view.y > view.x * 1.05
	Look.compact = compact
	_root.theme = Look.theme()
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()
	_toast = null
	_tasty = null
	_modal = null
	var m := 10.0 if compact else 14.0
	var left := safe.x + m
	var top := safe.y + m
	var right := view.x - safe.z - m
	var bottom := view.y - safe.w - m
	var width := right - left
	var height := bottom - top
	var top_h := 82.0 if compact else 68.0
	var dock_h := 112.0 if compact else 98.0
	var dock_w := minf(width, 610.0)
	var dock_x := left + (width - dock_w) * 0.5
	free_rect = Rect2(left, top + top_h, width, height - top_h - dock_h - 6)
	_hud = _build_hud()
	_root.add_child(_hud)
	_place(_hud, Rect2(left, top, width, top_h))
	_dock = _build_dock()
	_root.add_child(_dock)
	_place(_dock, Rect2(dock_x, bottom - dock_h, dock_w, dock_h))
	_arrange_bar = Look.hbox(12)
	_basket = Look.button("Basket", Look.paper, _show_basket)
	_basket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arrange_bar.add_child(_basket)
	_arrange_bar.add_child(Look.button("Done", Data.MINT, func() -> void: action.emit("arrange", "", 0)))
	_root.add_child(_arrange_bar)
	_place(_arrange_bar, Rect2(dock_x, bottom - top_h, dock_w, top_h))
	_done = Look.button("Done", Look.paper, func() -> void: action.emit("finish", "", 1))
	_root.add_child(_done)
	_place(_done, Rect2(right - 104, top, 104, top_h))
	_game_hint = Look.label(_activity_hint, "body", Look.ink, true)
	_guide = Look.card(Look.paper, 22, 12)
	_guide.add_child(_game_hint)
	_root.add_child(_guide)
	_guide.position = Vector2(left, top)
	_shade = ColorRect.new()
	(_shade as ColorRect).color = Color(0.14, 0.09, 0.23, 0.46 if Prefs.dark else 0.23)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_shade.accept_event()
			close_sheet())
	_root.add_child(_shade)
	_root.add_child(_build_panel())
	if portrait:
		var h := minf(height, maxf(560.0, height - top_h - 16))
		_sheet_rect = Rect2(left, bottom - h, width, h)
	else:
		var w := minf(width, clampf(width * 0.53, 512.0, 690.0))
		_sheet_rect = Rect2(right - w, top, w, height)
	_place(_panel, _sheet_rect)
	_build_overlays()
	_fill_list()
	_update_controls()
	if _modal_kind != "":
		_open(_modal_kind)
	refresh(true)


func _update_controls() -> void:
	var playing := _activity != ""
	_hud.visible = not playing and not _arranging and not sheet_open
	_done.visible = playing
	_guide.visible = _activity == "bath"
	_score.visible = _activity in ["bubbles", "trail"]
	_play_tip.visible = _score.visible
	_dock.visible = not playing and not _arranging and not sheet_open
	_arrange_bar.visible = _arranging and not sheet_open
	if sheet_open and not _panel.visible and not Prefs.calm:
		var slide := Vector2(0, 48) if portrait else Vector2(48, 0)
		_panel.position = _sheet_rect.position + slide
		_panel.create_tween().tween_property(_panel, "position", _sheet_rect.position, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_panel.visible = sheet_open
	_shade.visible = sheet_open
	panel_rect = _arrange_bar.get_rect() if _arrange_bar.visible else _sheet_rect
	_wand.visible = _dock.visible and _st.best_level >= Data.BUBBLE_UNLOCK


func show_activity(kind: String, hint := "") -> void:
	_activity = kind
	_activity_hint = hint
	_game_hint.text = hint
	_guide.reset_size()
	close_sheet()


func close_sheet() -> void:
	sheet_open = false
	_swipe_start = Vector2.INF
	_shed_confirm = 0.0
	_update_controls()


func _show_basket() -> void:
	sheet_open = true
	_update_controls()


func _swipe(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_swipe_start = e.position
		elif _swipe_start.is_finite():
			var delta: Vector2 = e.position - _swipe_start
			if (delta.y if portrait else delta.x) > 45.0:
				close_sheet()
			_swipe_start = Vector2.INF


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


func _build_hud() -> Control:
	var hud := Look.hbox(6)
	var profile := Look.button("", Look.paper, _pick_tab.bind("stats"))
	profile.accessibility_name = "Level, mood and growth"
	profile.custom_minimum_size.x = 182 if Look.compact else 164
	Look.paint(profile, Look.paper, 45, 0)
	_level_disc = profile
	hud.add_child(profile)
	var summary := Look.hbox(2)
	profile.add_child(summary)
	summary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	summary.offset_left = 4
	summary.offset_right = -22
	_portrait_icon = SkinPreview.new()
	_portrait_icon.custom_minimum_size.x = 78 if Look.compact else 66
	summary.add_child(_portrait_icon)
	var info := Look.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary.add_child(info)
	_level = Look.label("", "body", Look.ink, true)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(_level)
	_mood_meter = Look.bar(Color("f57890"), 10)
	_mood_meter.accessibility_name = "Mood"
	info.add_child(_mood_meter)
	hud.add_child(Look.spacer())

	var wallet := Look.button("", Look.paper, _pick_tab.bind("stats"))
	wallet.accessibility_name = "Hearts and income"
	wallet.custom_minimum_size.x = 154 if Look.compact else 134
	Look.paint(wallet, Look.paper, 45, 0)
	hud.add_child(wallet)
	var money := Look.hbox(6)
	_heart_icon = Look.icon("icons/heart", 43 if Look.compact else 38)
	money.add_child(_heart_icon)
	_hearts = Look.label("0", "title", Look.ink, true)
	_hearts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rate = Look.label("", "body", Look.soft)
	money.add_child(_hearts)
	wallet.add_child(money)
	money.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	money.alignment = BoxContainer.ALIGNMENT_CENTER
	# Keep the entire garden available for the bowl and player-arranged furniture.
	_wand = Look.round_button("icons/bubbles", func() -> void: action.emit("bubbles", "", 1), "Bubble time")
	Look.paint(_wand, Look.paper, 36, 0)
	var icon: TextureRect = _wand.get_node("Icon")
	icon.position = _wand.custom_minimum_size * 0.10
	icon.size = _wand.custom_minimum_size * 0.80
	hud.add_child(_wand)
	hud.add_child(Look.round_button("icons/gear", _pick_tab.bind("menu"), "Menu"))
	_details = Look.vbox(18)
	_name_label = Look.label("Snek", "big", Look.ink, true)
	_name_label.clip_text = true
	_details.add_child(_name_label)
	_details.add_child(_rate)
	_xp_text = Look.label("", "body", Look.ink, true)
	_xp = Look.bar(Color("aa83ea"), 20)
	_tummy_label = Look.label("", "body", Look.ink, true)
	_tummy = Look.bar(Color("f4a56f"), 20)
	_mood_label = Look.label("", "body", Look.ink, true)
	_mood = Look.bar(Data.PINK_DEEP, 20)
	for pair: Array in [[_xp_text, _xp], [_tummy_label, _tummy], [_mood_label, _mood]]:
		var group := Look.vbox(7)
		group.add_child(pair[0])
		group.add_child(pair[1])
		_details.add_child(group)
	_mute = Look.round_button("icons/sound", func() -> void: action.emit("mute", "", 1), "Mute sounds and music")
	return hud


func _build_dock() -> Control:
	_dots.clear()
	var dock := Look.card(Look.paper, 42, 6, 8)
	dock.add_child(_tab_line(false))
	return dock


func _tab_line(inside: bool) -> HBoxContainer:
	var line := Look.hbox(2)
	for item: Array in DOCK:
		var b := Look.button(item[1], Look.paper, _pick_tab.bind(item[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = load("res://art/%s.svg" % item[2])
		if item[0] == "shed":
			# The hat texture reserves room for the face beneath it.
			var bow := AtlasTexture.new()
			bow.atlas = b.icon
			bow.region = Rect2(132, 96, 148, 148)
			b.icon = bow
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", Look.size("small"))
		b.custom_minimum_size.y = 94 if Look.compact else 80
		Look.paint(b, Look.paper, 32, 2)
		line.add_child(b)
		if inside:
			continue
		var dot := Look.card(Data.PINK_DEEP, 7, 0, 0)
		dot.custom_minimum_size = Vector2(13, 13)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.position += Vector2(-18, 3)
		_dots[item[0]] = dot
	return line


func _build_panel() -> Control:
	var panel := Look.card(Look.sheet, 40, 14, 10)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = panel
	_basket_offered = false
	var all := Look.vbox(10)
	panel.add_child(all)
	var header := Look.hbox(10)
	_title_label = Look.label("", "huge", Look.ink, true)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_title_label.gui_input.connect(_swipe)
	header.add_child(_title_label)
	_shop_wallet = Look.card(Look.paper, 30, 9, 0)
	_shop_wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var money := Look.hbox(6)
	money.add_child(Look.icon("icons/heart", 32))
	_balance = Look.label("", "body", Look.ink, true)
	money.add_child(_balance)
	_shop_wallet.add_child(money)
	header.add_child(_shop_wallet)
	header.add_child(_mute)
	header.add_child(Look.round_button("icons/close", close_sheet, "Close"))
	all.add_child(header)
	_context = Look.label("", "body", Look.soft, true)
	_context.clip_text = true
	all.add_child(_context)
	_snack_space = Look.bar(Color("ee9160"), 12)
	all.add_child(_snack_space)
	_style_tabs = Look.hbox(6)
	for title: String in ["Skins", "Hats", "Shed"]:
		var b := Look.button(title, Look.paper, _select_style.bind(_style_tabs.get_child_count()))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_tabs.add_child(b)
	all.add_child(_style_tabs)

	var bulk_line := Look.hbox(6)
	bulk_line.add_child(Look.label("Buy", "body", Look.ink, true))
	for index in 3:
		var b := Look.button("", Data.MINT, func() -> void:
			var amount := _batch_size(index)
			if tab == "snack":
				_snack_bulk = amount
			else:
				bulk = amount
			Sfx.play("tap")
			_paint_bulk()
			refresh(true))
		b.set_meta("batch", index)
		b.custom_minimum_size = Vector2(70, 66 if Look.compact else 50)
		b.add_theme_font_size_override("font_size", Look.size("small"))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bulk_line.add_child(b)

	_arrange_button = Look.button("Arrange", Data.LILAC, func() -> void: action.emit("arrange", "", 1))
	_arrange_button.custom_minimum_size = Vector2(0, 66 if Look.compact else 50)
	_arrange_button.add_theme_font_size_override("font_size", Look.size("small"))
	_arrange_button.icon = load("res://art/icons/move.svg")
	_arrange_button.expand_icon = true
	_arrange_button.custom_minimum_size.x = 139 if Look.compact else 130
	_arrange_button.tooltip_text = "Move your home items around"
	Look.paint(_arrange_button, ACCENTS.decor, 30, 6)
	bulk_line.add_child(_arrange_button)
	all.add_child(bulk_line)
	_bulk_line = bulk_line

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.scroll_deadzone = 12
	all.add_child(_scroll)
	_list = Look.vbox(14)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)
	_navigation = _tab_line(true)
	_footer = Look.card(Look.paper, 34, 4, 0)
	_footer.add_child(_navigation)
	all.add_child(_footer)
	# Keep the live needs bars in the tree when a different page owns the scroll area.
	all.add_child(_details)
	_details.hide()
	return panel


func _build_overlays() -> void:
	_hint = Look.card(Look.paper, 24, 10, 4)
	_hint.draw.connect(func() -> void:
		_hint.draw_colored_polygon(PackedVector2Array([Vector2(26, 5), Vector2(24, -10), Vector2(46, 5)]), Look.paper))
	var message := Look.hbox()
	_hint_icon = Look.icon("icons/heart", 32)
	message.add_child(_hint_icon)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_text = Look.label("", "small", Look.ink, true)
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text.custom_minimum_size.x = minf(342, free_rect.size.x - 72)
	_hint_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_child(_hint_text)
	_hint.add_child(message)
	_hint.visible = false
	_root.add_child(_hint)

	_frenzy = Look.card(Look.paper, 16, 8, 4)
	_frenzy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Look.hbox(10)
	line.add_child(Look.label("Hearts x%d" % int(Data.FRENZY_MULT), "body", Look.rose, true))
	_frenzy_bar = Look.bar(Color8(250, 196, 82), 14)
	_frenzy_bar.custom_minimum_size.x = 150
	line.add_child(_frenzy_bar)
	_frenzy.add_child(line)
	_mood_meter.value = _mood.value
	_frenzy.visible = false
	_root.add_child(_frenzy)
	_build_play_hud()


func _build_play_hud() -> void:
	_score = Look.card(Look.paper, 30, 10, 4)
	_root.add_child(_score)
	var line := Look.hbox(10)
	_score.add_child(line)
	_score_icon = Look.icon("icons/bubbles", 54 if Look.compact else 46)
	line.add_child(_score_icon)
	var progress := Look.vbox(5)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(progress)
	_score_text = Look.label("", "body", Look.ink, true)
	progress.add_child(_score_text)
	_play_bar = Look.bar(Color("ed819a"), 10)
	progress.add_child(_play_bar)
	_place(_score, Rect2(_hud.position, Vector2(minf(320, free_rect.size.x - 122), _hud.size.y)))

	_play_tip = Look.card(Look.paper, 34, 12, 5)
	_play_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_play_tip)
	var hint := Look.hbox(10)
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_tip_icon = Look.icon("play/wand", 60 if Look.compact else 50)
	hint.add_child(_tip_icon)
	_tip_text = Look.label("", "body", Look.ink, true)
	_tip_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_child(_tip_text)
	_play_tip.add_child(hint)


func play_progress(show: Bubbles, trail: FireflyTrail) -> void:
	if not _score.visible:
		return
	if trail.active:
		_score_icon.texture = load("res://art/icons/firefly.svg")
		_score_text.text = "Flowers  %d / %d" % [trail.blooms, FireflyTrail.FLOWERS]
		_play_bar.value = float(trail.blooms) / FireflyTrail.FLOWERS
		_tip_icon.texture = FireflyTrail.BLOOM if trail.blooms == FireflyTrail.FLOWERS else FireflyTrail.BUD
		if trail.drawing:
			_tip_text.text = "Lift to send Snek along"
		elif trail.visited < trail.points.size():
			_tip_text.text = "Lighting the trail   %d / %d" % [trail.visited, trail.points.size()]
		elif trail.blooms == FireflyTrail.FLOWERS:
			_tip_text.text = "All in bloom! Draw again"
		else:
			_tip_text.text = "Draw a trail through the buds"
	else:
		_score_icon.texture = load("res://art/icons/bubbles.svg")
		_score_text.text = "1 pop" if show.count == 1 else "%d pops" % show.count
		if show.combo >= 3:
			_score_text.text += "   ·   %d in a row" % show.combo
		_play_bar.value = float(show.count) / Data.BUBBLE_FULL
		_tip_icon.texture = Bubbles.WAND
		_tip_text.text = "Swipe to blow  ·  Tap to pop"
		if not show.blowing():
			_tip_text.text = "Pop the last bubbles!"
		elif show.count >= Data.BUBBLE_FULL:
			_tip_text.text = "Full bonus! Keep popping"
		elif show.count >= 6:
			_tip_text.text = "%d more for the full bonus" % (Data.BUBBLE_FULL - show.count)
	_play_tip.reset_size()
	_play_tip.position = Vector2(free_rect.get_center().x - _play_tip.size.x * 0.5, _dock.get_rect().get_center().y - _play_tip.size.y * 0.5)


func show_bubbles(unlocked: bool, show: Bubbles, rest: float) -> void:
	if show.running and _activity != "bubbles":
		show_activity("bubbles")
	elif not show.running and _activity == "bubbles":
		show_activity("")
	_wand.visible = unlocked and _dock.visible
	if _bubble_button:
		_bubble_button.disabled = not unlocked or rest > 0.0
		_play_note.text = "Blow bubbles and pop a tune" if unlocked else "Unlocks at level %d" % Data.BUBBLE_UNLOCK
		if rest > 0.0:
			_play_note.text = "Wand refills in %ds" % ceili(rest)
	_wand.disabled = rest > 0.0
	# The bubbles slowly come back into view. No countdown: there is nothing to hurry for.
	(_wand.get_node("Icon") as TextureRect).modulate.a = 1.0 if rest <= 0.0 else 0.15 + 0.4 * (1.0 - rest / Data.BUBBLE_REST)
	_wand.tooltip_text = "Bubble time" if rest <= 0.0 else "The bubble wand is refilling"
	_wand.accessibility_name = _wand.tooltip_text


func _pick_tab(key: String) -> void:
	if _arranging:
		action.emit("arrange", "", 0)
	tab = key
	sheet_open = true
	_update_controls()
	_shed_confirm = 0.0
	Sfx.play("tap")
	_fill_list()
	_scroll.scroll_vertical = 0
	refresh(true)


func _batch_size(index: int) -> int:
	# Ten snacks would always exceed the limit of eight on the floor.
	return [1, 5 if tab == "snack" else 10, 0][index]


func _paint_bulk() -> void:
	var selected := _snack_bulk if tab == "snack" else bulk
	for b in _bulk_line.get_children():
		if b.has_meta("batch"):
			var amount := _batch_size(b.get_meta("batch"))
			b.text = "Max" if amount == 0 else "x%d" % amount
			Look.paint(b, Color("59405a") if amount == selected else Look.paper, 30, 4)


func refresh_daily() -> void:
	if _modal_kind == "journal" and _journal_tab == "critters":
		open_journal("critters")
	if sheet_open and tab in ["stats", "menu", "daily"]:
		rebuild_list()


func _daily_link() -> void:
	var status := "Gift earned" if _st.daily_hearts > 0 else "%d / %d" % [_st.daily_done(), Data.DAILY_NEEDED]
	var b := Look.button("Daily Wishes    ·    " + status, Look.tint(Data.BUTTER), _pick_tab.bind("daily"))
	b.icon = preload("res://art/icons/star.svg")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 36)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(b)


func _fill_daily() -> void:
	var short := _sheet_rect.size.y < 600
	var summary := Look.hbox(12)
	summary.add_child(Look.icon("fx/gift", 34 if short else 54))
	var message := "Choose any two for a gift of hearts."
	if _st.daily_hearts > 0:
		message = "You earned %s hearts today!" % Num.short(_st.daily_hearts)
	var label := Look.wrapped(message, "body", Look.ink)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary.add_child(label)
	_list.add_child(summary)
	for key in _st.daily_wishes():
		var row := Data.find(Data.DAILY_WISHES, key)
		var count: int = _st.daily_progress[key]
		var done: bool = count >= row.goal
		var card := Look.card(Look.tint(Data.MINT) if done else Look.paper, 24, 3 if short else 14, 0)
		var line := Look.hbox(12)
		card.add_child(line)
		line.add_child(Look.icon(row.art, 46 if short else 52))
		var words := Look.vbox(6)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_child(Look.wrapped(row.text, "small" if short else "body", Look.ink))
		var progress := Look.bar(Data.MINT_DEEP, 10)
		progress.value = float(count) / row.goal
		progress.accessibility_name = "%d of %d" % [count, row.goal]
		words.add_child(progress)
		line.add_child(words)
		if done:
			line.add_child(Look.icon("icons/star", 40))
		else:
			var b := Look.button("%d/%d   ›" % [count, row.goal], Look.tint(Data.BUTTER), _visit_wish.bind(row.action))
			b.accessibility_name = "%s, %d of %d" % [row.text, count, row.goal]
			b.custom_minimum_size.x = 110 if Look.compact else 94
			if short:
				b.custom_minimum_size.y = 66
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			line.add_child(b)
		_list.add_child(card)
	var moon := Data.find(Data.HATS, "moon")
	var note := "Grant two wishes on %d days. Skipping a day is fine." % moon.goal
	var title := "%s  ·  %d/%d days" % [moon.name, mini(_st.wish_days, moon.goal), moon.goal]
	if _st.hats.moon > 0:
		title = "Moon Pillow unlocked"
		note = "Try it on in Style. New wishes arrive tomorrow."
	var preview := SkinPreview.new()
	preview.skin = Data.find(Data.SKINS, _st.skin)
	preview.hat = "moon"
	preview.custom_minimum_size = Vector2(90, 90)
	_list.add_child(_entry("", title, note, true, preview).get_parent())


func _visit_wish(kind: String) -> void:
	match kind:
		"pet": close_sheet()
		"snack": _pick_tab("snack")
		"bubbles" when _wand.disabled: _pick_tab("play")
		_: action.emit(kind, "", 1)


func _personality() -> void:
	_list.add_child(Look.label("Personality", "title", Look.ink, true))
	var traits := _st.personality()
	if traits.is_empty():
		_list.add_child(_entry("icons/heart", "Getting to know you", "My personality grows as we spend time together.", true).get_parent())
		return
	for kind in traits:
		var row: Array = PERSONALITY[kind]
		var note: String = row[2]
		var art: String = row[1]
		if kind == "foodie":
			var favorite := _st.favorite_snack()
			if favorite != "":
				art = "snacks/" + favorite
				note = "My favorite snack is %s!" % Data.snack(favorite).name
		_list.add_child(_entry(art, row[0], note, true).get_parent())


## A landscape illustration with live instructions and a large tap target.
func _activity_card(title: String, art: String, color: Color, note: String, press: Callable, scene := "") -> Button:
	var b := Look.button("", Look.tint(color), press)
	b.accessibility_name = title
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size.y = 176 if Look.compact else 148
	var foreground := Look.ink
	if scene != "":
		b.custom_minimum_size.y = clampf((_sheet_rect.size.y - 290) / 2, 218, 320) if portrait else 176
		foreground = Color("fff5cf") if scene == "moonlight" else Color("34375e")
		Look.paint(b, Color.TRANSPARENT, 32, 0)
		var landscape := Look.icon("menus/" + scene, 0)
		landscape.stretch_mode = TextureRect.STRETCH_SCALE
		b.add_child(landscape)
		landscape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		Look.paint(b, Look.tint(color), 32, 0)
	var line := Look.hbox(8)
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	line.offset_left = 26
	var words := Look.vbox(5)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Look.label(title, "big", foreground, true))
	var detail := Look.wrapped(note, "small", foreground)
	detail.name = "Detail"
	words.add_child(detail)
	line.add_child(words)
	var image := Look.icon(art, 158 if scene != "" and portrait else 124)
	line.add_child(image)
	_list.add_child(b)
	return b


func _menu_tile(grid: GridContainer, title: String, art: String, note: String, accent: Color, press: Callable) -> void:
	var b := Look.button("", Look.tint(accent), press)
	Look.paint(b, Look.tint(accent), 32, 0)
	b.accessibility_name = title
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = clampf((_sheet_rect.size.y - 270) / 2, 194, 290)
	var content := Look.vbox(6)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	content.add_child(Look.icon(art, 110 if portrait else 78))
	var heading := Look.label(title, "title", Look.ink, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	var l := Look.wrapped(note, "small", Look.ink)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(l)
	grid.add_child(b)


func _toggle_dark() -> void:
	Prefs.dark = not Prefs.dark
	Prefs.save_all()
	build(_view, _safe, Look.compact)


func _fill_list() -> void:
	if _details.visible:
		_details.reparent(_panel.get_child(0), false)
	_details.hide()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	_shed_button = null
	_goals.clear()
	_more = null
	_basket_note = null
	_size_bar = null
	_bubble_button = null
	_bath_button = null
	_cleanup = null
	_style_pages.clear()
	_style_tabs.visible = tab == "shed"
	_title_label.text = "Basket" if _arranging else TITLES[tab]
	_footer.visible = not _arranging
	_shop_wallet.visible = tab in ["snack", "decor", "care"] and not _arranging
	for i in DOCK.size():
		var key: String = DOCK[i][0]
		var b: Button = _navigation.get_child(i)
		Look.paint(b, ACCENTS[key] if key == tab else Look.paper, 30, 2)
	_mute.visible = tab == "menu"
	_bulk_line.visible = tab in ["decor", "snack"] and not _arranging
	_arrange_button.visible = tab == "decor"
	_context.visible = _bulk_line.visible or tab in ["play", "care"]
	_snack_space.visible = tab == "snack"
	_paint_bulk()
	if tab in ["menu", "stats"] and _st.daily_day > 0:
		_daily_link()
	match tab:
		"daily":
			_fill_daily()
			return
		"stats":
			var card := Look.card(Look.paper, 24, 22)
			_list.add_child(card)
			_details.reparent(card, false)
			_details.show()
			_personality()
			_activity_card("Care", "icons/bath", ACCENTS.care, "Baths and upgrades", _pick_tab.bind("care"))
			return
		"menu":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 14)
			grid.mouse_filter = Control.MOUSE_FILTER_PASS
			_list.add_child(grid)
			_menu_tile(grid, "My Snek", "icons/heart", "Traits & needs", ACCENTS.snack, _pick_tab.bind("stats"))
			_menu_tile(grid, "Journal", "icons/book", "Collections & badges", ACCENTS.decor, open_journal)
			_menu_tile(grid, "Settings", "icons/gear", "Sound, name & saves", ACCENTS.shed, _open.bind("settings"))
			_menu_tile(grid, "Light mode" if Prefs.dark else "Dark mode", "decor/lantern", "Change colors", ACCENTS.play, _toggle_dark)
			return
		"play":
			_bubble_button = _activity_card("Bubble time", "icons/bubbles", Data.SKY, "", func() -> void: action.emit("bubbles", "", 1), "meadow")
			_play_note = _bubble_button.find_child("Detail", true, false)
			_bubble_button.disabled = _st.best_level < Data.BUBBLE_UNLOCK
			_activity_card("Firefly Trail", "icons/firefly", Data.LILAC, "Lead Snek to the flower buds", func() -> void: action.emit("trail", "", 1), "moonlight")
			return
		"care":
			_bath_button = _activity_card("Bath time", "icons/bath", ACCENTS.care, "", func() -> void: action.emit("bath", "", 1))
			_cleanliness = _bath_button.find_child("Detail", true, false)
			_cleanup = _activity_card("Tidy up", "fx/poo", ACCENTS.play, "Tap the sparkly poo in the garden", close_sheet)
			_list.add_child(Look.label("Care upgrades", "title", Look.ink, true))
	if tab == "shed":
		_fill_wardrobe()
		return
	if tab == "decor":
		if _arranging:
			_fill_arrange()
			return
		_fill_size()
	var table: Array[Dictionary] = {"snack": Data.SNACKS, "decor": Data.DECOR, "care": Data.CARE}[tab]
	var shelf: Container = _list
	var tiles := tab != "care" and (portrait or _view.y >= 740)
	if tiles:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		grid.mouse_filter = Control.MOUSE_FILTER_PASS
		_list.add_child(grid)
		shelf = grid
	for item in table:
		var row := ShopRow.new()
		row.setup(tab, item, tiles)
		row.pressed.connect(func() -> void: action.emit(row.kind, row.row.key, row.count()))
		shelf.add_child(row)
		_rows.append(row)
	_more = Look.label("", "small", Look.soft)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more.custom_minimum_size.y = 34
	_more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_list.add_child(_more)


# --- home ---------------------------------------------------------------------------------------


## How big the terrarium is, and what the next size takes.
func _fill_size() -> void:
	var card := Look.card(Look.paper, 18, 10, 0)
	var line := Look.hbox(10)
	card.add_child(line)
	_size_note = Look.label("", "small", Look.ink, true)
	_size_note.clip_text = true
	_size_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_size_bar = Look.bar(Data.MINT_DEEP.lightened(0.35), 12)
	_size_bar.size_flags_horizontal = Control.SIZE_FILL
	_size_bar.custom_minimum_size.x = 110
	line.add_child(_size_note)
	line.add_child(_size_bar)
	_list.add_child(card)


func _refresh_size() -> void:
	var at := _st.plot()
	var row := Data.PLOTS[at]
	_size_bar.visible = at + 1 < Data.PLOTS.size()
	if _size_bar.visible:
		var owned := int(_st.stat("decor"))
		var next: int = Data.PLOTS[at + 1].items
		_size_note.text = "%s   %d/%d items to grow" % [row.name, owned, next]
		_size_bar.value = float(owned - row.items) / (next - row.items)
	else:
		_size_note.text = "%s, as big as it gets" % row.name


func set_arranging(on: bool) -> void:
	_arranging = on
	close_sheet()
	_arrange_hint = on
	if on:
		tab = "decor"
	_scroll.scroll_vertical = 0
	_fill_list()
	refresh(true)


## While a piece is held over the panel, the panel says what letting go will do.
func offer_basket(on: bool) -> void:
	_arrange_hint = false
	if on == _basket_offered:
		return
	_basket_offered = on
	_basket.text = "Release to put away" if on else "Basket"
	(_panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Look.tint(Data.MINT.lightened(0.3)) if on else Look.sheet
	if _basket_note:
		_basket_note.text = _basket_text()


func _basket_text() -> String:
	return "Let go to put it away." if _basket_offered else "Drag anything in the garden. Drop it on this panel to put it away."


## One row per kind of piece, with buttons to put one away or bring one back.
func _fill_arrange() -> void:
	var card := Look.card()
	var v := Look.vbox(10)
	card.add_child(v)
	var top := Look.hbox(8)
	top.add_child(Look.label("Arrange", "title", Look.ink, true))
	top.add_child(Look.spacer())
	var done := Look.button("Done", Data.MINT, func() -> void: action.emit("arrange", "", 0))
	done.custom_minimum_size.x = 96
	top.add_child(done)
	v.add_child(top)
	_basket_note = Look.wrapped(_basket_text())
	_basket_note.custom_minimum_size.y = Look.size("small") * 2.9  # the panel stays still when the text changes
	v.add_child(_basket_note)
	_list.add_child(card)

	for d in Data.DECOR:
		if _st.decor[d.key] > 0:
			_arrange_row(d.key, d.name)
	if _st.care.bowl > 0:
		_arrange_row("bowl", Data.find(Data.CARE, "bowl").name)

	if _st.places.is_empty():
		var note := "Nothing has been moved yet, so pieces still pick their own spots." if _st.stat("decor") > 0.0 else "Home items you buy will show up here."
		var l := Look.wrapped(note)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(l)
		return
	var tidy := Look.button("Reset the arrangement", Look.paper, func() -> void: pass)
	_ask_twice(tidy, "Forget your arrangement? Press again", func() -> void: action.emit("tidy", "", 1))
	_list.add_child(tidy)


func _arrange_row(key: String, title: String) -> void:
	var out := _st.pieces_of(key, true).size()
	var away := _st.pieces_of(key, false).size()
	var note := "%d in the garden" % out if away == 0 else "%d in the garden, %d put away" % [out, away]
	var line := _entry("decor/" + key, title, note, true)
	for step: Array in [[-1, "minus", out, "Put one away"], [1, "plus", away, "Bring one back"]]:
		var b := Look.round_button("icons/" + step[1], func() -> void: action.emit("basket", key, step[0]), "%s: %s" % [title, step[3]])
		b.disabled = step[2] == 0
		(b.get_node("Icon") as TextureRect).modulate.a = 0.35 if b.disabled else 1.0
		line.add_child(b)
	_list.add_child(line.get_parent())


## For buttons that throw something away: the first press asks, the second does it.
func _ask_twice(b: Button, question: String, act: Callable) -> void:
	b.set_meta("armed", false)
	b.pressed.connect(func() -> void:
		if b.get_meta("armed"):
			act.call()
		else:
			b.set_meta("armed", true)
			b.text = question
			Look.paint(b, Data.PINK))


# --- wardrobe ---------------------------------------------------------------------------------


func _fill_wardrobe() -> void:
	var card := Look.card()
	var v := Look.vbox(8)
	card.add_child(v)
	v.add_child(Look.label("Shed Skin", "title", Look.ink, true))
	v.add_child(Look.wrapped(
		"At Lv %d Snek can shed. Snek becomes tiny and the home resets, but Snek keeps Shimmer Scales: +5%% hearts each, forever.%s".replace("Snek", _st.name) % [_st.shed_level(), " Every shed reveals a new skin." if _st.sheds < Data.SHED_SKINS - 1 else ""]))
	var have := Look.hbox(6)
	have.add_child(Look.icon("icons/scale", 28))
	_shed_scales = Look.label("", "body", Look.ink, true)
	have.add_child(_shed_scales)
	v.add_child(have)
	_shed_button = Look.button("", Data.BUTTER, _press_shed)
	v.add_child(_shed_button)
	_list.add_child(card)

	var skins := _wardrobe_card("Wear a skin", "Shed or reach a goal to unlock more.")
	var unlocked := _st.unlocked_skins()
	var worn := Data.find(Data.SKINS, _st.skin)
	for skin in Data.SKINS:
		var known: bool = skin.key in unlocked
		if skin.has("code") and not known:
			continue
		var text: String = skin.name if known else _goal_text(skin) if skin.has("goal") else "???"
		var b := _tile_button(text, _st.skin == skin.key, known)
		_portrait(b, skin, "", known)
		if not known and skin.has("goal"):
			_goals.append([b.get_child(0).get_child(1), skin])
		b.tooltip_text = skin.name if known else "A mystery skin"
		if known:
			b.pressed.connect(func() -> void: action.emit("skin", skin.key, 1))
		skins.add_child(b)

	var hats := _wardrobe_card("Try on a hat", "%d scales to spend. Tap a worn hat to take it off." % _st.scales_free())
	for hat in Data.HATS:
		var owned: bool = _st.hats[hat.key] > 0
		var earned: bool = hat.has("goal")
		var text: String = hat.name if owned else _goal_text(hat) if earned else "%d scales" % hat.cost
		var b := _tile_button(text, owned and _st.hat == hat.key, owned or (not earned and _st.scales_free() >= hat.cost))
		b.tooltip_text = hat.name
		b.accessibility_name = hat.name if owned else "%s, %s" % [hat.name, text.replace("\n", " ")]
		_portrait(b, worn, hat.key, true).modulate.a = 1.0 if owned else 0.6
		if earned and not owned:
			_goals.append([b.get_child(0).get_child(1), hat])
		if owned or not earned:
			b.pressed.connect(func() -> void: action.emit("hat", hat.key, 1))
		hats.add_child(b)
	_style_pages.append(card)
	_select_style(_style_page)


func _select_style(index: int) -> void:
	_style_page = index
	for i in _style_pages.size():
		_style_pages[i].visible = i == index
		Look.paint(_style_tabs.get_child(i), ACCENTS.shed if i == index else Look.paper, 30)
	_scroll.scroll_vertical = 0


## How far along an earned reward is, like "12/50 snacks".
func _goal_text(row: Dictionary) -> String:
	return "%s/%s\n%s" % [Num.short(minf(_st.stat(row.stat), row.goal)), Num.short(row.goal), Data.STAT_WORDS[row.stat]]


## Everything in the wardrobe is shown on Snek, because that is how it will look.
func _portrait(tile: Button, skin: Dictionary, hat: String, known: bool) -> SkinPreview:
	var p := SkinPreview.new()
	p.skin = skin
	p.hat = hat
	p.known = known
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.pose.look = Vector2(0.2, 0.1)
	tile.get_child(0).add_child(p)
	tile.get_child(0).move_child(p, 0)
	return p


func _wardrobe_card(title: String, note: String) -> GridContainer:
	var card := Look.card()
	_style_pages.append(card)
	var v := Look.vbox(8)
	card.add_child(v)
	v.add_child(Look.label(title, "title", Look.ink, true))
	if note != "":
		v.add_child(Look.wrapped(note))
	var grid := GridContainer.new()
	grid.columns = 2 if Look.compact else 3
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	_list.add_child(card)
	return grid


func _tile_button(text: String, chosen: bool, enabled: bool) -> Button:
	var b := Button.new()
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(0, 192 if Look.compact else 155)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = text
	Look.paint(b, Look.tint(Data.LILAC) if chosen else Look.inset if enabled else Look.sheet, 16, 0)
	Look.springy(b)
	var v := Look.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	b.add_child(v)
	var l := Look.label(text, "tiny", Look.ink if enabled else Look.soft, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # two short lines beat one cut off
	l.max_lines_visible = 2
	l.add_theme_constant_override("line_spacing", -3)
	v.add_child(l)
	return b


## The first press asks, the second within three seconds sheds.
func _press_shed() -> void:
	if _st.shed_gain() == 0:
		action.emit("deny", "", 1)
	elif _shed_confirm <= 0.0:
		_shed_confirm = CONFIRM_SECONDS
		Sfx.play("tap")
		refresh(true)
	else:
		_shed_confirm = 0.0
		action.emit("shed", "", 1)


# --- live values --------------------------------------------------------------------------------


func _process(delta: float) -> void:
	if _modal and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		lift_for_keyboard(DisplayServer.virtual_keyboard_get_height())
	if _st == null or _hearts == null:
		return
	# The counter rolls instead of jumping, but always lands on the real value.
	_shown_hearts = lerpf(_shown_hearts, _st.hearts, 1.0 - exp(-14.0 * delta))
	if absf(_shown_hearts - _st.hearts) < maxf(0.05, _st.hearts * 0.0005):
		_shown_hearts = _st.hearts
	_hearts.text = Num.short(_shown_hearts)
	_xp.value = lerpf(_xp.value, _st.xp / Data.xp_needed(_st.level), 1.0 - exp(-10.0 * delta))
	_tummy.value = lerpf(_tummy.value, _st.tummy / Data.TUMMY_MAX, 1.0 - exp(-10.0 * delta))
	_mood.value = lerpf(_mood.value, _st.mood / Data.MOOD_MAX, 1.0 - exp(-10.0 * delta))
	_mood_meter.value = _mood.value
	_frenzy.visible = _st.frenzy_left > 0.0 and _dock.visible
	_frenzy_bar.value = _st.frenzy_left / Data.FRENZY_SECONDS
	if _shed_confirm > 0.0:
		_shed_confirm -= delta
		if _shed_confirm <= 0.0:
			refresh(true)
	_tick -= delta
	if _tick <= 0.0:
		refresh()
	if _hint.visible and not _arranging:
		_hint_left = maxf(0, _hint_left - delta)
		_hint.modulate.a = minf(1, _hint_left * 3) if not Prefs.calm else 1.0
	_float(_hint, free_rect.end.y - 14.0, 1.0)
	_float(_frenzy, free_rect.end.y - (70.0 if _hint.visible else 14.0), 1.0)
	_next_toast()


## Centre a floating card on the garden. `anchor` 1 hangs it above y, 0 below.
func _float(c: Control, y: float, anchor: float) -> void:
	c.reset_size()
	c.position = Vector2(free_rect.get_center().x - c.size.x * 0.5, y - c.size.y * anchor)


## Text and prices update ten times a second, or at once when `force` is set.
func refresh(_force := false) -> void:
	_tick = 0.1
	if _st == null or _hearts == null:
		return
	var rate := _st.passive_rate()
	_rate.text = "+%s hearts per second" % Num.short(rate)
	_rate.add_theme_color_override("font_color", Look.rose if _st.frenzy_left > 0.0 else Look.soft)
	_balance.text = Num.short(_st.hearts)
	if _portrait_icon.skin.get("key") != _st.skin or _portrait_icon.hat != _st.hat:
		_portrait_icon.skin = Data.find(Data.SKINS, _st.skin)
		_portrait_icon.hat = _st.hat
		_portrait_icon.set_process(true)
	_level.text = "Lv. %d" % _st.level
	_tummy_label.text = "Tummy   %d%% full" % roundi(_st.tummy)
	_xp_text.text = "Growth   %s / %s" % [Num.short(_st.xp), Num.short(Data.xp_needed(_st.level))]
	_mood_label.text = "Mood %d%% · ×%.2f hearts" % [roundi(_st.mood), _st.mood_mult()]
	if _bath_button:
		_context.text = "Mood %d%%   ·   ×%.2f hearts" % [roundi(_st.mood), _st.mood_mult()]
		_cleanliness.text = "%d%% clean\nScrub and rinse" % (100 - _st.dirt)
		_cleanup.visible = _st.needs_cleanup()
	match tab:
		"snack":
			var reserved := _feeding.reserved_fill()
			_snack_space.value = (_st.tummy + reserved) / Data.TUMMY_MAX
			_context.text = "Tummy %d%% full" % roundi(_snack_space.value * 100)
			if reserved > 0:
				_context.text += "   ·   %d on the way" % _feeding.snacks.size()
		"decor":
			_context.text = "+%s hearts per second" % Num.short(rate)
		"play":
			_context.text = "Mood %d%%   ·   Play to lift it" % roundi(_st.mood)
	(_mute.get_node("Icon") as TextureRect).texture = load("res://art/icons/%s.svg" % ("mute" if Sfx.muted else "sound"))
	_name_label.text = _st.name
	for key: String in _dots:
		_dots[key].visible = _news(key)
	# Show what is unlocked plus the next surprise, not a wall of question marks.
	var teasers := 0
	for row in _rows:
		if _st.level < row.row.unlock:
			teasers += 1
		row.visible = teasers <= 1
		row.refresh(_st, _feeding, _snack_bulk if tab == "snack" else bulk)
	if _more:
		_more.visible = teasers > 1
		_more.text = "%d more surprises as %s grows" % [teasers - 1, _st.name]
	if _shed_button:
		_refresh_shed()
	if _size_bar:
		_refresh_size()
	for goal in _goals:
		goal[0].text = _goal_text(goal[1])
	_refresh_hint()


## A tab earns its dot when it holds something new that can be had right now.
func _news(key: String) -> bool:
	match key:
		"play":
			return false
		"decor":
			return Data.DECOR.any(func(d: Dictionary) -> bool:
				return _st.level >= d.unlock and _st.decor[d.key] == 0 and _st.hearts >= d.cost)
		"shed":
			return _st.shed_gain() > 0
		"care":
			return _st.dirt >= 48 or _st.needs_cleanup() or Data.CARE.any(func(c: Dictionary) -> bool:
				return _st.level >= c.unlock and _st.care[c.key] == 0 and _st.hearts >= c.cost)
	return _st.wish != "" and _feeding.denial(_st.wish) == ""


func _refresh_shed() -> void:
	_shed_scales.text = "%d scales to spend   x%.2f hearts" % [_st.scales_free(), _st.scale_mult()]
	var gain := _st.shed_gain()
	if gain == 0:
		_shed_button.text = "Reach level %d to shed" % _st.shed_level()
		Look.paint(_shed_button, Data.DISABLED)
	elif _shed_confirm > 0.0:
		_shed_button.text = "Really? Press again to shed"
		Look.paint(_shed_button, Data.PINK)
	else:
		_shed_button.text = "Shed now for +%d scales" % gain
		Look.paint(_shed_button, Data.BUTTER)


func _refresh_hint() -> void:
	var touch := DisplayServer.is_touchscreen_available()
	var text := ""
	var art := "icons/heart"
	if _arranging:
		text = "Drag a piece to move it" if _arrange_hint and not _st.home_pieces().is_empty() else ""
		art = "icons/move"
	elif _st.sheds == 0 and _st.best_level < 3:
		if _st.snacks_eaten == 0 and _feeding.snacks.is_empty():
			if _st.can_buy_snack("berry"):
				text = "Open Feed and pick a Strawberry!"
				art = "snacks/berry"
			elif _st.pets == 0:
				text = "Hi! Tap or stroke me for hearts." if touch else "Hi! Click or stroke me for hearts."
			else:
				text = "Keep petting me for a Strawberry!"
		elif _st.snacks_eaten == 1:
			text = "Yum! Snacks help me grow."
			art = "snacks/berry"
		elif _st.snacks_eaten > 1 and _st.stat("decor") == 0.0:
			text = "Things in Home earn hearts for us!"
			art = "decor/house"
	if text != _hint_message:
		_hint_message = text
		_hint_left = 7.0
		_hint.modulate.a = 1.0
	_hint.visible = text != "" and _hint_left > 0 and _activity == "" and not sheet_open and not modal_open()
	if _hint_text.text != text:
		_hint_text.text = text
		_hint_icon.texture = load("res://art/%s.svg" % art)


func punch_level() -> void:
	_punch(_level_disc, 1.3)


func punch_hearts() -> void:
	_punch(_heart_icon, 1.18)


func _punch(c: Control, to: float) -> void:
	if not c or not c.is_inside_tree():
		return
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(to, to)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func rebuild_list() -> void:
	var at := _scroll.scroll_vertical
	_fill_list()
	refresh(true)
	_scroll.set_deferred("scroll_vertical", at)


# --- toasts -----------------------------------------------------------------------------------------


func toast(text: String, color := Data.LILAC, art := "") -> void:
	if not _toast_queue.is_empty() and _toast_queue[-1].text == text:
		return
	if _toast_queue.size() < 6:
		_toast_queue.append({text = text, color = color, art = art})


func _next_toast() -> void:
	if _toast != null or _toast_queue.is_empty():
		return
	var t: Dictionary = _toast_queue.pop_front()
	_toast = Look.card(t.color, 18, 10, 6)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Look.hbox(8)
	if t.art != "":
		line.add_child(Look.icon(t.art, 30))
	var l := Look.label(t.text, "body", Data.INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var widest := free_rect.size.x - 80.0
	if Look.bold.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.size("body")).x > widest:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = widest
	line.add_child(l)
	_toast.add_child(line)
	_root.add_child(_toast)
	_float(_toast, _safe.y + 14.0 if sheet_open else free_rect.position.y + 12.0, 0.0)
	var home := _toast.position.y
	_toast.position.y = home - 16.0
	_toast.modulate.a = 0.0
	var tween := _toast.create_tween()
	tween.tween_property(_toast, "modulate:a", 1.0, 0.16)
	tween.parallel().tween_property(_toast, "position:y", home, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.1 if _toast_queue.is_empty() else 1.4)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.2)
	tween.tween_callback(func() -> void:
		_toast.queue_free()
		_toast = null)


## Someone peeks out from behind the shop panel, says one word and is gone again.
func tasty() -> void:
	if _tasty:
		_tasty.queue_free()
	var peek := Control.new()
	_tasty = peek
	peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var px := minf(210.0, free_rect.size.y * 0.42)
	if portrait and sheet_open:
		px = minf(px, panel_rect.position.y - _safe.y)
	var word := Look.label("Tasty!", "huge", Data.BUTTER, true)
	word.add_theme_font_size_override("font_size", int(px * 0.25))
	word.add_theme_color_override("font_outline_color", Color8(150, 62, 40))
	word.add_theme_constant_override("outline_size", int(px * 0.08))
	word.rotation = -0.12
	word.reset_size()
	var face := _tasty_face()
	face.size = Vector2(px, px)
	face.pivot_offset = face.size * 0.5
	face.rotation = -0.14
	face.position.x = word.size.x * 0.94
	word.position.y = px * 0.42
	peek.size = Vector2(face.position.x + px, px)
	peek.add_child(face)
	peek.add_child(word)
	_root.add_child(peek)
	_root.move_child(peek, 0)  # behind the panel

	var out := Vector2(panel_rect.position.x - peek.size.x + px * 0.08, free_rect.end.y - px * 1.12)
	var away := Vector2(peek.size.x, 0)
	if not sheet_open:
		out = Vector2(free_rect.end.x - peek.size.x, free_rect.end.y - px)
		away = Vector2(0, px + _view.y - free_rect.end.y)
	elif portrait:
		out = Vector2(free_rect.end.x - peek.size.x, panel_rect.position.y - px * 0.93)
		away = Vector2(0, px)
	peek.position = out
	var tween := peek.create_tween()
	if Prefs.calm:
		peek.modulate.a = 0.0
		tween.tween_property(peek, "modulate:a", 1.0, 0.2)
		tween.tween_interval(1.1)
		tween.tween_property(peek, "modulate:a", 0.0, 0.3)
	else:
		peek.position += away
		tween.tween_property(peek, "position", out, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.95)
		tween.tween_property(peek, "position", out + away, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		peek.queue_free()
		_tasty = null)


## Your own picture if there is one, otherwise Snek as dressed right now.
func _tasty_face() -> Control:
	if ResourceLoader.exists(TASTY_FACE):
		var photo := TextureRect.new()
		photo.texture = load(TASTY_FACE)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return photo
	var snek := SkinPreview.new()
	snek.skin = Data.find(Data.SKINS, _st.skin)
	snek.hat = _st.hat
	snek.pose.eyes = "happy"
	snek.pose.mouth = "smile"
	return snek


# --- cards over the garden ----------------------------------------------------------------------------


func modal_open() -> bool:
	return _modal != null


## Slides the card up until the field being typed in, and the buttons under it, clear the phone's keyboard.
func lift_for_keyboard(px: int) -> void:
	var up := 0.0
	var field := get_viewport().gui_get_focus_owner()
	if px > 0 and field and _modal.is_ancestor_of(field):
		var spot := field.get_global_rect()
		spot.position.y -= _modal.position.y
		var room := _view.y * (1.0 - float(px) / get_window().size.y)
		up = clampf(spot.end.y + 90.0 - room, 0.0, maxf(0.0, spot.position.y - _safe.y - 14.0))
	_modal.position.y = -up


func close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null
	if _modal_kind == "welcome":
		_welcome = Vector2.ZERO
	_modal_kind = ""


## Adds to a card the player has not dismissed yet, so no credit goes unseen.
func show_welcome(away: float, earned: float) -> void:
	_welcome += Vector2(away, earned)
	_open("welcome")


func open_journal(page := "snacks") -> void:
	_journal_tab = page
	_open("journal")


func _open(kind: String) -> void:
	close_sheet()
	if _modal:
		_modal.queue_free()
	_modal_kind = kind
	Sfx.play("tap")
	_modal = ColorRect.new()
	(_modal as ColorRect).color = Color(0.3, 0.2, 0.32, 0.42)
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_modal())
	_root.add_child(_modal)
	var card := Look.card(Look.sheet, 32, 18, 14)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(card)
	var body := Look.vbox(12)
	card.add_child(body)
	var limit := Vector2(_view.x - _safe.x - _safe.z - 28.0, _view.y - _safe.y - _safe.w - 28.0)
	var want := Vector2(560, 560)
	match kind:
		"welcome":
			want = Vector2(430, 0)
			_fill_welcome(body)
			card.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.pressed:
					close_modal())
		"journal":
			want = Vector2(700, limit.y * 0.95)
			_title(body, "Journal")
			_fill_journal(body)
		"settings":
			want = Vector2(680, limit.y * 0.95)
			_title(body, "Settings")
			_fill_settings(body)
	card.size.x = minf(want.x, limit.x)
	card.modulate.a = 0.0
	# Wrapped text only knows its height once it has a width, so settle the card a frame later.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(card):
		return
	card.modulate.a = 1.0
	card.size = Vector2(minf(want.x, limit.x), minf(want.y, limit.y))
	card.position = Vector2(_safe.x + 14.0, _safe.y + 14.0) + (limit - card.size) * 0.5
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.92, 0.92)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _title(body: VBoxContainer, text: String) -> void:
	var line := Look.hbox()
	line.add_child(Look.icon("icons/book" if text == "Journal" else "icons/gear", 52))
	line.add_child(Look.label(text, "huge", Look.ink, true))
	line.add_child(Look.spacer())
	var x := Look.round_button("icons/close", close_modal, "Close")
	line.add_child(x)
	body.add_child(line)


func _fill_welcome(body: VBoxContainer) -> void:
	for l: Label in [
		Look.label("Welcome back!", "huge", Look.ink, true),
		Look.wrapped("%s kept the home cozy for %s." % [_st.name, Num.span(_welcome.x)], "body"),
	]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(l)
	var line := Look.hbox(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(Look.icon("icons/heart", 44))
	line.add_child(Look.label("+" + Num.short(_welcome.y), "huge", Look.ink, true))
	body.add_child(line)
	body.add_child(Look.button("Hi, %s!" % _st.name, Data.PINK, close_modal))


func _fill_journal(body: VBoxContainer) -> void:
	var tabs := Look.hbox(6)
	for page: Array in [["snacks", "Snacks"], ["critters", "Critters"], ["badges", "Badges"], ["stories", "Stories"]]:
		var b := Look.button(page[1], ACCENTS.decor if page[0] == _journal_tab else Look.paper, open_journal.bind(page[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", Look.size("small"))
		tabs.add_child(b)
	body.add_child(tabs)
	var bonus := (_st.collection_mult() - 1.0) * 100.0
	if _journal_tab == "stories":
		var known := Data.STORIES.size() - _st.stories.values().count(0)
		body.add_child(Look.wrapped("Garden stories   %d / %d" % [known, Data.STORIES.size()], "body"))
	elif _journal_tab == "critters":
		var hint := "Tap visitors to make friends. Invite one friend a day."
		if _st.invite_day >= GameState.today():
			hint = "Today’s friend came by. Invite again tomorrow."
		elif visitor_present:
			hint = "You have company! Invite a friend after they leave."
		body.add_child(Look.wrapped(hint, "small"))
	else:
		body.add_child(Look.wrapped("Collection bonus   +%d%% hearts" % roundi(bonus), "body"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := Look.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	match _journal_tab:
		"stories":
			for discovered in [true, false]:
				for story in Data.STORIES:
					var count: int = _st.stories[story.key]
					if (count > 0) != discovered:
						continue
					var entry := _entry(story.art, story.title if discovered else "???", story.text if discovered else story.hint, discovered)
					if count > 1:
						entry.add_child(Look.label("×%d" % count, "small", Look.plum, true))
					list.add_child(entry.get_parent())
		"snacks":
			for s in Data.SNACKS:
				var n: int = _st.eaten[s.key]
				var stars := _st.snack_stars(s.key)
				var note := "Not tasted yet"
				if n > 0:
					note = "Eaten %d times" % n if stars == 3 else "Eaten %d, next star at %d" % [n, Data.STAR_STEPS[stars]]
				var entry := _entry("snacks/" + s.key, s.name if n > 0 else "???", note, n > 0)
				for i in 3:
					entry.add_child(Look.icon("icons/star" if i < stars else "icons/star_off", 24))
				list.add_child(entry.get_parent())
		"critters":
			var day := GameState.today()
			for known in [true, false]:
				for c in Data.CRITTERS:
					if (_st.critters[c.key] > 0) == known:
						_friend_entry(list, c, day)
		"badges":
			for a in Data.ACHIEVEMENTS:
				var done: bool = _st.achievements[a.key] > 0
				var entry := _entry("icons/badge", a.name, a.blurb.replace("Snek", _st.name), done)
				var progress := "Done" if done else "%s / %s" % [Num.short(minf(_st.stat(a.stat), a.goal)), Num.short(a.goal)]
				entry.add_child(Look.label(progress, "small", Look.green if done else Look.soft, true))
				list.add_child(entry.get_parent())


func _friend_entry(list: VBoxContainer, c: Dictionary, day: int) -> void:
	var n: int = _st.critters[c.key]
	var art: String = "critters/" + c.key
	if n == 0:
		var likes := "Likes %s ×%d" % [Data.find(Data.DECOR, c.needs).name, c.count]
		list.add_child(_entry(art, "???", likes + (", after dark" if c.night else ""), false).get_parent())
		return
	var friend := _st.is_friend(c.key)
	var best := n >= Data.BEST_FRIEND_AT
	var card := Look.card(Look.paper, 24, 16, 0)
	list.add_child(card)
	var column := Look.vbox(9)
	card.add_child(column)
	var line := Look.hbox(12)
	column.add_child(line)
	line.add_child(Look.icon(art, 68))
	var words := Look.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	words.add_child(Look.label(c.friend_name, "title", Look.ink, true))
	var rank := "Best friend" if best else "Friend" if friend else "Neighbor"
	words.add_child(Look.wrapped("%s  ·  %s" % [c.name, rank], "small", Look.plum))
	if not visitor_present and _st.can_invite(c.key, day):
		var invite := Look.button("Invite", Look.tint(Data.MINT), func() -> void: action.emit("invite", c.key, 1))
		invite.accessibility_name = "Invite " + c.friend_name
		invite.custom_minimum_size.x = 110
		invite.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(invite)
	column.add_child(Look.wrapped(c.routine if friend else c.blurb.replace("Snek", _st.name)))
	var progress := Look.hbox(8)
	column.add_child(progress)
	progress.add_child(Look.icon("icons/heart", 25))
	if best:
		var gift := Data.find(Data.HATS, "pal_" + c.key)
		progress.add_child(Look.wrapped("%d greetings  ·  %s in Style" % [n, gift.name], "small", Look.green))
	else:
		var goal := Data.BEST_FRIEND_AT if friend else Data.FRIEND_AT
		var bar := Look.bar(Data.PINK, 12)
		bar.value = float(n) / goal
		progress.add_child(bar)
		var next := "Best friend" if friend else "Friend"
		progress.add_child(Look.label("%d/%d  ·  %s" % [n, goal, next], "small", Look.ink, true))


func _entry(art: String, name_text: String, note: String, known: bool, preview: Control = null) -> HBoxContainer:
	var card := Look.card(Look.paper if known else Look.inset, 24, 14, 0)
	var line := Look.hbox(10)
	card.add_child(line)
	var i := preview if preview else Look.icon(art, 62)
	if not known:
		i.modulate = Color(0.45, 0.38, 0.48, 0.32)
	line.add_child(i)
	var words := Look.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := Look.wrapped(name_text, "body", Look.ink if known else Look.soft)
	title.add_theme_font_override("font", Look.bold)
	words.add_child(title)
	words.add_child(Look.wrapped(note))
	line.add_child(words)
	return line


func _fill_settings(body: VBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := Look.vbox(12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)

	var naming := Look.card(Look.tint(ACCENTS.shed), 26, 14, 0)
	var who := Look.hbox(12)
	who.add_child(Look.label("Name", "body", Look.ink, true))
	var field := LineEdit.new()
	field.text = _st.name
	field.max_length = Data.NAME_LENGTH
	field.select_all_on_focus = true
	field.accessibility_name = "Your snake's name"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 66 if Look.compact else 48
	field.text_changed.connect(func(t: String) -> void: action.emit("name", t, 1))
	who.add_child(field)
	_type_on_page(field, "Your snake's name", Data.NAME_LENGTH, "Save", func(t: String) -> void:
		action.emit("name", t, 1)
		field.text = _st.name)
	naming.add_child(who)
	list.add_child(naming)

	var feel := Look.card(Look.paper, 26, 14, 0)
	var v := Look.vbox(10)
	feel.add_child(v)
	list.add_child(feel)
	_slider(v, "Music", Prefs.music, func(x: float) -> void: Prefs.music = x)
	_slider(v, "Sounds", Prefs.sound, func(x: float) -> void: Prefs.sound = x)
	if DisplayServer.is_touchscreen_available():
		_switch(v, "Vibration", Prefs.haptics, func(on: bool) -> void: Prefs.haptics = on)
	_switch(v, "Reduced motion", Prefs.calm, func(on: bool) -> void: Prefs.calm = on)

	var keep := Look.card(Look.tint(ACCENTS.decor), 26, 14, 0)
	var k := Look.vbox(8)
	keep.add_child(k)
	list.add_child(keep)
	k.add_child(Look.label("Backup code", "title", Look.ink, true))
	k.add_child(Look.wrapped("Copy this code somewhere safe, or paste one to continue on this device."))
	var code := TextEdit.new()
	code.custom_minimum_size.y = 84
	code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	code.placeholder_text = "Paste a code here"
	code.add_theme_font_size_override("font_size", Look.size("small"))
	k.add_child(code)
	_type_on_page(code, "Paste your backup code", 0, "Done", func(t: String) -> void: code.text = t)
	var line := Look.hbox(8)
	var copy := Look.button("Copy my code", Data.MINT, func() -> void:
		action.emit("backup", "", 1)
		code.text = backup_text
		code.select_all()
		if WebPage.copy(backup_text):
			toast("Backup code copied", Data.MINT)
		else:
			toast("Couldn't copy it. Tap the code, then copy it by hand.", Data.PEACH))
	var load_code := Look.button("Load this code", Data.SKY, func() -> void: import_requested.emit(code.text))
	for b: Button in [copy, load_code]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(b)
	k.add_child(line)

	var present := Look.card(Look.tint(ACCENTS.play), 26, 14, 0)
	var g := Look.vbox(8)
	present.add_child(g)
	list.add_child(present)
	g.add_child(Look.label("Gift code", "title", Look.ink, true))
	g.add_child(Look.wrapped("Did someone give you a code? Type it here to open your gift."))
	var row := Look.hbox(8)
	var gift := LineEdit.new()
	gift.placeholder_text = "Code"
	gift.max_length = 40
	gift.accessibility_name = "Gift code"
	gift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift.custom_minimum_size.y = 66 if Look.compact else 48
	gift.text_submitted.connect(func(code_text: String) -> void: action.emit("code", code_text, 1))
	row.add_child(gift)
	_type_on_page(gift, "Gift code", gift.max_length, "Done", func(t: String) -> void: gift.text = t)
	var open := Look.button("Open", Data.BUTTER, func() -> void: action.emit("code", gift.text, 1))
	open.custom_minimum_size.x = 96
	row.add_child(open)
	g.add_child(row)

	var over := Look.button("Start over", Color8(248, 226, 230), func() -> void: pass)
	_ask_twice(over, "Erase everything? Press again", func() -> void:
		reset_requested.emit()
		close_modal())
	list.add_child(over)
	var about := Look.wrapped("Snek Feed %s. Made with Godot Engine. Font: Fredoka." % ProjectSettings.get_setting("application/config/version"))
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(about)
	var licenses := Look.button("Licenses", Look.paper, func() -> void:
		body.get_child(0).get_child(0).text = "Licenses"
		scroll.queue_free()
		var text := TextEdit.new()
		text.editable = false
		text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.add_theme_font_size_override("font_size", Look.size("small"))
		text.text = "%s\n\n%s" % [Engine.get_license_text(), FileAccess.get_file_as_string("res://fonts/OFL.txt")]
		body.add_child(text))
	list.add_child(licenses)


## In a phone browser, tapping a field opens the page's own typing sheet instead.
func _type_on_page(field: Control, title: String, limit: int, button: String, answer: Callable) -> void:
	if not WebPage.types():
		return
	field.focus_mode = Control.FOCUS_NONE
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.mouse_filter = Control.MOUSE_FILTER_PASS
	tap.accessibility_name = title
	field.add_child(tap)
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var here: WeakRef = weakref(field)  # another card may replace this one while the sheet is open
	tap.pressed.connect(func() -> void:
		WebPage.ask(title, field.get("text"), limit, field is TextEdit, button,
			func(text: String) -> void:
				if here.get_ref():
					answer.call(text),
			func() -> void: get_window().size_changed.emit()))


func _slider(into: VBoxContainer, text: String, value: float, on_change: Callable) -> void:
	var line := Look.hbox(12)
	var l := Look.label(text, "body", Look.ink, true)
	l.custom_minimum_size.x = 80
	line.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.accessibility_name = text
	s.custom_minimum_size.y = 66 if Look.compact else 46
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(x: float) -> void:
		on_change.call(x)
		Prefs.save_all())
	line.add_child(s)
	into.add_child(line)


func _switch(into: VBoxContainer, text: String, on: bool, on_change: Callable) -> void:
	var line := Look.hbox(12)
	line.add_child(Look.label(text, "body", Look.ink, true))
	line.add_child(Look.spacer())
	var b := Look.button("", Data.MINT, func() -> void: pass)
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size.x = 76
	var show_state := func(x: bool) -> void:
		b.text = "On" if x else "Off"
		b.accessibility_name = "%s, %s" % [text, b.text]
		Look.paint(b, Data.MINT if x else Look.inset, 14, 6)
	show_state.call(on)
	b.toggled.connect(func(x: bool) -> void:
		show_state.call(x)
		on_change.call(x)
		Prefs.save_all())
	line.add_child(b)
	into.add_child(line)
