class_name Look
extends RefCounted
## The interface's fonts, sizes and box styles.
##
## Two size sets: `compact` is for phones, whose short side is 540 units (about 360 dp),
## so the smallest text there, 20 units, lands at about 13 dp.

const SIZES := {
	false: {tiny = 16, small = 18, body = 20, title = 24, big = 31, huge = 38},
	true: {tiny = 20, small = 21, body = 24, title = 27, big = 36, huge = 42},
}

# Menu surfaces are independent of the garden's day and night cycle.
static var ink: Color:
	get: return Color("fff3DC") if Prefs.dark else Color("483544")
static var soft: Color:
	get: return Color("c3c7e4") if Prefs.dark else Color("705865")
static var paper: Color:
	get: return Color("313855") if Prefs.dark else Color("fffaf0")
static var sheet: Color:
	get: return Color("20263e") if Prefs.dark else Color("fae9d2")
static var inset: Color:
	get: return Color("414967") if Prefs.dark else Color("f3dfcb")
static var green: Color:
	get: return Color("a3eccd") if Prefs.dark else Color("25694e")
static var plum: Color:
	get: return Color("dcc3ff") if Prefs.dark else Color("72479b")
static var rose: Color:
	get: return Color("ffb9cc") if Prefs.dark else Color("9d335d")


static func tint(pastel: Color) -> Color:
	return sheet.lerp(pastel, 0.22) if Prefs.dark else pastel


static var compact := false
static var regular: FontVariation
static var bold: FontVariation


static func fonts() -> void:
	if regular:
		return
	var base: Font = load("res://fonts/Fredoka.ttf")
	var wght := TextServerManager.get_primary_interface().name_to_tag("wght")
	regular = FontVariation.new()
	regular.base_font = base
	regular.variation_opentype = {wght: 450}
	bold = FontVariation.new()
	bold.base_font = base
	bold.variation_opentype = {wght: 600}


static func size(name: String) -> int:
	return SIZES[compact][name]


static func box(color: Color, radius := 18, pad := 0, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.set_content_margin_all(pad)
	if shadow > 0:
		s.shadow_color = Color(0.36, 0.24, 0.36, 0.16)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.5)
	return s


static func theme() -> Theme:
	fonts()
	var t := Theme.new()
	t.default_font = regular
	t.default_font_size = size("body")
	t.set_color("font_color", "Label", ink)
	var focus := box(Color.TRANSPARENT, 18)
	focus.set_border_width_all(3)
	focus.border_color = Data.LILAC_DEEP
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("focus", "HSlider", focus)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", ink)
	t.set_color("font_disabled_color", "Button", soft)
	t.set_stylebox("background", "ProgressBar", box(Color("5f5477") if Prefs.dark else Color("dbcee6"), 8))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var grab := box(Color("a397cb") if Prefs.dark else Color("d59f87"), 4)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", box(Color(Data.LILAC, 0.18), 4))
	for s: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", grab)
	var track := box(Color("5f5477") if Prefs.dark else Color("dbcee6"), 6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(Data.PINK, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(Data.PINK, 6))
	for s: String in ["grabber", "grabber_highlight"]:
		t.set_icon(s, "HSlider", load("res://art/icons/knob.svg"))
	var edit := box(inset, 12, 10)
	edit.set_border_width_all(2)
	edit.border_color = Data.LILAC
	for kind: String in ["TextEdit", "LineEdit"]:
		t.set_stylebox("normal", kind, edit)
		t.set_stylebox("read_only", kind, edit)
		t.set_stylebox("focus", kind, focus)
		t.set_color("font_color", kind, ink)
		t.set_color("font_readonly_color", kind, ink)
		t.set_color("font_placeholder_color", kind, soft)
		t.set_color("caret_color", kind, ink)
		t.set_color("selection_color", kind, tint(Data.LILAC))
	return t


# --- small builders ------------------------------------------------------------------


static func label(text: String, size_name := "body", color := Color.TRANSPARENT, heavy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size(size_name))
	l.add_theme_color_override("font_color", ink if color == Color.TRANSPARENT else color)
	if heavy:
		l.add_theme_font_override("font", bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrapped(text: String, size_name := "small", color := Color.TRANSPARENT) -> Label:
	var l := label(text, size_name, soft if color == Color.TRANSPARENT else color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func icon(path: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://art/%s.svg" % path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func paint(b: Button, color: Color, radius := 16, pad := 10) -> void:
	# Pastel action buttons keep dark lettering in both palettes.
	var foreground := Color("483544") if color.get_luminance() > 0.45 else Color("fff9ec")
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, foreground)
	b.add_theme_stylebox_override("normal", box(color, radius, pad))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.09), radius, pad))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.06), radius, pad))
	b.add_theme_stylebox_override("hover_pressed", box(color.darkened(0.06), radius, pad))
	b.add_theme_stylebox_override("disabled", box(inset, radius, pad))


static func button(text: String, color: Color, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", size("body"))
	b.custom_minimum_size.y = 70 if compact else 54
	paint(b, color)
	springy(b)
	b.pressed.connect(on_press)
	return b


static func round_button(art: String, on_press: Callable, tip: String) -> Button:
	var px := 66.0 if compact else 52.0
	var b := button("", Color("ffedcd"), on_press)
	paint(b, Color("ffedcd"), 36, 0)
	b.custom_minimum_size = Vector2(px, px)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = tip
	b.accessibility_name = tip
	var i := icon(art, px * 0.56)
	i.position = Vector2.ONE * px * 0.22
	i.size = Vector2.ONE * px * 0.56
	i.name = "Icon"
	b.add_child(i)
	return b


## Buttons sink when pressed and bounce back.
static func springy(b: Control) -> void:
	var to := func(v: float, seconds: float, trans: Tween.TransitionType) -> void:
		if not b.is_inside_tree():
			return
		b.pivot_offset = b.size * 0.5
		var tween := b.create_tween()
		tween.tween_property(b, "scale", Vector2(v, v), seconds).set_trans(trans).set_ease(Tween.EASE_OUT)
	b.button_down.connect(to.bind(0.95, 0.07, Tween.TRANS_QUAD))
	b.button_up.connect(to.bind(1.0, 0.28, Tween.TRANS_BACK))


static func bar(color: Color, height := 14.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.0
	p.custom_minimum_size = Vector2(60, height)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("fill", box(color, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func hbox(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func vbox(gap := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func card(color := Color.TRANSPARENT, radius := 20, pad := 14, shadow := 4) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(paper if color == Color.TRANSPARENT else color, radius, pad, shadow))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
