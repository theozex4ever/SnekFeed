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
	["snack", "Snacks", "snacks/berry"], ["decor", "Home", "decor/house"],
	["play", "Play", "icons/star"], ["care", "Snek", "icons/brush"],
]
const TITLES := {snack = "Snacks", decor = "Home", play = "Play", care = "Snek", shed = "Snek", menu = "Menu", stats = "Growth"}
const CONFIRM_SECONDS := 3.0
const PANEL := Color8(252, 247, 255, 245)
const TASTY_FACE := "res://art/toasty.png"  ## put a picture here to replace Snek in the Tasty! joke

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
var _frenzy: PanelContainer
var _frenzy_bar: ProgressBar
var _wand: Button
var _streak: PanelContainer
var _streak_text: Label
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
	var top_h := 66.0 if compact else 54.0
	var dock_h := 98.0 if compact else 82.0
	var dock_w := minf(width, 540.0)
	var dock_x := left + (width - dock_w) * 0.5
	free_rect = Rect2(left, top + top_h, width, height - top_h - dock_h - 6)
	_hud = _build_hud()
	_root.add_child(_hud)
	_place(_hud, Rect2(left, top, width, top_h))
	_dock = _build_dock()
	_root.add_child(_dock)
	_place(_dock, Rect2(dock_x, bottom - dock_h, dock_w, dock_h))
	_arrange_bar = Look.hbox(12)
	_basket = Look.button("Basket", Data.CREAM, _show_basket)
	_basket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arrange_bar.add_child(_basket)
	_arrange_bar.add_child(Look.button("Done", Data.MINT, func() -> void: action.emit("arrange", "", 0)))
	_root.add_child(_arrange_bar)
	_place(_arrange_bar, Rect2(dock_x, bottom - top_h, dock_w, top_h))
	_done = Look.button("Done", Data.CREAM, func() -> void: action.emit("finish", "", 1))
	_root.add_child(_done)
	_place(_done, Rect2(right - 104, top, 104, top_h))
	_game_hint = Look.label("", "body", Data.INK, true)
	_guide = Look.card(Data.CREAM, 22, 12)
	_guide.add_child(_game_hint)
	_root.add_child(_guide)
	_guide.position = Vector2(left, top)
	_shade = Control.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_shade.accept_event()
			close_sheet())
	_root.add_child(_shade)
	_root.add_child(_build_panel())
	if portrait:
		var h := minf(height, maxf(336.0, height * 0.40))
		_sheet_rect = Rect2(left, bottom - h, width, h)
	else:
		var w := minf(width, clampf(width * 0.38, 420.0, 520.0))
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
	_hud.visible = not playing and not _arranging
	_done.visible = playing
	_guide.visible = playing and _activity != "bubbles"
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
	var hud := Look.hbox(8)
	var wallet := Look.button("", Data.CREAM, _pick_tab.bind("stats"))
	wallet.accessibility_name = "Hearts and growth"
	wallet.custom_minimum_size.x = 168
	Look.paint(wallet, Data.CREAM, 28, 0)
	hud.add_child(wallet)
	var money := Look.hbox(8)
	_heart_icon = Look.icon("icons/heart", 46 if Look.compact else 42)
	money.add_child(_heart_icon)
	_hearts = Look.label("0", "big", Data.INK, true)
	_hearts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rate = Look.label("", "body", Data.INK_SOFT)
	money.add_child(_hearts)
	wallet.add_child(money)
	money.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	money.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(Look.spacer())
	var level := Look.button("", Data.LILAC, _pick_tab.bind("stats"))
	level.accessibility_name = "Level, tummy and mood"
	level.custom_minimum_size.x = 122
	Look.paint(level, Data.LILAC, 28, 0)
	_level_disc = level
	_level = Look.label("", "title", Data.INK, true)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level.add_child(_level)
	_level.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(level)
	hud.add_child(Look.spacer())
	var tools := Look.hbox()
	tools.custom_minimum_size.x = minf(wallet.custom_minimum_size.x, free_rect.size.x - 322.0)
	tools.alignment = BoxContainer.ALIGNMENT_END
	tools.add_child(Look.round_button("icons/gear", _pick_tab.bind("menu"), "Menu"))
	hud.add_child(tools)
	_details = Look.vbox(12)
	_details.add_child(_rate)
	var grow := Look.vbox(2)
	grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name_label = Look.label("Snek", "small", Data.INK, true)
	_name_label.clip_text = true
	grow.add_child(_name_label)
	_xp = Look.bar(Data.LILAC_DEEP.lightened(0.25))
	grow.add_child(_xp)
	_xp_text = Look.label("", "tiny", Data.INK_SOFT)
	_xp_text.clip_text = true
	grow.add_child(_xp_text)
	_details.add_child(grow)

	var needs := GridContainer.new()
	needs.columns = 2
	needs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	needs.add_theme_constant_override("h_separation", 8)
	needs.add_theme_constant_override("v_separation", 2)
	needs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	needs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tummy = Look.bar(Color8(255, 178, 128))
	_mood = Look.bar(Data.PINK)
	needs.add_child(Look.label("Tummy", "small", Data.INK, true))
	needs.add_child(_tummy)
	needs.add_child(Look.label("Mood", "small", Data.INK, true))
	needs.add_child(_mood)

	_details.add_child(needs)
	_mute = Look.round_button("icons/sound", func() -> void: action.emit("mute", "", 1), "Mute sounds and music")
	return hud


func _build_dock() -> Control:
	_dots.clear()
	var dock := Look.card(Data.CREAM, 32, 6, 6)
	var line := Look.hbox(2)
	dock.add_child(line)
	for item: Array in DOCK:
		var b := Look.button(item[1], Data.CREAM, _pick_tab.bind(item[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = load("res://art/%s.svg" % item[2])
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		Look.paint(b, Data.CREAM, 26, 3)
		line.add_child(b)
		var dot := Look.card(Data.PINK_DEEP, 7, 0, 0)
		dot.custom_minimum_size = Vector2(13, 13)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.position += Vector2(-18, 3)
		_dots[item[0]] = dot
	return dock


func _build_panel() -> Control:
	var panel := Look.card(PANEL, 26, 12, 8)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = panel
	_basket_offered = false
	var all := Look.vbox(10)
	panel.add_child(all)
	var header := Look.hbox()
	_title_label = Look.label("", "big", Data.INK, true)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_title_label.gui_input.connect(_swipe)
	header.add_child(_title_label)
	header.add_child(_mute)
	header.add_child(Look.round_button("icons/close", close_sheet, "Close"))
	all.add_child(header)
	all.add_child(_details)

	var bulk_line := Look.hbox(6)
	bulk_line.add_child(Look.label("Buy", "small", Data.INK_SOFT, true))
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
		b.custom_minimum_size = Vector2(64, 44 if Look.compact else 32)
		b.add_theme_font_size_override("font_size", Look.size("small"))
		bulk_line.add_child(b)
	bulk_line.add_child(Look.spacer())
	_arrange_button = Look.button("Arrange", Data.LILAC, func() -> void: action.emit("arrange", "", 1))
	_arrange_button.custom_minimum_size = Vector2(0, 44 if Look.compact else 32)
	_arrange_button.add_theme_font_size_override("font_size", Look.size("small"))
	_arrange_button.icon = load("res://art/icons/move.svg")
	_arrange_button.expand_icon = true
	_arrange_button.custom_minimum_size.x = 122 if Look.compact else 104
	_arrange_button.tooltip_text = "Move your home items around"
	Look.paint(_arrange_button, Data.BUTTER, 12, 6)
	bulk_line.add_child(_arrange_button)
	all.add_child(bulk_line)
	_bulk_line = bulk_line

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.scroll_deadzone = 12
	all.add_child(_scroll)
	_list = Look.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)
	return panel


func _build_overlays() -> void:
	_hint = Look.card(Color(1, 1, 1, 0.92), 16, 10, 4)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_text = Look.label("", "body", Data.INK, true)
	_hint_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_child(_hint_text)
	_hint.visible = false
	_root.add_child(_hint)

	_frenzy = Look.card(Color(1, 1, 1, 0.92), 16, 8, 4)
	_frenzy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Look.hbox(10)
	line.add_child(Look.label("Hearts x%d" % int(Data.FRENZY_MULT), "body", Color8(176, 112, 24), true))
	_frenzy_bar = Look.bar(Color8(250, 196, 82), 14)
	_frenzy_bar.custom_minimum_size.x = 150
	line.add_child(_frenzy_bar)
	_frenzy.add_child(line)
	_frenzy.visible = false
	_root.add_child(_frenzy)
	_build_bubbles()


## The bubble wand waits in the corner of the garden; the streak shows while bubbles fly.
func _build_bubbles() -> void:
	_wand = Look.round_button("icons/bubbles", func() -> void: action.emit("bubbles", "", 1), "Bubble time")
	Look.paint(_wand, Color(1, 1, 1, 0.94), 22, 0)
	_wand.size = _wand.custom_minimum_size * 1.25
	_wand.custom_minimum_size = _wand.size
	var icon: TextureRect = _wand.get_node("Icon")
	icon.position = _wand.size * 0.14
	icon.size = _wand.size * 0.72
	_wand.position = Vector2(free_rect.end.x - _wand.size.x - 4.0, free_rect.end.y - _wand.size.y - 8.0)
	_wand.visible = false
	_root.add_child(_wand)

	_streak = Look.card(Color(1, 1, 1, 0.92), 18, 10, 4)
	_streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Look.hbox(8)
	line.add_child(Look.icon("icons/bubbles", 28))
	_streak_text = Look.label("", "title", Data.INK, true)
	line.add_child(_streak_text)
	_streak.add_child(line)
	_streak.visible = false
	_root.add_child(_streak)


func show_bubbles(unlocked: bool, show: Bubbles, rest: float) -> void:
	if show.running and _activity != "bubbles":
		show_activity("bubbles")
	elif not show.running and _activity == "bubbles":
		show_activity("")
	_wand.visible = unlocked and _dock.visible
	if _bubble_button:
		_bubble_button.disabled = not unlocked or rest > 0.0
		_bubble_button.text = "Bubble time" if unlocked else "Bubble time · Level %d" % Data.BUBBLE_UNLOCK
		if rest > 0.0:
			_bubble_button.text = "Bubble wand refilling"
	_wand.disabled = rest > 0.0
	# The bubbles slowly come back into view. No countdown: there is nothing to hurry for.
	(_wand.get_node("Icon") as TextureRect).modulate.a = 1.0 if rest <= 0.0 else 0.15 + 0.4 * (1.0 - rest / Data.BUBBLE_REST)
	_wand.tooltip_text = "Bubble time" if rest <= 0.0 else "The bubble wand is refilling"
	_wand.accessibility_name = _wand.tooltip_text
	_streak.visible = show.running
	if show.running:
		_streak_text.text = str(show.count) if show.combo < 3 else "%d   streak %d" % [show.count, show.combo]
		_streak.reset_size()
		_streak.position = _hud.position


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
			Look.paint(b, Data.MINT if amount == selected else Color8(240, 234, 246), 12, 4)


func _fill_list() -> void:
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
	_title_label.text = "Basket" if _arranging else TITLES[tab]
	_details.visible = tab == "stats"
	_mute.visible = tab == "menu"
	_bulk_line.visible = tab in ["decor", "snack"] and not _arranging
	_arrange_button.visible = tab == "decor"
	_paint_bulk()
	match tab:
		"stats":
			_list.add_child(Look.button("Care for " + _st.name, Data.MINT, _pick_tab.bind("care")))
			return
		"menu":
			_list.add_child(Look.button("Journal", Data.MINT, open_journal))
			_list.add_child(Look.button("Settings", Data.LILAC, _open.bind("settings")))
			return
		"play":
			_bubble_button = Look.button("Bubble time", Data.SKY, func() -> void: action.emit("bubbles", "", 1))
			_bubble_button.disabled = _st.best_level < Data.BUBBLE_UNLOCK
			_list.add_child(_bubble_button)
			_list.add_child(Look.button("Firefly Trail", Data.BUTTER, func() -> void: action.emit("trail", "", 1)))
			_list.add_child(Look.wrapped("Draw a glowing path and let %s follow the lights." % _st.name))
			return
		"care", "shed":
			var pages := Look.hbox()
			for page: String in ["care", "shed"]:
				var b := Look.button("Care" if page == "care" else "Wardrobe & Shed", Data.MINT if page == tab else Color.WHITE, _pick_tab.bind(page))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pages.add_child(b)
			_list.add_child(pages)
	if tab == "shed":
		_fill_wardrobe()
		return
	if tab == "decor":
		if _arranging:
			_fill_arrange()
			return
		_fill_size()
	var table: Array[Dictionary] = {"snack": Data.SNACKS, "decor": Data.DECOR, "care": Data.CARE}[tab]
	for item in table:
		var row := ShopRow.new()
		row.setup(tab, item)
		row.pressed.connect(func() -> void: action.emit(row.kind, row.row.key, row.count()))
		_list.add_child(row)
		_rows.append(row)
	_more = Look.label("", "small", Data.INK_SOFT)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more.custom_minimum_size.y = 34
	_more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_list.add_child(_more)


# --- home ---------------------------------------------------------------------------------------


## How big the terrarium is, and what the next size takes.
func _fill_size() -> void:
	var card := Look.card(Color.WHITE, 18, 10, 0)
	var line := Look.hbox(10)
	card.add_child(line)
	_size_note = Look.label("", "small", Data.INK, true)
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
	(_panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Data.MINT.lightened(0.3) if on else PANEL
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
	top.add_child(Look.label("Arrange", "title", Data.INK, true))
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
	var tidy := Look.button("Reset the arrangement", Color.WHITE, func() -> void: pass)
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
	v.add_child(Look.label("Shed Skin", "title", Data.INK, true))
	v.add_child(Look.wrapped(
		"At Lv %d Snek can shed. Snek becomes tiny and the home resets, but Snek keeps Shimmer Scales: +5%% hearts each, forever.%s".replace("Snek", _st.name) % [_st.shed_level(), " Every shed reveals a new skin." if _st.sheds < Data.SHED_SKINS - 1 else ""]))
	var have := Look.hbox(6)
	have.add_child(Look.icon("icons/scale", 28))
	_shed_scales = Look.label("", "body", Data.INK, true)
	have.add_child(_shed_scales)
	v.add_child(have)
	_shed_button = Look.button("", Data.BUTTER, _press_shed)
	v.add_child(_shed_button)
	_list.add_child(card)

	var skins := _wardrobe_card("Skins", "Some arrive when %s sheds, others are earned by playing." % _st.name)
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

	var hats := _wardrobe_card("Hats", "Some hats are earned by playing, others cost scales. Spending scales never lowers their heart bonus.")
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
	var v := Look.vbox(8)
	card.add_child(v)
	v.add_child(Look.label(title, "title", Data.INK, true))
	if note != "":
		v.add_child(Look.wrapped(note))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	_list.add_child(card)
	return grid


func _tile_button(text: String, chosen: bool, enabled: bool) -> Button:
	var b := Button.new()
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(0, 142 if Look.compact else 124)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = text
	Look.paint(b, Data.LILAC if chosen else Color8(248, 244, 250) if enabled else Color8(242, 238, 244), 16, 0)
	Look.springy(b)
	var v := Look.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	b.add_child(v)
	var l := Look.label(text, "tiny", Data.INK if enabled else Data.INK_SOFT, true)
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
	_frenzy.visible = _st.frenzy_left > 0.0 and _dock.visible
	_frenzy_bar.value = _st.frenzy_left / Data.FRENZY_SECONDS
	if _shed_confirm > 0.0:
		_shed_confirm -= delta
		if _shed_confirm <= 0.0:
			refresh(true)
	_tick -= delta
	if _tick <= 0.0:
		refresh()
	_float(_hint, free_rect.end.y - 14.0, 1.0)
	_float(_frenzy, free_rect.end.y - (70.0 if _hint.visible or _streak.visible else 14.0), 1.0)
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
	_rate.text = "+%s per sec" % Num.short(rate)
	_rate.add_theme_color_override("font_color", Color8(176, 112, 24) if _st.frenzy_left > 0.0 else Data.INK_SOFT)
	_level.text = "Lv. %d" % _st.level
	_xp_text.text = "%s / %s" % [Num.short(_st.xp), Num.short(Data.xp_needed(_st.level))]
	_mood.tooltip_text = "Mood bonus x%.2f" % _st.mood_mult()
	(_mute.get_node("Icon") as TextureRect).texture = load("res://art/icons/%s.svg" % ("mute" if Sfx.muted else "sound"))
	_name_label.text = _st.name
	for key: String in _dots:
		_dots[key].visible = _news(key)
	# Show what is unlocked plus the next two surprises, not a wall of question marks.
	var teasers := 0
	for row in _rows:
		if _st.level < row.row.unlock:
			teasers += 1
		row.visible = teasers <= 2
		row.refresh(_st, _feeding, _snack_bulk if tab == "snack" else bulk)
	if _more:
		_more.visible = teasers > 2
		_more.text = "%d more surprises as %s grows" % [teasers - 2, _st.name]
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
		"care":
			return _st.shed_gain() > 0 or Data.CARE.any(func(c: Dictionary) -> bool:
				return _st.level >= c.unlock and _st.care[c.key] == 0 and _st.hearts >= c.cost)
	return _st.wish != "" and _feeding.denial(_st.wish) == ""


func _refresh_shed() -> void:
	_shed_scales.text = "%d scales to spend   x%.2f hearts" % [_st.scales_free(), _st.scale_mult()]
	var gain := _st.shed_gain()
	if gain == 0:
		_shed_button.text = "Grow %s to Lv %d first" % [_st.name, _st.shed_level()]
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
	if _arranging:
		text = "Drag a piece to move it" if _arrange_hint and not _st.home_pieces().is_empty() else ""
	elif _st.sheds == 0:
		if _st.pets < 5:
			text = ("Tap or stroke %s to give pets" if touch else "Click or stroke %s to give pets") % _st.name
		elif _st.snacks_eaten == 0 and _feeding.snacks.is_empty():
			text = ("Buy %s a Strawberry" if _st.hearts >= 10.0 else "Pet %s for a few more hearts") % _st.name
		elif _st.snacks_eaten > 0 and _st.stat("decor") == 0.0:
			text = "Home items earn hearts on their own"
		elif _st.snacks_eaten > 0 and _st.level < 3:
			text = "Snacks help %s grow" % _st.name
	_hint.visible = text != "" and _activity == "" and not sheet_open
	_hint_text.text = text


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
	_float(_toast, free_rect.position.y + 12.0, 0.0)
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
	var card := Look.card(Data.CREAM, 28, 18, 14)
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
			want = Vector2(620, 640)
			_title(body, "Journal")
			_fill_journal(body)
		"settings":
			want = Vector2(540, 620)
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
	line.add_child(Look.label(text, "big", Data.INK, true))
	line.add_child(Look.spacer())
	var x := Look.round_button("icons/close", close_modal, "Close")
	Look.paint(x, Color.WHITE)
	line.add_child(x)
	body.add_child(line)


func _fill_welcome(body: VBoxContainer) -> void:
	for l: Label in [
		Look.label("Welcome back!", "huge", Data.INK, true),
		Look.wrapped("%s kept the home cozy for %s." % [_st.name, Num.span(_welcome.x)], "body"),
	]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(l)
	var line := Look.hbox(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(Look.icon("icons/heart", 44))
	line.add_child(Look.label("+" + Num.short(_welcome.y), "huge", Data.INK, true))
	body.add_child(line)
	body.add_child(Look.button("Hi, %s!" % _st.name, Data.PINK, close_modal))


func _fill_journal(body: VBoxContainer) -> void:
	var tabs := Look.hbox(6)
	for page: Array in [["snacks", "Snacks"], ["critters", "Critters"], ["badges", "Badges"]]:
		var b := Look.button(page[1], Data.LILAC if page[0] == _journal_tab else Color.WHITE, open_journal.bind(page[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	body.add_child(tabs)
	var bonus := (_st.collection_mult() - 1.0) * 100.0
	body.add_child(Look.wrapped("Stars and badges add up: +%d%% hearts so far." % roundi(bonus), "body"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := Look.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	match _journal_tab:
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
			for c in Data.CRITTERS:
				var met: int = _st.critters[c.key]
				var likes := "Likes %s x%d" % [Data.find(Data.DECOR, c.needs).name, c.count]
				var entry := _entry("critters/" + c.key, c.name if met > 0 else "???", c.blurb.replace("Snek", _st.name) if met > 0 else likes + (", after dark" if c.night else ""), met > 0)
				if met > 0:
					entry.add_child(Look.label("x%d" % met, "title", Data.LILAC_DEEP, true))
				list.add_child(entry.get_parent())
		"badges":
			for a in Data.ACHIEVEMENTS:
				var done: bool = _st.achievements[a.key] > 0
				var entry := _entry("icons/badge", a.name, a.blurb.replace("Snek", _st.name), done)
				var progress := "Done" if done else "%s / %s" % [Num.short(minf(_st.stat(a.stat), a.goal)), Num.short(a.goal)]
				entry.add_child(Look.label(progress, "small", Data.MINT_DEEP if done else Data.INK_SOFT, true))
				list.add_child(entry.get_parent())


func _entry(art: String, name_text: String, note: String, known: bool) -> HBoxContainer:
	var card := Look.card(Color.WHITE if known else Color8(247, 241, 245), 16, 10, 0)
	var line := Look.hbox(10)
	card.add_child(line)
	var i := Look.icon(art, 48)
	if not known:
		i.modulate = Color(0.45, 0.38, 0.48, 0.32)
	line.add_child(i)
	var words := Look.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Look.label(name_text, "body", Data.INK if known else Data.INK_SOFT, true))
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

	var naming := Look.card(Color.WHITE, 18, 14, 0)
	var who := Look.hbox(12)
	who.add_child(Look.label("Name", "body", Data.INK, true))
	var field := LineEdit.new()
	field.text = _st.name
	field.max_length = Data.NAME_LENGTH
	field.select_all_on_focus = true
	field.accessibility_name = "Your snake's name"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 48 if Look.compact else 38
	field.text_changed.connect(func(t: String) -> void: action.emit("name", t, 1))
	who.add_child(field)
	naming.add_child(who)
	list.add_child(naming)

	var feel := Look.card(Color.WHITE, 18, 14, 0)
	var v := Look.vbox(10)
	feel.add_child(v)
	list.add_child(feel)
	_slider(v, "Music", Prefs.music, func(x: float) -> void: Prefs.music = x)
	_slider(v, "Sounds", Prefs.sound, func(x: float) -> void: Prefs.sound = x)
	if DisplayServer.is_touchscreen_available():
		_switch(v, "Vibration", Prefs.haptics, func(on: bool) -> void: Prefs.haptics = on)
	_switch(v, "Reduced motion", Prefs.calm, func(on: bool) -> void: Prefs.calm = on)

	var keep := Look.card(Color.WHITE, 18, 14, 0)
	var k := Look.vbox(8)
	keep.add_child(k)
	list.add_child(keep)
	k.add_child(Look.label("Backup code", "title", Data.INK, true))
	k.add_child(Look.wrapped("Copy this code somewhere safe, or paste one to continue on this device."))
	var code := TextEdit.new()
	code.custom_minimum_size.y = 84
	code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	code.placeholder_text = "Paste a code here"
	code.add_theme_font_size_override("font_size", Look.size("small"))
	k.add_child(code)
	var line := Look.hbox(8)
	var copy := Look.button("Copy my code", Data.MINT, func() -> void:
		action.emit("backup", "", 1)
		code.text = backup_text
		code.select_all()
		DisplayServer.clipboard_set(backup_text)
		toast("Backup code copied", Data.MINT))
	var load_code := Look.button("Load this code", Data.SKY, func() -> void: import_requested.emit(code.text))
	for b: Button in [copy, load_code]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(b)
	k.add_child(line)

	var present := Look.card(Color.WHITE, 18, 14, 0)
	var g := Look.vbox(8)
	present.add_child(g)
	list.add_child(present)
	g.add_child(Look.label("Gift code", "title", Data.INK, true))
	g.add_child(Look.wrapped("Did someone give you a code? Type it here to open your gift."))
	var row := Look.hbox(8)
	var gift := LineEdit.new()
	gift.placeholder_text = "Code"
	gift.max_length = 40
	gift.accessibility_name = "Gift code"
	gift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift.custom_minimum_size.y = 48 if Look.compact else 38
	gift.text_submitted.connect(func(code_text: String) -> void: action.emit("code", code_text, 1))
	row.add_child(gift)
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
	var licenses := Look.button("Licenses", Color.WHITE, func() -> void:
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


func _slider(into: VBoxContainer, text: String, value: float, on_change: Callable) -> void:
	var line := Look.hbox(12)
	var l := Look.label(text, "body", Data.INK, true)
	l.custom_minimum_size.x = 80
	line.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.accessibility_name = text
	s.custom_minimum_size.y = 44 if Look.compact else 32
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(x: float) -> void:
		on_change.call(x)
		Prefs.save_all())
	line.add_child(s)
	into.add_child(line)


func _switch(into: VBoxContainer, text: String, on: bool, on_change: Callable) -> void:
	var line := Look.hbox(12)
	line.add_child(Look.label(text, "body", Data.INK, true))
	line.add_child(Look.spacer())
	var b := Look.button("", Data.MINT, func() -> void: pass)
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size.x = 76
	var show_state := func(x: bool) -> void:
		b.text = "On" if x else "Off"
		b.accessibility_name = "%s, %s" % [text, b.text]
		Look.paint(b, Data.MINT if x else Color8(240, 234, 246), 14, 6)
	show_state.call(on)
	b.toggled.connect(func(x: bool) -> void:
		show_state.call(x)
		on_change.call(x)
		Prefs.save_all())
	line.add_child(b)
	into.add_child(line)
