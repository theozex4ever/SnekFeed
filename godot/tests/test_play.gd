extends "res://tests/suite.gd"
## Boots the real scene headlessly and plays it the way a person would.

const SAVE := "user://test_play/save.json"

var game: Node


func boot(prepare := Callable()) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in DirAccess.get_files_at(SAVE.get_base_dir()):
		DirAccess.remove_absolute(SAVE.get_base_dir().path_join(f))
	if prepare.is_valid():
		var st := GameState.new()
		prepare.call(st)
		SaveStore.new(SAVE).write(st, st.saved_at)
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = SAVE
	game.legacy_saves.clear()
	tree.root.add_child(game)
	await tree.process_frame


func close() -> void:
	game.queue_free()
	await tree.process_frame
	await tree.process_frame


## Run the real frame function quickly instead of waiting in real time.
func play(seconds: float) -> void:
	for i in int(seconds * 30.0):
		for f: Food in game.garden.foods.values():
			f._process(1.0 / 30.0)
		game._process(1.0 / 30.0)


func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		game._unhandled_input(e)


func on_screen(p: Vector2) -> Vector2:
	return p * game.garden.scale + game.garden.position


## Pick up the piece at one screen position and let go at another, like a finger would.
func drag(from: Vector2, to: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	game._unhandled_input(down)
	for i in 5:
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, (i + 1) / 5.0)
		game._input(m)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	game._input(up)


func on_snek() -> Vector2:
	return game.garden.snek.head() * game.garden.scale + game.garden.position


func row(key: String) -> ShopRow:
	for r: ShopRow in game.ui._rows:
		if r.row.key == key:
			return r
	return null


func test_first_minutes() -> void:
	await boot()
	eq(game.state.hearts, 0.0, "starts empty")
	for i in 12:
		click(on_snek())
	ok(game.state.pets == 12 and game.state.hearts > 10.0, "petting earns")
	eq(game.state.achievements.pets1, 1, "first badge")
	row("berry").pressed.emit()
	eq(game.feeding.snacks.size(), 1, "strawberry ordered through the shop")
	play(20.0)
	eq([game.state.snacks_eaten, game.feeding.snacks.size(), game.garden.foods.size()], [1, 0, 0], "Snek found and ate it")
	eq(game.state.eaten.berry, 1, "journal")
	await close()


func test_stroking_pets() -> void:
	await boot()
	var at := on_snek()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at
	game._unhandled_input(down)
	for i in 40:
		var m := InputEventMouseMotion.new()
		m.position = at + Vector2(6.0 * (i % 2), 0)
		game._unhandled_input(m)
		game._stroke_rest = 0.0
	ok(game.state.pets >= 4, "stroking keeps petting: %d" % game.state.pets)
	await close()


func test_rubbing_very_fast_pets_at_a_steady_pace() -> void:
	await boot()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = on_snek()
	game._unhandled_input(down)
	var before: int = game.state.pets
	for frame in 120:
		for i in 8:
			var m := InputEventMouseMotion.new()
			m.position = on_snek() + Vector2(30.0 * (i % 2), 0)
			game._unhandled_input(m)
		game._process(1.0 / 60.0)
	var pets: int = game.state.pets - before
	ok(pets >= 15 and pets <= 21, "two seconds of rubbing give about twenty pets: %d" % pets)
	ok(Sfx.purring, "and a purr")
	click(Vector2(-500, -500))  # lift the finger
	await close()


func test_every_tab_purchase_and_dialog() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 36
		st.hearts = 1e13
		st.scales = 100
		st.sheds = 2
		st.tummy = 0.0)
	for tab: String in ["decor", "care"]:
		game.ui._pick_tab(tab)
		for r: ShopRow in game.ui._rows:
			r.pressed.emit()
	for d in Data.DECOR:
		eq(game.state.decor[d.key], 1, "bought " + d.key)
		eq(game.garden.shown(d.key).size(), 1, "drawn " + d.key)
	ok(game.garden.pieces.has(Plot.BOWL), "bowl appears")
	game.ui.bulk = 10
	game.ui._pick_tab("decor")
	game.ui.refresh(true)
	row("pebble").pressed.emit()
	eq(game.state.decor.pebble, 11, "ten at once")
	game.ui._pick_tab("shed")
	game.ui.action.emit("hat", "party", 1)
	eq([game.state.hat, game.garden.snek.hat, game.state.scales_free()], ["party", "party", 94], "hat bought and worn")
	game.ui.action.emit("hat", "party", 1)
	eq(game.garden.snek.hat, "", "hat off")
	game.ui.action.emit("skin", "galaxy", 1)
	eq(game.state.skin == "galaxy", false, "locked skin refused")
	for page: String in ["snacks", "critters", "badges"]:
		game.ui.open_journal(page)
		await tree.process_frame
	game.ui._open("settings")
	await tree.process_frame
	game._back()
	eq(game.ui.modal_open(), false, "back closes the dialog first")
	await close()


func test_shed_needs_two_presses_and_resets_the_garden() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 16
		st.decor.pebble = 5)
	game.ui._pick_tab("shed")
	ok(not game.ui._shed_button.is_visible_in_tree(), "changing outfits is separate from shedding")
	game.ui._style_tabs.get_child(2).pressed.emit()
	ok(game.ui._shed_button.is_visible_in_tree(), "Shed opens from the wardrobe")
	game.ui._shed_button.pressed.emit()
	eq(game.state.sheds, 0, "first press only asks")
	game.ui._shed_button.pressed.emit()
	eq([game.state.sheds, game.state.level, game.state.skin], [1, 1, "peach"], "shed")
	eq(game.garden.shown("pebble").size(), 0, "garden cleared")
	eq(SaveStore.new(SAVE).recover(Time.get_unix_time_from_system()).sheds, 1, "saved at once")
	await close()


func test_butterfly_and_critter_can_be_tapped() -> void:
	await boot(func(st: GameState) -> void: st.decor.fern = 3)
	game.garden.summon_butterfly()
	click(game.garden.butterfly.position * game.garden.scale + game.garden.position)
	eq([game.state.butterflies, game.garden.butterfly], [1, null], "caught")
	game.garden.invite("ladybug")
	click((game.garden.critter.position - Vector2(0, 12)) * game.garden.scale + game.garden.position)
	eq(game.state.critters.ladybug, 1, "greeted")
	click((game.garden.critter.position - Vector2(0, 12)) * game.garden.scale + game.garden.position)
	eq(game.state.critters.ladybug, 1, "one gift per visit")
	await close()


func test_wish_and_present() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 6
		st.best_level = 6
		st.tummy = 0.0
		st.hearts = 5000.0)
	game.state.wish = "berry"
	row("berry").pressed.emit()
	play(20.0)
	eq(game.state.snacks_eaten, 1, "ate the wish")
	ok(game.state.xp >= 275.0 - 1.0 or game.state.level > 6, "wish growth counted: %s" % game.state.xp)
	game._offer_gift()
	ok(game.garden.gift != null, "present waiting")
	click((game.garden.gift.position - Vector2(0, 24)) * game.garden.scale + game.garden.position)
	eq([game.state.visits, game.garden.gift], [1, null], "opened")
	game._offer_gift()
	eq(game.garden.gift, null, "one a day")
	game.ui.action.emit("name", "Noodle", 1)
	eq(game.ui._name_label.text, "Noodle", "renamed")
	await close()


func test_background_time_is_credited_once() -> void:
	await boot(func(st: GameState) -> void: st.decor.rock = 10)
	var now := Time.get_unix_time_from_system()
	game._notice_absence(now)
	var before: float = game.state.hearts
	game._notice_absence(now + 3600.0)
	var earned: float = game.state.hearts - before
	ok(absf(earned / (game.state.base_rate() * 1800.0) - 1.0) < 0.6 and earned > 0.0, "an hour at half rate: %s" % earned)
	eq(game.ui._modal_kind, "welcome", "welcome-back card")
	before = game.state.hearts
	game._notice_absence(now + 3600.5)
	eq(game.state.hearts, before, "a normal frame earns no extra")
	game._notice_absence(now)
	eq(game.state.hearts, before, "a clock set back earns nothing")
	await close()


## A phone browser hides the page without a word, so this is the last chance to save.
func test_a_hidden_page_saves_and_drops_the_finger() -> void:
	await boot()
	game.state.hearts = 321.0
	game._stroking = true
	game._pause()
	ok(not game._stroking, "no stroke goes on")
	ok(SaveStore.new(SAVE).recover(game.state.saved_at).hearts >= 321.0, "saved")
	# The keyboard may shrink the page. That must not rebuild the screen under the typing sheet.
	WebPage.asking = true
	game._shape = Vector4.ZERO
	game._fit()
	eq(game._shape, Vector4.ZERO, "the layout waits")
	WebPage.asking = false
	game._fit()
	ok(game._shape != Vector4.ZERO, "and catches up")
	await close()


## Android's back button arrives twice per press. The second must not close more, or leave the game.
func test_one_back_press_closes_one_thing() -> void:
	await boot()
	game.ui.open_journal()
	game.ui._show_basket()
	ok(game.ui.sheet_open and game.ui.modal_open(), "a card over a sheet")
	for i in 2:
		game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not game.ui.modal_open(), "the card closes")
	ok(game.ui.sheet_open, "the sheet stays")
	game._last_back -= game.BACK_GAP + 1  # later
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not game.ui.sheet_open, "the next press closes the sheet")
	await close()


func test_the_keyboard_does_not_cover_the_field() -> void:
	await boot()
	game.force_phone = true
	tree.root.size = Vector2i(1080, 2400)
	game._fit()
	game.ui._open("settings")
	for i in 4:
		await tree.process_frame
	var fields: Array[Node] = game.ui._modal.find_children("*", "LineEdit", true, false)
	var gift: LineEdit = fields[-1]
	gift.grab_focus()
	var room: float = game.ui._view.y * (1.0 - 900.0 / 2400.0)
	ok(gift.get_global_rect().end.y > room, "the keyboard would cover it")
	for i in 2:  # and it stays put from frame to frame
		game.ui.lift_for_keyboard(900)
		ok(gift.get_global_rect().end.y < room, "lifted clear")
		ok(gift.get_global_rect().position.y > 0, "still on screen")
	game.ui.lift_for_keyboard(0)
	eq(game.ui._modal.position.y, 0.0, "back down")
	await close()


func test_import_and_reset() -> void:
	await boot()
	var st := GameState.new(0.0)
	st.level = 12
	st.decor.house = 1
	game._import(SaveStore.export_text(st))
	eq([game.state.level, game.garden.shown("house").size(), game.garden.snek.level], [12, 1, 12], "imported")
	ok(game.state.hearts < 1000.0, "moving a save is not time away")
	game._import("nonsense")
	eq(game.state.level, 12, "a bad code changes nothing")
	game._reset()
	eq([game.state.level, game.garden.shown("house").size()], [1, 0], "started over")
	await close()


func test_long_session_and_every_screen_shape() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 40
		st.sheds = 9
		st.hearts = 1e15
		st.care.bowl = 3
		for d in Data.DECOR:
			st.decor[d.key] = 20)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(720, 1280), Vector2i(2340, 1080), Vector2i(1080, 2400), Vector2i(1024, 768), Vector2i(700, 700), Vector2i(3440, 1440)]:
		tree.root.size = size
		game._fit()
		await tree.process_frame
		var free: Rect2 = game.ui.free_rect
		ok(free.size.x > 300.0 and free.size.y > 240.0, "%s leaves room for the garden: %s" % [size, free])
		for c: Control in game.ui._root.get_children():
			if c is PanelContainer and c.visible and c != game.ui._toast:
				ok(Rect2(Vector2(-1, -1), game.ui._view + Vector2(2, 2)).encloses(c.get_rect()), "%s keeps panels on screen: %s" % [size, c.get_rect()])
		play(20.0)
		var inside: Rect2 = game.garden.area.grow(2.0)
		for p: Vector2 in game.garden.snek.segments:
			ok(inside.has_point(p) and p.is_finite(), "%s Snek stays inside: %s" % [size, p])
	ok(game.state.snacks_eaten > 3, "the bowl kept Snek fed: %d" % game.state.snacks_eaten)
	await close()


func test_wand_stays_clear_of_bowl() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 6
		st.care.bowl = 1)
	for size: Vector2i in [Vector2i(390, 844), Vector2i(844, 390), Vector2i(1280, 720)]:
		tree.root.size = size
		game._fit()
		await tree.process_frame
		await tree.process_frame
		var wand: Rect2 = game.ui._wand.get_global_rect()
		ok(game.ui._wand.is_visible_in_tree(), "Bubble time is still one tap away")
		ok(not wand.intersects(game.ui.free_rect), "shortcut leaves room for every bowl position")
		ok(game.ui._hud.get_global_rect().encloses(wand), "shortcut fits the top bar")
		var bowl: Vector2 = on_screen(game.garden.pieces[Plot.BOWL].position)
		ok(not wand.has_point(bowl), "default bowl is exposed")
	await close()


func test_bubble_time() -> void:
	await boot(func(st: GameState) -> void: st.level = 6)
	play(0.1)
	ok(game.ui._wand.visible, "the wand is waiting")
	var bubbles: Bubbles = game.garden.bubbles
	game.ui._wand.pressed.emit()
	ok(bubbles.running, "bubbles fly")
	var tried := false
	var tapped := 0
	for i in 60 * 30:
		game._process(1.0 / 30.0)
		bubbles.advance(1.0 / 30.0)
		# Snek pops bubbles too, so tap one that is still whole.
		var whole := bubbles._bubbles.filter(func(x: Bubbles.Bubble) -> bool: return x.gone < 0.0)
		if i >= 60 and not tried and not whole.is_empty():
			tried = true
			var b: Bubbles.Bubble = whole[-1]
			b.age = 1.0
			var before := bubbles.count
			click(b.pos * game.garden.scale + game.garden.position)
			tapped = bubbles.count - before
		if not bubbles.running:
			break
	eq([tapped, bubbles.running], [1, false], "a tap pops one, and the show ends by itself")
	ok(game.state.bubbles > 1 and game.state.bubbles == bubbles.count, "Snek joined in: %d" % game.state.bubbles)
	ok(game.bubble_rest > 0.0, "the wand refills")
	game.ui.action.emit("bubbles", "", 1)
	ok(not bubbles.running, "not again until it has")
	await close()


func test_boop_and_every_outfit() -> void:
	await boot(func(st: GameState) -> void:
		st.sheds = 9
		st.pets = 1000
		st.snacks_eaten = 400
		st.bubbles = 400
		st.best_combo = 40
		st.butterflies = 15
		st.best_level = 30
		st.visits = 7
		for gift: String in st.gifts:
			st.gifts[gift] = 1)
	var snek: Snek = game.garden.snek
	click((snek.face() + Vector2(0, snek.head_radius() * 0.2)) * game.garden.scale + game.garden.position)
	ok(snek._booped > 0.0 and game.state.pets == 1001, "booped, and it counts as a pet")
	game.ui._pick_tab("shed")
	for skin in Data.SKINS:
		for hat: String in ["halo", "frog"]:
			game.state.hats[hat] = 1
			game.state.hat = ""
			game.ui.action.emit("skin", skin.key, 1)
			game.ui.action.emit("hat", hat, 1)
			eq([game.state.skin, game.garden.snek.hat], [skin.key, hat], "wearing it")
			play(0.1)
			await tree.process_frame
	await close()


func test_bubble_time_is_fair_and_patient() -> void:
	await boot(func(st: GameState) -> void: st.level = 12)
	eq(game.state.hats.cowboy, 1, "an older save catches up on earned hats")
	var bubbles: Bubbles = game.garden.bubbles
	game.ui.open_journal()
	game._on_action("bubbles", "", 1)
	ok(not bubbles.running, "not behind a dialog")
	game.ui.close_modal()
	game._on_action("bubbles", "", 1)
	bubbles.advance(1.0)
	ok(bubbles.running and not bubbles._bubbles.is_empty(), "started")
	var old: Rect2 = bubbles.area
	bubbles._bubbles[0].pos = old.position + old.size * 0.9
	bubbles.area = Rect2(0, 0, 400, 900)
	ok(bubbles._bubbles[0].pos.is_equal_approx(Vector2(360, 810)), "turning the screen keeps bubbles in reach")
	game.ui.open_journal()
	game._process(0.01)
	var left: float = bubbles._left
	bubbles.advance(1.0)
	eq(bubbles._left, left, "waits while a dialog is open")
	var back := SaveStore.new(SAVE).recover(Time.get_unix_time_from_system())
	ok(back.wand_rest(Time.get_unix_time_from_system()) > 60.0, "restarting does not refill the wand")
	eq(back.wand_rest(0.0), Data.BUBBLE_REST, "a clock set back never locks it")
	game._reset()
	eq(game.bubble_rest, 0.0, "a new Snek starts with a full wand")
	await close()


func test_wardrobe_labels_fit_every_screen() -> void:
	await boot(func(st: GameState) -> void: st.sheds = 9)
	game.ui._pick_tab("shed")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1200, 540), Vector2i(540, 1170), Vector2i(1024, 768)]:
		tree.root.size = size
		game._fit()
		game.ui.rebuild_list()
		for page in 2:
			game.ui._style_tabs.get_child(page).pressed.emit()
			ok(game.ui._style_pages[page].is_visible_in_tree(), "chosen wardrobe section opens")
			await tree.process_frame
			await tree.process_frame
			for b: Button in game.ui._style_pages[page].find_children("*", "Button", true, false):
				if b.get_child_count() == 0 or b.get_child(0).get_child_count() < 2:
					continue
				var l: Label = b.get_child(0).get_child(1)
				ok(l.get_line_count() <= 2, "%s two lines: %s" % [size, l.text])
				for word in l.text.replace("\n", " ").split(" "):
					var wide := l.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
					ok(wide <= l.size.x, "%s fits: %s (%d in %d)" % [size, word, wide, l.size.x])
	game.state.butterflies = 4
	game.ui.refresh(true)
	ok(game.ui._goals.any(func(g: Array) -> bool: return g[0].text.begins_with("4/5")), "progress stays live")
	await close()


func test_purr_starts_on_the_second_pet() -> void:
	await boot()
	var at := on_snek()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at
	game._unhandled_input(down)
	ok(not Sfx.purring, "one pet is just a pet")
	while game.state.pets < 2:
		var m := InputEventMouseMotion.new()
		m.position = at + Vector2(6.0 * (int(game._stroke) % 2), randf())
		game._unhandled_input(m)
		if game.state.pets == 0:
			break
	ok(Sfx.purring, "stroking purrs")
	click(Vector2(-500, -500))
	ok(not Sfx.purring, "and stops with the hand")
	await close()


func test_arranging_the_home() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 20
		st.hearts = 1e12
		st.decor.house = 1
		st.decor.pond = 1
		st.decor.pebble = 3)
	var garden: Garden = game.garden
	var house: Vector2 = garden.pieces["house:0"].position
	drag(on_screen(house - Vector2(0, 40)), on_screen(house + Vector2(100, 20)))
	eq([garden.pieces["house:0"].position, game.state.places], [house, {}], "nothing moves in normal play")

	game.ui._pick_tab("decor")
	game.ui.action.emit("arrange", "", 1)
	var finger := on_screen(house - Vector2(0, 40))
	drag(finger, finger + Vector2(2, 1))
	eq([garden.arranger.held, garden.pieces["house:0"].position, game.state.places], ["", house, {}], "a tap is not a move")
	var pebble: Vector2 = garden.pieces["pebble:0"].position
	drag(on_screen(house - Vector2(0, 40)), on_screen(house + Vector2(200, 60)))
	ok(garden.pieces["house:0"].position.distance_to(house + Vector2(200, 100)) < 1.0, "the house follows the finger: %s from %s" % [garden.pieces["house:0"].position, house])
	eq(game.state.places.size(), garden.pieces.size(), "from now on everything has a place")
	ok(garden.pieces["pebble:0"].position.distance_to(pebble) < 1.0, "and nothing else moved")

	var pond: Vector2 = garden.pieces["pond:0"].position
	drag(on_screen(pond), game.ui.panel_rect.get_center())
	eq([garden.pieces.has("pond:0"), game.state.places["pond:0"], game.state.decor.pond], [false, [], 1], "dropped on the panel, put away, still owned")
	game.ui.action.emit("basket", "pond", 1)
	ok(garden.pieces.has("pond:0") and not game.state.is_put_away("pond:0"), "and back out")
	game.ui.action.emit("basket", "pebble", -1)
	eq(garden.shown("pebble").size(), 2, "one pebble away with the button")
	eq(game._move_basket("fern", 1), false, "nothing to bring back")
	drag(on_screen(garden.pieces["house:0"].position - Vector2(0, 40)), Vector2(-4000, -4000))
	ok(garden.area.has_point(garden.pieces["house:0"].position), "pieces cannot leave the garden")

	game._back()
	ok(not garden.arranger.active, "back leaves arrange mode first")
	game.ui.action.emit("decor", "mush", 1)
	ok(game.state.places.has("mush:0"), "a new piece gets its own place")
	game.ui.action.emit("decor", "fern", 9)
	await tree.create_timer(Garden.GROW_SECONDS + 0.2).timeout
	ok(garden.area.get_area() > Plot.WORLD_AREA * 1.1, "the garden grew: %s" % garden.area)
	var places: Dictionary = game.state.places.duplicate(true)
	var back := SaveStore.new(SAVE)
	game._save()
	eq(back.recover(Time.get_unix_time_from_system()).places, places, "saved")
	game.ui.action.emit("arrange", "", 1)
	game.ui.action.emit("tidy", "", 1)
	eq([game.state.places, garden.shown("pebble").size()], [{}, 3], "reset brings everything back")
	game.ui._pick_tab("snack")
	ok(not garden.arranger.active, "another tab ends arranging")
	await close()


func test_a_reset_home_still_fits_after_turning_the_phone() -> void:
	await boot(func(st: GameState) -> void:
		st.decor.house = 1
		st.decor.pebble = 3
		st.places = {"house:0": [0.3, 0.3], "pebble:0": [-0.2, 0.1], "pebble:1": [0.1, 0.2], "pebble:2": [0.0, -0.2]})
	var garden: Garden = game.garden
	game.ui.action.emit("arrange", "", 1)
	game.ui.action.emit("tidy", "", 1)
	await tree.create_timer(0.1).timeout
	garden.fit(Vector2(540, 1170), Rect2(10, 170, 520, 480))
	await tree.create_timer(0.8).timeout
	for id: String in garden.pieces:
		eq(garden.pieces[id].position, garden.plot.spot(id, {}), id + " stands in its new spot, not on its way to an old one")

	game.ui.action.emit("tidy", "", 1)
	var house: Vector2 = garden.pieces["house:0"].position
	ok(garden.arranger.grab(house - Vector2(0, 40)), "caught while walking")
	garden.arranger.carry(house + Vector2(60, 0))
	var held: Vector2 = garden.pieces["house:0"].position
	await tree.create_timer(0.8).timeout
	eq(garden.pieces["house:0"].position, held, "a held piece stays in the hand")
	await close()


func test_an_imported_home_is_shown_as_saved() -> void:
	await boot(func(st: GameState) -> void:
		st.decor.house = 1
		st.places = {"house:0": [0.3, 0.2]})
	var st := GameState.new(0.0)
	st.decor.house = 1
	st.places = {"house:0": [-0.3, -0.1]}
	game._import(SaveStore.export_text(st))
	var garden: Garden = game.garden
	eq(garden.pieces["house:0"].position, garden.plot.spot("house:0", game.state.places), "the house moves over")
	ok(garden.pieces["house:0"].position.x < 0.0, "to the other side")
	await close()


func test_a_drag_ends_when_something_else_opens() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 20
		st.decor.house = 1)
	var garden: Garden = game.garden
	game.ui.action.emit("arrange", "", 1)
	var house: Vector2 = garden.pieces["house:0"].position
	var move := InputEventMouseMotion.new()
	move.position = game.ui.panel_rect.get_center()
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = move.position
	for interrupt: Callable in [
		func() -> void: game.ui.open_journal(),
		func() -> void: game.ui.action.emit("basket", "house", 1),
		func() -> void: game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT),
	]:
		ok(garden.arranger.grab(house - Vector2(0, 40)), "in hand")
		game._input(move)
		ok(garden.arranger.over_basket and game.ui._basket_offered, "over the panel")
		interrupt.call()
		game._input(move)
		game._input(up)
		eq([garden.arranger.held, garden.pieces["house:0"].position, game.state.places], ["", house, {}], "back where it was")
		eq(game.ui._basket_offered, false, "and the panel stops offering")
		game.ui.close_modal()
	ok(garden.arranger.grab(house - Vector2(0, 40)), "in hand")
	game.ui.action.emit("basket", "house", -1)
	eq([garden.arranger.held, garden.pieces.has("house:0")], ["", false], "putting the held piece away with a button is safe")
	play(0.2)
	await close()


func test_places_survive_a_shed_and_growth_keeps_them() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 20
		st.hearts = 1e15
		st.decor.house = 1
		st.decor.pebble = 9
		st.places = {"house:0": [0.05, 0.1], "pebble:0": []})
	var garden: Garden = game.garden
	var house: Vector2 = garden.pieces["house:0"].position
	eq(garden.shown("pebble").size(), 8, "one is put away")
	for n in 4:
		game.ui.action.emit("decor", "pebble", 30)
	await tree.create_timer(Garden.GROW_SECONDS + 0.2).timeout
	eq(game.state.plot(), Data.PLOTS.size() - 1, "as big as it gets")
	ok(garden.pieces["house:0"].position.distance_to(house) < 0.5, "the house did not move while the garden grew")
	game._shed()
	await tree.create_timer(Garden.GROW_SECONDS + 0.2).timeout
	eq([garden.pieces.size(), game.state.plot()], [0, 0], "a new, small, empty home")
	for p: Vector2 in garden.snek.segments:
		ok(garden.area.grow(2.0).has_point(p), "with Snek inside")
	game.state.level = 20
	game.state.hearts = 1e9
	game.ui.action.emit("decor", "house", 1)
	game.ui.action.emit("decor", "pebble", 1)
	ok(garden.pieces["house:0"].position.distance_to(house) < 0.5, "the house comes back to its place")
	eq(garden.shown("pebble").size(), 1, "and nothing hides in the basket")
	await close()


func test_rain_passes_and_leaves_a_rainbow() -> void:
	await boot(func(st: GameState) -> void: st.decor.pebble = 6)
	var weather: Weather = game.garden.weather
	eq(weather.raining, false, "dry at first")
	game.garden.time = 0.3
	game._rain_t = 0.01
	game._process(0.05)
	ok(weather.raining, "a shower arrives by itself")
	ok(game._rain_t > Data.RAIN_MIN_GAP, "and the next one takes a while: %s" % game._rain_t)
	for i in 300:
		weather.advance(1.0 / 30.0)
	ok(weather.wet > 0.9 and not weather._drops.is_empty(), "pouring")
	game._process(0.01)
	ok(Sfx.rain > 0.9, "and it can be heard")
	var hearts: float = game.state.passive_rate()
	weather._left = 0.1
	for i in 60:
		weather.advance(1.0 / 30.0)
	ok(not weather.raining and weather._bow.visible, "then a rainbow")
	eq(game.state.passive_rate(), hearts, "rain changes no numbers")
	for i in 40 * 30:
		weather.advance(1.0 / 30.0)
	eq([weather.wet, weather.soaked, weather._bow.visible, weather._drops.size()], [0.0, 0.0, false, 0], "and everything dries")
	weather.sunny = false
	weather.start(0.1)
	weather.advance(0.2)
	ok(not weather._bow.visible, "no rainbow at night")
	await close()


func test_a_gift_code_dresses_snek_and_outlives_a_reset() -> void:
	await boot()
	game.ui._open("settings")
	game.ui.action.emit("code", "not a code", 1)
	eq([game.state.skin, game.ui.modal_open()], ["mint", true], "a wrong code changes nothing")
	game.ui._pick_tab("shed")
	var tiles: int = game.ui._list.find_children("*", "SkinPreview", true, false).size()
	# A made-up code, so the real ones stay out of the repository.
	var codes: Dictionary = GameState.gift_codes.duplicate()
	GameState.gift_codes["TESTGIFT1".sha256_text()] = "gold_dragon"
	game.ui._open("settings")
	game.ui.action.emit("code", " test-gift-1", 1)
	GameState.gift_codes = codes
	eq([game.state.skin, game.state.gifts.gold_dragon, game.state.gifts.mermaid], ["gold_dragon", 1, 0], "the right code opens its own gift")
	eq([game.garden.snek.trail(), game.ui.modal_open()], ["spark", false], "and Snek wears it at once")
	eq(SaveStore.new(SAVE).recover(Time.get_unix_time_from_system()).skin, "gold_dragon", "saved at once")
	eq(game.ui._list.find_children("*", "SkinPreview", true, false).size(), tiles + 1, "gift skins show up only once opened")
	play(3.0)
	game._reset()
	ok("gold_dragon" in game.state.unlocked_skins(), "starting over keeps the gift")
	await close()


func test_tasty() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 6
		st.hearts = 1e6)
	var ui: GameUI = game.ui
	ui.action.emit("decor", "pebble", 1)
	eq(ui._tasty, null, "a pebble is no joke")
	ui.action.emit("decor", "rock", 1)
	ok(ui._tasty != null, "the first warm rock is")
	var peek: Control = ui._tasty
	ok(peek.get_index() < ui._panel.get_index(), "peeking out from behind the shop panel")
	ui.action.emit("decor", "rock", 1)
	eq(ui._tasty, peek, "but only the first")
	game._maybe_tasty(1.0)
	eq(ui._tasty, peek, "and not twice in a row")
	await tree.create_timer(1.6).timeout
	eq(ui._tasty, null, "gone in a blink")
	play(Data.TASTY_REST + 1.0)
	game._maybe_tasty(0.0)
	eq(ui._tasty, null, "never without a chance")
	game._maybe_tasty(1.0)
	ok(ui._tasty != null, "later it may come back")
	game._shape = Vector4.ZERO
	game._fit()
	eq(ui._tasty, null, "turning the phone sweeps it away")
	Prefs.calm = true
	ui.tasty()
	var at: Vector2 = ui._tasty.position
	await tree.create_timer(0.3).timeout
	eq([ui._tasty.position, ui._tasty.modulate.a > 0.9], [at, true], "reduced motion fades instead of sliding")
	Prefs.calm = false
	await close()


func test_garden_dock_and_snack_batches() -> void:
	await boot(func(st: GameState) -> void:
		st.hearts = 55.0
		st.tummy = 70.0)
	var ui: GameUI = game.ui
	var area: Rect2 = game.garden.area
	ok(ui._dock.visible and not ui._panel.visible, "garden starts open")
	ui._pick_tab("snack")
	ok(ui._panel.visible and not ui._dock.visible, "one sheet replaces the dock")
	ui._bulk_line.get_child(3).pressed.emit()
	eq(row("berry").count(), 3, "max accounts for tummy reservations")
	row("berry").pressed.emit()
	eq([game.feeding.snacks.size(), game.state.hearts], [3, 25.0], "only the displayed amount is charged")
	game._back()
	ok(ui._dock.visible and not ui.sheet_open, "back returns to the garden")
	for key: String in ["menu", "care", "stats", "play", "shed", "decor"]:
		ui._pick_tab(key)
		await tree.create_timer(0.23).timeout
		eq(game.garden.area, area, "opening %s keeps the garden still" % key)
		ok(Rect2(Vector2.ZERO, ui._view).encloses(ui._panel.get_rect()), "%s fits" % key)
		ui.close_sheet()
	await close()


func test_draw_and_follow_fireflies() -> void:
	await boot(func(st: GameState) -> void: st.level = 6)
	var trail: FireflyTrail = game.garden.trail
	game.ui._pick_tab("play")
	game.ui._list.get_child(1).pressed.emit()
	ok(trail.active and not game.ui._dock.visible, "trail has the garden to itself")
	ok(not game._bubble_time(), "the two games cannot overlap")
	drag(on_screen(Vector2(-130, -80)), on_screen(Vector2(130, 80)))
	ok(trail.points.size() > 4 and not trail.drawing, "the stroke plants lights")
	var before: float = game.state.mood
	play(12.0)
	eq(trail.visited, trail.points.size(), "Snek visits every light")
	ok(game.state.mood > before, "playing together lifts mood")
	drag(on_screen(Vector2.ZERO), Vector2(-4000, -4000))
	play(12.0)
	eq(trail.visited, trail.points.size(), "lights at the edge are reachable")
	game._back()
	ok(not trail.active and trail.points.is_empty() and game.ui._dock.visible, "back clears the trail")
	await close()


func test_snacks_start_at_game_size_before_the_first_frame() -> void:
	await boot(func(st: GameState) -> void: st.hearts = 100.0)
	game.ui._pick_tab("snack")
	row("berry").pressed.emit()
	game.garden.sync_foods(game.feeding, game._landed)
	var food: Food = game.garden.foods.values()[0]
	ok(is_equal_approx(food._sprite.scale.x * food._sprite.texture.get_width(), Food.SIZE), "first draw uses the snack size")
	near(food._sprite.position.y, -food._drop, "first draw starts in the air")
	ok(food._shadow.scale.x < 1.0, "the shadow is already scaled")
	await close()


func test_garden_cleanup_and_bath() -> void:
	await boot()
	var st: GameState = game.state
	st.mood = 60.0
	for i in 3:
		st.eat("berry")
	game._process(0.0)
	eq([st.mood, st.dirt, st.needs_cleanup()], [60.0, 36, true], "food alone cannot keep mood high")
	game._save()
	var loaded := SaveStore.new(SAVE).recover(st.saved_at)
	eq([loaded.dirt, loaded.meals_since_clean], [36, 3], "care survives a restart")
	var spot: Vector2 = game.care.mess
	ok(spot.is_finite(), "sparkly poo appears")
	click(on_screen(spot + Vector2(29, 0)))
	eq([st.mood, st.needs_cleanup()], [72.0, false], "one tidy reward")
	game.ui._pick_tab("care")
	game.ui._bath_button.pressed.emit()
	ok(game.care.bathing and not game.ui._dock.visible, "bath is a garden activity")
	ok(game.garden.scenery.bathing and not game.garden.snek.visible, "only the Snek in the tub is visible")
	ok(not game._bubble_time(), "bath and bubble game are exclusive")
	var bath: Bath = game.care.bath
	for patch in bath.spots:
		click(bath.to_global(patch))
	eq(bath._progress, 0.0, "tapping does not scrub")
	drag(bath.to_global(Vector2(40, 50)), bath.to_global(Vector2(450, 50)))
	eq(bath._progress, 0.0, "scrubbing outside the tub does nothing")
	drag(bath.to_global(bath.spots[0]), bath.to_global(bath.spots[3]))
	ok(bath.foam[1] > 0.0 and bath.foam[-1] == 0.0, "foam builds where the sponge travelled")
	game._back()
	eq([st.mood, st.dirt, game.care.bathing], [72.0, 36, false], "leaving early keeps the need for a bath")
	eq(st.habits.sleepyhead, 0, "a skipped bath leaves no memory")
	game._on_action("bath", "", 1)
	bath = game.care.bath
	eq(bath._progress, 0.0, "a fresh sponge on re-entry")
	for patch in bath.spots:
		for i in 2:
			var p := bath.to_global(patch)
			drag(p - Vector2(50, 0) * bath.scale, p + Vector2(50, 0) * bath.scale)
			if bath.rinsing:
				break
		if bath.rinsing:
			break
	ok(bath.rinsing and st.dirt == 36, "lather needs a rinse before rewarding")
	bath.begin(bath.to_global(bath.spots[0]))
	bath.fit(game.ui.free_rect)
	ok(not bath.dragging and bath.rinsing, "refitting releases the hand and keeps bath progress")
	for patch in bath.spots:
		var p := bath.to_global(patch)
		drag(p - Vector2(55, 0) * bath.scale, p + Vector2(55, 0) * bath.scale)
		if not game.care.bathing:
			break
	eq([st.mood, st.dirt, game.care.bathing], [90.0, 0, false], "finish the rinse for one reward")
	ok(st.habits.sleepyhead > 0, "a full bath encourages naps")
	ok(game.garden.snek.visible and not game.garden.scenery.visible, "finishing the bath brings Snek back")
	st.bathe()
	eq(st.mood, 90.0, "no repeat bonus")
	st.mood = 49.5
	st.eat("berry")
	eq(st.mood, 50.0, "snacks can comfort a lonely Snek")
	st.wish = "berry"
	ok(st.grant_wish("berry") > 0.0 and st.mood == 50.0, "a wish still awards growth without refilling mood")
	await close()


func test_phone_menus_keep_navigation_in_reach() -> void:
	await boot()
	var ui: GameUI = game.ui
	var previous := Prefs.dark
	for size: Vector2i in [Vector2i(540, 1170), Vector2i(540, 840), Vector2i(1200, 540)]:
		tree.root.size = size
		game._fit()
		for dark: bool in [false, true]:
			Prefs.dark = dark
			ui.build(ui._view, ui._safe, true)
			ui._pick_tab("stats")
			ok(ui._details.is_visible_in_tree(), "growth shows live needs")
			for i in GameUI.DOCK.size():
				var button: Button = ui._navigation.get_child(i)
				button.pressed.emit()
				await tree.process_frame
				await tree.process_frame
				eq(ui.tab, GameUI.DOCK[i][0], "switch directly from growth or another tab")
				ok(not ui._details.visible, "needs stay on the growth page")
				ok(ui._panel.size.y >= ui._view.y * 0.75, "large phone menu")
				ok(ui._panel.get_global_rect().encloses(button.get_global_rect()), "navigation stays in panel")
				ok(button.size.y >= 66 and ui._scroll.size.y >= 136, "room for a finger and a full item")
				if ui.tab == "snack":
					var berry := row("berry")
					ok(ui._scroll.get_global_rect().encloses(berry._pill.get_global_rect()), "first price is in view")
					eq(berry.get_parent() is GridContainer, ui.portrait, "short displays use rows")
				if ui.tab == "shed":
					ok(ui._style_tabs.is_visible_in_tree(), "Style has its own navigation")
			for kind: String in ["settings", "journal"]:
				ui._open(kind)
				for frame in 4:
					await tree.process_frame
				var card: Control = ui._modal.get_child(0)
				ok(Rect2(Vector2.ZERO, ui._view).encloses(card.get_rect()), "%s fits %s" % [kind, size])
				ui.close_modal()
	Prefs.dark = previous
	await close()


func test_bath_and_bubble_artwork() -> void:
	await boot()
	var ui: GameUI = game.ui
	ui._pick_tab("care")
	var tub: Texture2D = load("res://art/icons/bath.svg")
	var bubbles: Texture2D = load("res://art/icons/bubbles.svg")
	var textures := func(button: Button) -> Array:
		return button.find_children("*", "TextureRect", true, false).map(func(icon: TextureRect) -> Texture2D: return icon.texture)
	var bath: Array = textures.call(ui._bath_button)
	ok(tub in bath and bubbles not in bath, "Care uses the bathtub")
	ui._pick_tab("play")
	ok(bubbles in textures.call(ui._bubble_button), "Bubble time keeps its own illustration")
	await close()


func test_activity_lighting_preserves_the_garden() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 14
		st.decor.pond = 1
		st.decor.fern = 1)
	var garden: Garden = game.garden
	var pond: Node2D = garden.pieces["pond:0"]
	var fern: Node2D = garden.pieces["fern:0"]
	var places := [pond.position, fern.position]
	garden.time = 0.8
	garden._process(0.0)
	var moonlight := garden._tint.color
	for activity: String in ["bubbles", "trail", "bath"]:
		fern.z_index = 1
		game._on_action(activity, "", 1)
		garden._process(0.0)
		ok(garden._ground.is_visible_in_tree() and garden._scatter.is_visible_in_tree(), "the lawn stays visible")
		ok(pond.is_visible_in_tree() and fern.is_visible_in_tree(), "flat and tall decor stay visible")
		eq([pond.position, fern.position, fern.z_index], places + [0], "the garden stays put behind play")
		eq(garden._tint.color, Color.WHITE, "the time of day cannot double-tint the game")
		ok(not garden.weather.visible and not garden._food_layer.visible, "no distractions")
		game._back()
		eq(garden._tint.color, moonlight, "night lighting returns immediately")
		ok(garden.weather.visible and garden._food_layer.visible and garden.snek.visible, "the garden is playable again")
	await close()


func test_sweep_bubbles_and_return_home() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 8
		st.decor.pebble = 1)
	var bubbles: Bubbles = game.garden.bubbles
	var pebble: Node2D = game.garden.pieces["pebble:0"]
	var old := pebble.position
	game._bubble_time()
	ok(game.garden.scenery.visible and pebble.is_visible_in_tree() and pebble.position == old, "bubbles float over the same pebble")
	var from := bubbles.area.position + bubbles.area.size * Vector2(0.10, 0.55)
	var to := bubbles.area.position + bubbles.area.size * Vector2(0.90, 0.55)
	drag(on_screen(from), on_screen(to))
	ok(not bubbles.dragging and not bubbles._bubbles.is_empty(), "a swipe makes bubbles")
	for b in bubbles._bubbles:
		ok(b.from_wand and bubbles.area.has_point(b.pos), "each new bubble follows the wand")
		b.age = 0.5
	var n := bubbles._bubbles.size()
	bubbles.begin(to, 0)
	bubbles.sweep(from, 0)
	eq(bubbles.count, n, "one fast pass reaches every bubble")
	for i in 10:
		bubbles.sweep(to, 0)
		bubbles.sweep(from, 0)
	eq(bubbles._bubbles.size(), Bubbles.BURST, "repeated swipes cannot create unbounded bubbles")
	bubbles.advance(0.01)
	eq(bubbles._bubbles.size(), Bubbles.BURST, "blowing borrows the next automatic spawn")
	game._back()
	ok(not bubbles.dragging and not bubbles.running and not game.garden.scenery.visible, "back puts the wand away")
	ok(pebble.is_visible_in_tree() and pebble.position == old, "home is intact")
	await close()


func test_flowers_open_on_visits_and_survive_rotation() -> void:
	await boot()
	var trail: FireflyTrail = game.garden.trail
	tree.root.size = Vector2i(540, 1170)
	game._fit()
	game._on_action("trail", "", 1)
	eq(trail.flowers.size(), 3, "three buds to wake")
	ok(game.garden.scenery.night, "Firefly Trail gets moonlight even during the day")
	drag(on_screen(trail.flowers[0]), on_screen(trail.flowers[0]))
	eq(trail.blooms, 0, "drawing alone cannot open a flower")
	play(9)
	eq(trail.blooms, 1, "the first visit opens a bud")
	var before := trail.flowers.duplicate()
	tree.root.size = Vector2i(1200, 540)
	game._fit()
	ok(trail.flowers != before and trail.blooms == 1, "turning keeps the open flower")
	for p in trail.flowers:
		ok(game.garden.snek.roam().has_point(p), "each flower remains reachable")
	drag(on_screen(trail.flowers[1]), on_screen(trail.flowers[2]))
	play(15)
	eq(trail.blooms, 3, "one stroke can finish the garden")
	var first := trail.flowers[0]
	trail.begin(Vector2.ZERO)
	ok(trail.flowers[0] != first and trail.blooms == 0, "the next drawing replants the buds")
	game._back()
	ok(not trail.active and not game.garden.scenery.visible, "leaving the trail clears the tint")
	await close()


func test_scenery_stays_on_one_side_during_a_crossing() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 20
		for key in ["mush", "fern", "pebble", "tree"]:
			st.decor[key] = 1)
	var garden: Garden = game.garden
	for key in ["mush", "fern", "pebble", "tree"]:
		var piece: Node2D = garden.pieces[key + ":0"]
		var body := garden.snek.segments
		for offset in [Vector2(400, 0), Vector2(0, -30), Vector2(0, 12), Vector2(0, -30), Vector2(400, 0)]:
			body.fill(piece.position + offset)
			garden.snek.segments = body
			for i in 3:
				garden._sort_against_snek()
			eq(piece.z_index, 1 if key == "tree" and offset.x == 0 else 0, key + " at " + str(offset))
	await close()


func test_title_and_first_hints() -> void:
	var title := load("res://scenes/title.tscn").instantiate() as Node2D
	tree.root.add_child(title)
	await tree.process_frame
	ok(title._start.is_visible_in_tree(), "title offers an entry point")
	ok(title._snek.segments.size() > 2, "Snek is posed before the first frame")
	title.queue_free()
	await tree.process_frame
	await boot()
	var ui: GameUI = game.ui
	ui.refresh()
	ok(ui._hint.visible and "stroke" in ui._hint_text.text, "first greeting")
	eq(ui._hint.mouse_filter, Control.MOUSE_FILTER_IGNORE, "a pet passes through the bubble")
	ui._process(8)
	ui.refresh()
	ok(not ui._hint.visible, "no permanent prompt")
	for i in 12:
		click(on_snek())
	ui.refresh()
	ok(ui._hint.visible and "Feed" in ui._hint_text.text, "show where to spend hearts")
	ui._pick_tab("snack")
	ui.refresh()
	ok(not ui._hint.visible, "no hints over the pantry")
	row("berry").pressed.emit()
	ui.close_sheet()
	ui.refresh()
	ok(not ui._hint.visible, "no second order while food is on the way")
	play(20)
	ui.refresh()
	ok("grow" in ui._hint_text.text, "explain growth after eating")
	await close()


func test_spontaneous_garden_behaviors() -> void:
	await boot()
	var snek: Snek = game.garden.snek
	var expressions: Array[String] = []
	snek.expressed.connect(func(kind: String) -> void: expressions.append(kind))
	game._whim_t = 0
	play(0.1)
	ok(snek.whim != "", "a new Snek has spontaneous moments")
	game.ui._pick_tab("stats")
	play(0.1)
	eq(snek.whim, "", "the sheet interrupts the detour")
	game.ui.close_sheet()
	game.state.eaten.berry = 2
	game._wish_t = 1000.0
	game._rain_t = 1000.0
	game._sneeze_t = 1000.0
	for kind: String in game.state.habits:
		snek.reset(1)
		game._whim_t = 1000.0
		expressions.clear()
		game._last_touch = snek.head() + Vector2(100, 0)
		game._indulge(kind)
		play(0.2)
		if kind == "foodie":
			ok(game._thought.visible and not game._thought_heart.visible, "a daydream isn't a paid wish")
		play(8)
		eq(expressions, [kind], kind + " gets one reaction")
		eq(snek.whim, "", kind + " ends on its own")
		ok(snek.roam().grow(0.01).has_point(snek.head()), "in bounds")
	eq(game.state.hearts, 0.0, "spontaneous moments don't farm hearts")
	await close()


func test_shared_activities_and_interruptions() -> void:
	await boot()
	var snek: Snek = game.garden.snek
	var st: GameState = game.state
	game._indulge("playful")
	game._pet(snek.head())
	game._pet(snek.head())
	eq([snek.whim, st.habits.cuddly], ["", 4], "petting interrupts and repeated strokes count once")
	play(3.2)
	game._pet(snek.head())
	eq(st.personality(), ["cuddly"], "shared pets build trust")
	game.ui._pick_tab("stats")
	var cards: Array = game.ui._list.find_children("*", "Label", true, false)
	ok(cards.any(func(label: Label) -> bool: return label.text == "Cuddly"), "profile shows the learned trait")
	game.ui.close_sheet()
	st.hearts = 100
	game._indulge("sleepyhead")
	game._on_action("snack", "berry", 1)
	play(0.1)
	eq([snek.whim, st.habits.foodie], ["", 4], "a manual order takes priority even before landing")
	play(15)
	eq(st.snacks_eaten, 1, "finished the order")
	game._indulge("curious")
	game._on_action("trail", "", 1)
	play(0.1)
	eq(snek.whim, "", "playtime takes priority")
	await close()


func test_personality_tracks_moving_targets_and_varies() -> void:
	await boot()
	var snek: Snek = game.garden.snek
	var st: GameState = game.state
	st.remember("playful")
	st.remember("playful")
	game._previous_whim = "playful"
	game._whim_t = 0.0
	game._whims(0.1)
	ok(snek.whim != "" and snek.whim != "playful", "a strong preference still allows variety")
	snek.curiosity = snek.head() + Vector2(-120, 0)
	game._indulge("curious")
	snek.curiosity += Vector2(0, 60)
	snek.advance(0.05, game.feeding, {}, false)
	eq(snek._interest, snek.curiosity, "a moving visitor catches Snek's eye")
	snek.pointer = snek.head() + Vector2(-90, 0)
	game._indulge("cuddly")
	snek.pointer += Vector2(0, 30)
	play(0.1)
	eq(snek._interest, snek.pointer, "approach follows the hand")
	snek.reset(1)
	eq(snek.whim, "", "a new garden cancels the old approach")
	game._boop(snek.head())
	ok(st.habits.mischievous > 0, "boops encourage mischief")
	await close()


func test_quiet_spots_and_daydreams() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 6
		st.decor.rock = 1
		st.decor.fern = 1)
	var garden: Garden = game.garden
	var snek := garden.snek
	garden.pieces["fern:0"].position = snek.head() + Vector2(20, 0)
	garden.pieces["rock:0"].position = snek.head() + Vector2(100, 0)
	game._indulge("sleepyhead")
	eq(snek._interest, garden.pieces["rock:0"].position, "a warm rock is a favorite nap spot")
	game._indulge("curious")
	eq(snek._interest, garden.pieces["fern:0"].position, "sniff the nearest piece")
	game.state.eaten.berry = 2
	game.state.wish = "blue"
	game._indulge("foodie")
	game._update_thought()
	ok(game._thought_heart.visible and game._thought_snack.texture == load("res://art/snacks/blue.svg"), "a real wish takes priority")
	await close()


func test_daily_wishes_from_menu_to_reward() -> void:
	await boot(func(st: GameState) -> void:
		st.level = 2
		st.hearts = 100)
	var st: GameState = game.state
	var ui: GameUI = game.ui
	eq(st.daily_day, GameState.today(), "open today's wishes on a returning save")
	# Pick a future cycle boundary for pets, flowers and snacks, regardless of local date.
	var day := (GameState.today() / 12 + 1) * 12
	st.start_daily(day)
	ui._pick_tab("menu")
	ui._list.get_child(0).pressed.emit()
	eq(ui.tab, "daily", "daily page is reachable")
	ui._list.get_child(1).find_children("*", "Button", true, false)[0].pressed.emit()
	ok(not ui.sheet_open, "pet shortcut returns to the garden")
	for i in 12:
		click(on_snek())
	eq(st.daily_done(), 1, "pets grant a wish")
	ui._pick_tab("stats")
	ui._list.get_child(0).pressed.emit()
	ui._list.get_child(3).find_children("*", "Button", true, false)[0].pressed.emit()
	eq(ui.tab, "snack", "snack shortcut opens Feed")
	game._on_action("snack", "berry", 2)
	eq(st.daily_progress.snacks, 0, "wait for the bites")
	ui._pick_tab("daily")
	play(25)
	eq([st.daily_done(), st.wish_days], [2, 1], "full meals trigger the automatic gift")
	var saved: GameState = SaveStore.new(SAVE).recover(Time.get_unix_time_from_system())
	eq([saved.wish_days, saved.daily_done()], [1, 2], "reward and receipt saved together")
	var paid := st.daily_hearts
	ui._list.get_child(2).find_children("*", "Button", true, false)[0].pressed.emit()
	var trail: FireflyTrail = game.garden.trail
	ok(trail.active, "flower shortcut starts the trail")
	for flower in trail.flowers:
		trail.begin(flower)
		trail.drawing = false
		play(10)
	eq([st.daily_done(), st.wish_days, st.daily_hearts], [3, 1, paid], "the optional third wish earns no second gift")
	await close()


func test_daily_wishes_other_activities_and_rollover() -> void:
	await boot(func(st: GameState) -> void: st.level = 4)
	var st: GameState = game.state
	var ui: GameUI = game.ui
	var day := (GameState.today() / 12 + 1) * 12
	st.start_daily(day + 1)
	game._pet(game.garden.snek.head())
	eq(st.daily_progress.boops, 0, "a regular pet isn't a boop")
	for i in 3:
		game._boop(game.garden.snek.face())
	ui._pick_tab("daily")
	ui._visit_wish("bubbles")
	ok(game.garden.bubbles.running, "bubbles shortcut")
	for i in 15:
		game._bubble_popped(Vector2.ZERO, false, i + 1, i % 2 == 0)
	eq([st.daily_done(), st.wish_days], [2, 1], "both players' pops count")
	game._back()
	st.start_daily(day + 2)
	ui._pick_tab("daily")
	ui._visit_wish("bath")
	game._back()
	eq(st.daily_progress.bath, 0, "leaving the bath early doesn't count")
	game._on_action("bath", "", 1)
	game._bathed()
	eq(st.daily_progress.bath, 1, "full bath")
	game._on_action("trail", "", 1)
	var trail: FireflyTrail = game.garden.trail
	trail.begin(Vector2.ZERO)
	trail.drawing = false
	play(4)
	eq(st.daily_progress.lights, 1, "only visited lights count")
	game._back()
	ui._pick_tab("daily")
	st.daily_day = GameState.today() - 1
	game._new_day()
	eq([st.daily_day, st.daily_done(), st.wish_days], [GameState.today(), 0, 1], "rollover refreshes an open page")
	await close()


func test_garden_stories_wait_for_an_actual_encounter() -> void:
	await boot()
	var garden: Garden = game.garden
	var st: GameState = game.state
	game._welcome(90.0, 10.0)
	play(0.2)
	eq(garden.snek.whim, "", "wait for welcome card dismissal")
	game.ui.close_modal()
	play(5)
	eq(st.stories.welcome, 1, "one welcome after a break")
	garden.weather.start(20)
	play(4)
	eq(st.stories.raindrops, 1, "one taste per shower")
	garden.invite("ladybug")
	var guest := garden.critter
	guest.position = garden.snek.head() + Vector2(120, 0)
	guest._goal = guest.position
	play(0.1)
	eq(garden.snek.whim, "duet", "settled visitor gets Snek's attention")
	garden.remove_critter()
	play(2)
	eq(st.stories.duet, 0, "departed visitor can't reply")
	garden.invite("ladybug")
	guest = garden.critter
	guest.position = garden.snek.head() + Vector2(100, 0)
	guest._goal = guest.position
	play(3)
	eq([st.stories.duet, guest.greeted, st.critters.ladybug], [1, false, 0], "a duet leaves the gift for the player")
	guest._process(0.2)
	ok(guest._joy == 0, "the visitor listens first")
	guest._process(0.3)
	ok(guest._joy > 0, "the guest responds")
	game._greet()
	eq(st.critters.ladybug, 1, "greeting still works")
	var saved := SaveStore.new(SAVE).recover(Time.get_unix_time_from_system())
	eq(saved.stories, st.stories, "discoveries checkpoint immediately")
	game.ui.open_journal("stories")
	var labels: Array = game.ui._modal.find_children("*", "Label", true, false)
	ok(labels.any(func(label: Label) -> bool: return label.text == "A tiny duet"), "discovered stories are readable")
	await close()


func test_visitors_wait_during_activities_and_menus() -> void:
	await boot()
	var garden: Garden = game.garden
	garden.summon_butterfly()
	garden.invite("frog")
	var before: float = game._critter_t
	game._on_action("trail", "", 1)
	play(2)
	ok(not garden.critter.is_processing() and not garden.butterfly.is_processing(), "hidden visitors wait")
	eq(game._critter_t, before, "no unseen arrivals")
	game._back()
	game.ui._pick_tab("menu")
	play(1)
	ok(not garden.critter.is_processing(), "menu covers the garden")
	game.ui.close_sheet()
	play(0.1)
	ok(garden.critter.is_processing() and garden.butterfly.is_processing(), "resume both visits")
	await close()


func test_garden_stories_use_visible_furniture_and_time() -> void:
	await boot()
	var garden: Garden = game.garden
	var st: GameState = game.state
	var snek := garden.snek
	var life: GardenLife = game._life
	game._whim_t = 1000
	game._rain_t = 1000
	game._critter_t = 1000
	for key: String in Data.SPOTS:
		var row: Dictionary = Data.SPOTS[key]
		st.decor[key] = 1
		garden.sync_home(st, true)
		snek.reset(1)
		garden.pieces[key + ":0"].position = snek.head() + Vector2(115, 0)
		if row.has("night"):
			snek.night = not row.night
			ok(not life.visit(garden, st, []), "wrong time of day for " + key)
			snek.night = row.night
		var before: int = st.stories[row.key]
		ok(life.visit(garden, st, []), "available " + key)
		eq(snek.whim, row.key, "matching behavior")
		play(3)
		eq(st.stories[row.key], before + 1, "completed visit to " + key)
		st.decor[key] = 0
		garden.sync_home(st, true)
		ok(not life.visit(garden, st, []), "no visit to removed " + key)
	await close()


func test_spine_cache_preserves_animation_and_skin_changes() -> void:
	await boot()
	var snek: Snek = game.garden.snek
	snek.reset(30)
	snek._render()
	var original := snek._buffer.duplicate()
	snek.set_skin("bit")
	snek._render()
	ok(snek._buffer != original, "pixel snapping")
	snek.set_skin("mint")
	snek._render()
	ok(snek._buffer == original, "pixel snapping never corrupts the cached curve")
	snek._t += 0.4
	snek._render()
	ok(snek._buffer != original, "breathing continues while still")
	snek.segments[0] += Vector2(2, 0)
	snek._render()
	eq(snek._sampled[0], snek.head(), "refresh after movement")
	await close()


func test_friend_invitation_from_journal_and_keepsake() -> void:
	await boot(func(st: GameState) -> void:
		st.critters.frog = 5
		st.critters.moth = 6)
	var st: GameState = game.state
	var garden: Garden = game.garden
	var ui: GameUI = game.ui
	eq(st.hats.pal_moth, 1, "old saves catch up on keepsakes")
	game._on_action("invite", "ladybug", 1)
	ok(not garden.critter, "a stranger cannot be called")
	ui.open_journal("critters")
	var buttons := ui._modal.find_children("*", "Button", true, false)
	var invites := buttons.filter(func(b: Button) -> bool: return b.accessibility_name == "Invite Pip")
	eq(invites.size(), 1, "journal offers the friend by name")
	invites[0].pressed.emit()
	ok(not ui.modal_open() and garden.critter.invited, "back to garden with guest")
	eq(garden.critter.key, "frog", "invitation works even with no pond")
	ok(garden.critter._goal.distance_to(garden.snek.head()) < 140, "friend seeks Snek")
	game._on_action("invite", "moth", 1)
	eq(garden.critter.key, "frog", "cannot replace the current guest")
	garden.remove_critter()
	ok(not ui.visitor_present and st.invite_day == 0, "missed visit returns the invitation")
	game._on_action("invite", "frog", 1)
	game._greet()
	game._greet()
	eq([st.critters.frog, st.invite_day, st.hats.pal_frog], [6, GameState.today(), 1], "one tap credit and one gift")
	var saved := SaveStore.new(SAVE).recover(Time.get_unix_time_from_system())
	eq([saved.critters.frog, saved.hats.pal_frog, saved.invite_day], [6, 1, GameState.today()], "save the gift and visit together")
	game._on_action("hat", "pal_frog", 1)
	eq(garden.snek.hat, "pal_frog", "wear the gift")
	garden.remove_critter()
	game._on_action("invite", "moth", 1)
	ok(not garden.critter, "invitation already used")
	game._visit("moth")
	ok(garden.critter and not garden.critter.invited, "natural visitors still come")
	game._greet()
	eq(garden.snek._love, 0.0, "a different friend's gift gets a normal greeting")
	garden.remove_critter()
	game._visit("frog")
	game._greet()
	ok(garden.snek._love > 0, "Pip recognizes the lily pad")
	await close()


func test_friend_routines_leave_greeting_available() -> void:
	await boot()
	var garden: Garden = game.garden
	var snek := garden.snek
	for row in Data.CRITTERS:
		snek.reset(1)
		game.state.critters[row.key] = Data.FRIEND_AT
		game._visit(row.key)
		var guest := garden.critter
		guest.position = guest._goal
		play(1.2)
		eq(snek.whim, "duet", row.friend_name + " meets Snek")
		guest._process(0.5)
		if row.key == "hedgehog":
			ok(guest._nap > 0 and snek.whim == "sleepyhead", "Bramble and Snek nap together")
		else:
			ok(guest._joy > 0, "friend replies")
		ok(not guest.greeted and guest.hit(guest.position + guest._sprite.position), "still tappable")
		game._greet()
		eq(game.state.critters[row.key], Data.FRIEND_AT + 1, "tap counts once")
		ok(guest._wait > 3.0, "friends stay awhile")
		garden.remove_critter()
	eq(game.state.invite_day, 0, "natural visits never spend invitations")
	await close()
