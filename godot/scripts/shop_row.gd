class_name ShopRow
extends Button
## One thing to buy: a snack, a decor piece or a care upgrade.

var kind: String
var row: Dictionary
var _icon: TextureRect
var _name: Label
var _blurb: Label
var _badge: Label
var _pill: PanelContainer
var _pill_box: StyleBoxFlat
var _pill_heart: TextureRect
var _price: Label
var _open := -1
var _count := 1


func setup(p_kind: String, p_row: Dictionary, tile: bool) -> void:
	kind = p_kind
	row = p_row
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tile:
		custom_minimum_size.y = 276 if Look.compact else 234
	else:
		custom_minimum_size.y = 154 if Look.compact else 132
	Look.springy(self)
	var content: BoxContainer = Look.vbox(4) if tile else Look.hbox(10)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_icon = Look.icon(_art(), 94 if Look.compact else 78)
	content.add_child(_icon)
	var words := Look.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(words)
	_name = Look.label(row.name, "body", Look.ink, true)
	_blurb = Look.label("", "tiny", Look.soft)
	_badge = Look.label("", "small", Look.green, true)
	for l: Label in [_name, _blurb, _badge]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if tile else HORIZONTAL_ALIGNMENT_LEFT
		l.clip_text = tile
		l.autowrap_mode = TextServer.AUTOWRAP_OFF if tile else TextServer.AUTOWRAP_WORD_SMART
		words.add_child(l)
	_pill = Look.card(Data.MINT, 22, 5, 0)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pill_box = _pill.get_theme_stylebox("panel")
	_pill_box.content_margin_left = 10
	_pill_box.content_margin_right = 10
	var money := Look.hbox(5)
	money.alignment = BoxContainer.ALIGNMENT_CENTER
	_pill_heart = Look.icon("icons/heart", 26)
	_price = Look.label("", "body", Data.INK, true)
	money.add_child(_pill_heart)
	money.add_child(_price)
	_pill.add_child(money)
	content.add_child(_pill)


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
		_icon.texture = load("res://art/%s.svg" % (_art() if open else "icons/lock"))
		_pill.visible = open
		_badge.visible = open
		_name.text = row.name if open else "Next surprise"
		_blurb.text = row.blurb.replace("Snek", st.name) if open else "Unlocks at level %d" % row.unlock
		_name.add_theme_color_override("font_color", Look.ink if open else Look.soft)
		var surface := Look.paper
		if kind == "snack":
			surface = surface.lerp(row.color, 0.10)
		Look.paint(self, surface if open else Look.inset, 30, 0)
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
			var growth: float = row.xp * _count + (Data.snack(st.best_snack()).xp * Data.WISH_BONUS if wished else 0.0)
			_blurb.text = "+%d%% tummy" % mini(100, row.fill * _count)
			if wished:
				_blurb.text += " · Wish!"
			_badge.text = "+%s growth" % Num.short(growth)
			_badge.add_theme_color_override("font_color", Look.rose if wished else Look.green)
		"decor":
			_count = bulk if bulk > 0 else st.decor_affordable(row.key)
			cost = st.decor_cost(row.key, _count)
			_blurb.text = "%d owned" % st.decor[row.key]
			_badge.text = "+%s hearts/s" % Num.short(row.rate * st.mult(false) * _count)
		"care":
			cost = st.care_cost(row.key)
			if st.care_maxed(row.key):
				stop = "MAX"
			_badge.text = "Level %d of %d" % [st.care[row.key], row.max]
	var can := stop == "" and st.hearts >= cost
	_price.text = stop if stop != "" else Num.short(cost)
	if stop == "" and _count > 1:
		_price.text += " for %d" % _count
	_pill_heart.visible = stop == ""
	_pill_box.bg_color = Data.MINT if can else Look.inset
	_price.add_theme_color_override("font_color", Data.INK if can else Look.soft)
	accessibility_name = "%s, %s. %s, %s" % [row.name, _price.text, _blurb.text, _badge.text]


## How many a press buys right now.
func count() -> int:
	return _count
