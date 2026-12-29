class_name ShopRow
extends Button
## One thing to buy: a snack, a decor piece or a care upgrade.

const TINTS := {
	"snack": Color8(255, 234, 239), "decor": Color8(224, 244, 231), "care": Color8(238, 230, 252),
}

var kind: String
var row: Dictionary
var _icon: TextureRect
var _lock: Label
var _tile: PanelContainer
var _name: Label
var _blurb: Label
var _badge: Label
var _pill: PanelContainer
var _pill_box: StyleBoxFlat
var _pill_heart: TextureRect
var _price: Label
var _open := -1  ## last drawn lock state, so styles only change when it does
var _count := 1


func setup(p_kind: String, p_row: Dictionary) -> void:
	kind = p_kind
	row = p_row
	mouse_filter = Control.MOUSE_FILTER_PASS  # lets a finger scroll the list from a row
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = 96 if Look.compact else 82
	Look.springy(self)

	var line := Look.hbox(12)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 10
	line.offset_right = -12
	add_child(line)

	var px := 68.0 if Look.compact else 60.0
	_tile = Look.card(TINTS[kind], 16, 5, 0)
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile.custom_minimum_size = Vector2(px, px)
	_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon = Look.icon(_art(), px - 10)
	_lock = Look.label("?", "big", Data.INK_SOFT, true)
	_lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tile.add_child(_icon)
	_tile.add_child(_lock)
	line.add_child(_tile)

	var words := Look.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	var top := Look.hbox(6)
	_name = Look.label(row.name, "title", Data.INK, true)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(_name)
	_pill = PanelContainer.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill_box = Look.box(Data.MINT, 13)
	_pill_box.content_margin_left = 9
	_pill_box.content_margin_right = 11
	_pill_box.content_margin_top = 2
	_pill_box.content_margin_bottom = 2
	_pill.add_theme_stylebox_override("panel", _pill_box)
	var money := Look.hbox(4)
	_pill_heart = Look.icon("icons/heart", 18)
	_price = Look.label("", "body", Data.INK, true)
	money.add_child(_pill_heart)
	money.add_child(_price)
	_pill.add_child(money)
	top.add_child(_pill)
	words.add_child(top)
	_blurb = Look.label("", "small", Data.INK_SOFT)
	_blurb.clip_text = true
	_blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_blurb)
	_badge = Look.label("", "small", Data.LILAC_DEEP if kind == "care" else Data.MINT_DEEP, true)
	_badge.clip_text = true
	words.add_child(_badge)


func _art() -> String:
	if kind == "snack":
		return "snacks/" + row.key
	if kind == "decor":
		return "decor/" + row.key
	return "decor/bowl" if row.key == "bowl" else "icons/" + row.key


## `bulk` is 1, 10 or 0 for as many as possible.
func refresh(st: GameState, feeding: Feeding, bulk: int) -> void:
	var open: bool = st.level >= row.unlock
	if int(open) != _open:
		_open = int(open)
		_icon.visible = open
		_lock.visible = not open
		_pill.visible = open
		_badge.visible = open
		_name.text = row.name if open else "???"
		_blurb.text = row.blurb.replace("Snek", st.name) if open else "%s needs to reach Lv %d" % [st.name, row.unlock]
		_name.add_theme_color_override("font_color", Data.INK if open else Data.INK_SOFT)
		Look.paint(self, Color.WHITE if open else Color8(246, 241, 247), 18, 0)
		(_tile.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = TINTS[kind] if open else Color8(234, 228, 238)
	if not open:
		accessibility_name = "Locked until level %d" % row.unlock
		return
	var cost := 0.0
	var stop := ""  # replaces the price when buying is impossible, whatever the bank holds
	match kind:
		"snack":
			var available := feeding.available(row.key)
			_count = maxi(1, available if bulk == 0 else mini(bulk, available))
			cost = row.cost * _count
			if feeding.denial(row.key) == "cap":
				stop = "Busy!"
			elif feeding.denial(row.key) == "full":
				stop = "Full!"
			var wished: bool = st.wish == row.key
			_badge.text = "+%s growth" % Num.short(row.xp + (Data.snack(st.best_snack()).xp * Data.WISH_BONUS if wished else 0.0))
			if _count > 1:
				_badge.text += " each   ×%d" % _count
			if wished:
				_badge.text += "   %s's wish!" % st.name
			_badge.add_theme_color_override("font_color", Data.PINK_DEEP.darkened(0.1) if wished else Data.MINT_DEEP)
		"decor":
			_count = bulk if bulk > 0 else st.decor_affordable(row.key)
			cost = st.decor_cost(row.key, _count)
			var many := "  (buy %d)" % _count if _count > 1 else ""
			_badge.text = "x%d   +%s/s each%s" % [st.decor[row.key], Num.short(row.rate * st.mult(false)), many]
		"care":
			cost = st.care_cost(row.key)
			if st.care_maxed(row.key):
				stop = "MAX"
			_badge.text = "Lv %d/%d" % [st.care[row.key], row.max]
	var can := stop == "" and st.hearts >= cost
	_price.text = stop if stop != "" else Num.short(cost)
	_pill_heart.visible = stop == ""
	_pill_box.bg_color = Data.MINT if can else Data.DISABLED
	_price.add_theme_color_override("font_color", Data.INK if can else Data.INK_SOFT)
	accessibility_name = "%s, %s. %s" % [row.name, _price.text, _badge.text]


## How many a press buys right now.
func count() -> int:
	return _count
