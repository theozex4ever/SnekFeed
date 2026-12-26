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
	ok(game.state.pets >= 4, "stroking keeps petting: %d" % game.state.pets)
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
		eq(game.garden._shown[d.key].size(), 1, "drawn " + d.key)
	ok(game.garden._bowl != null, "bowl appears")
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
	game.ui._shed_button.pressed.emit()
	eq(game.state.sheds, 0, "first press only asks")
	game.ui._shed_button.pressed.emit()
	eq([game.state.sheds, game.state.level, game.state.skin], [1, 1, "peach"], "shed")
	eq(game.garden._shown.pebble.size(), 0, "garden cleared")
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


func test_import_and_reset() -> void:
	await boot()
	var st := GameState.new(0.0)
	st.level = 12
	st.decor.house = 1
	game._import(SaveStore.export_text(st))
	eq([game.state.level, game.garden._shown.house.size(), game.garden.snek.level], [12, 1, 12], "imported")
	ok(game.state.hearts < 1000.0, "moving a save is not time away")
	game._import("nonsense")
	eq(game.state.level, 12, "a bad code changes nothing")
	game._reset()
	eq([game.state.level, game.garden._shown.house.size()], [1, 0], "started over")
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


func test_bubble_time() -> void:
	await boot(func(st: GameState) -> void: st.level = 6)
	play(0.1)
	ok(game.ui._wand.visible, "the wand is waiting")
	var bubbles: Bubbles = game.garden.bubbles
	game.ui._wand.pressed.emit()
	ok(bubbles.running, "bubbles fly")
	var tapped := 0
	for i in 60 * 30:
		game._process(1.0 / 30.0)
		bubbles.advance(1.0 / 30.0)
		if i == 60 and not bubbles._bubbles.is_empty():
			var b: Bubbles.Bubble = bubbles._bubbles[-1]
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
		st.visits = 7)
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
	game.ui.tab = "shed"
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1200, 540), Vector2i(540, 1170), Vector2i(1024, 768)]:
		tree.root.size = size
		game._fit()
		game.ui.rebuild_list()
		await tree.process_frame
		await tree.process_frame
		for b: Button in game.ui._list.find_children("*", "Button", true, false):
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
