extends SceneTree
## Staged screenshots for store pages and for checking layouts by eye. Needs a real renderer:
##   godot --path godot -s res://tests/shots.gd -- <output folder> [scene name ...]
## Exits 1 on an unknown scene, a wrong size, a script error or an image that cannot be saved.

const NICE_HOME := {
	"house:0": [-0.22, -0.2], "pebble:0": [0.05, -0.32],
	"mush:0": [-0.36, -0.12], "mush:1": [-0.08, -0.26], "mush:2": [0.36, -0.06], "mush:3": [0.24, 0.32],
	"mush:4": [0.31, 0.36], "mush:5": [0.38, 0.32], "fern:0": [-0.06, 0.16],
}
const SCENES := {
	"start": [Vector2i(1280, 720), {}],
	"wish": [Vector2i(1280, 720), {level = 5, time = 0.2, wish = "berry", gift = true}],
	"adore": [Vector2i(1280, 720), {level = 9, time = 0.56, love = true}],
	"day": [Vector2i(1920, 1080), {level = 18, sheds = 1, time = 0.3}],
	"night": [Vector2i(1920, 1080), {level = 33, sheds = 6, time = 0.8, tab = "decor", hat = "wizard"}],
	"wardrobe": [Vector2i(1920, 1080), {level = 24, sheds = 4, time = 0.3, tab = "shed", hat = "flower"}],
	"retro": [Vector2i(1280, 720), {level = 16, sheds = 1, time = 0.3, skin = "bit", hat = "wizard", tab = "shed", scroll = 480}],
	"arcade": [Vector2i(1280, 720), {level = 9, sheds = 1, time = 0.3, skin = "arcade", tab = "shed", scroll = 1200}],
	"pocket": [Vector2i(1280, 720), {level = 20, sheds = 1, time = 0.3, skin = "pocket", hat = "duck"}],
	"bubbles": [Vector2i(1280, 720), {level = 12, sheds = 7, time = 0.3, hat = "cowboy", bubbles = true}],
	# For the README. Sprout only, and never the wardrobe, so that no skin is given away.
	"readme_feed": [Vector2i(1600, 900), {level = 13, time = 0.3, skin = "mint", tummy = 12.0, hungry = ["berry", "blue"]}],
	"readme_bubbles": [Vector2i(1600, 900), {level = 12, time = 0.25, skin = "mint", tab = "care", bubbles = true}],
	"readme_arrange": [Vector2i(1600, 900), {level = 17, time = 0.3, skin = "mint", arrange = true, places = NICE_HOME}],
	"readme_rain": [Vector2i(1600, 900), {level = 18, time = 0.3, skin = "mint", rain = 60.0}],
	"readme_night": [Vector2i(1600, 900), {level = 27, time = 0.8, skin = "mint"}],
	"skin_dragon": [Vector2i(1280, 720), {level = 14, sheds = 1, time = 0.3, skin = "dragon"}],
	"skin_boba": [Vector2i(1280, 720), {level = 11, sheds = 1, time = 0.3, skin = "boba"}],
	"skin_calico": [Vector2i(1280, 720), {level = 14, sheds = 1, time = 0.3, skin = "calico"}],
	"skin_axolotl": [Vector2i(1280, 720), {level = 7, sheds = 1, time = 0.3, skin = "axolotl"}],
	"skin_ghost": [Vector2i(1280, 720), {level = 14, sheds = 1, time = 0.8, skin = "ghost"}],
	"skin_gold_dragon": [Vector2i(1280, 720), {level = 20, sheds = 1, time = 0.3, skin = "gold_dragon"}],
	"skin_mermaid": [Vector2i(1280, 720), {level = 20, sheds = 1, time = 0.3, skin = "mermaid"}],
	"skin_gold_night": [Vector2i(1280, 720), {level = 28, sheds = 1, time = 0.8, skin = "gold_dragon"}],
	"rain": [Vector2i(1920, 1080), {level = 17, sheds = 1, time = 0.3, rain = 60.0, tab = "decor"}],
	"rain_night": [Vector2i(1280, 720), {level = 27, sheds = 3, time = 0.8, rain = 60.0}],
	"rainbow": [Vector2i(1280, 720), {level = 14, sheds = 2, time = 0.3, rain = 0.9}],
	"arrange": [Vector2i(1920, 1080), {level = 17, sheds = 1, time = 0.3, arrange = true}],
	"phone_arrange": [Vector2i(540, 1170), {level = 17, sheds = 1, time = 0.3, arrange = true}],
	"toasty": [Vector2i(1280, 720), {level = 9, sheds = 1, time = 0.3, skin = "mermaid", tab = "decor", tasty = true}],
	"phone_toasty": [Vector2i(540, 1170), {level = 9, sheds = 1, time = 0.3, hat = "bow", tasty = true}],
	"skin_sky": [Vector2i(1280, 720), {level = 14, sheds = 3, time = 0.3}],
	"skin_rose": [Vector2i(1280, 720), {level = 14, sheds = 5, time = 0.3}],
	"journal": [Vector2i(1280, 720), {level = 24, sheds = 4, time = 0.3, open = "journal"}],
	"badges": [Vector2i(1280, 720), {level = 24, sheds = 4, time = 0.3, open = "badges"}],
	"settings": [Vector2i(1280, 720), {level = 12, sheds = 1, time = 0.3, open = "settings"}],
	"welcome": [Vector2i(1280, 720), {level = 12, sheds = 1, time = 0.1, open = "welcome"}],
	"phone_wide": [Vector2i(1200, 540), {level = 14, sheds = 2, time = 0.3, hat = "bow"}],
	"phone_tall": [Vector2i(540, 1170), {level = 22, sheds = 3, time = 0.3, hat = "party", tab = "decor"}],
	"phone_night": [Vector2i(540, 1170), {level = 38, sheds = 9, time = 0.8, hat = "crown"}],
	"phone_settings": [Vector2i(540, 1170), {level = 12, time = 0.3, open = "settings"}],
	"play_bath": [Vector2i(1080, 1920), {level = 8, time = 0.3, bath = true, hat = "duck"}],
	"play_tidy": [Vector2i(1080, 1920), {level = 8, time = 0.3, tidy = true}],
	"play_care": [Vector2i(1080, 1920), {level = 8, time = 0.3, tab = "care"}],
	"play_trail": [Vector2i(1080, 1920), {level = 11, time = 0.8, hat = "bow", trail = true}],
	"play_snacks": [Vector2i(1080, 1920), {level = 11, time = 0.3, tab = "snack"}],
	"play_1_feed": [Vector2i(1080, 1920), {level = 14, sheds = 2, time = 0.3, hat = "bow"}],
	"play_2_night": [Vector2i(1080, 1920), {level = 33, sheds = 6, time = 0.8, hat = "wizard", tab = "decor"}],
	"play_3_wardrobe": [Vector2i(1080, 1920), {level = 24, sheds = 4, time = 0.3, hat = "flower", tab = "shed", scroll = 440}],
	"play_5_bubbles": [Vector2i(1080, 1920), {level = 12, sheds = 7, time = 0.3, hat = "cowboy", bubbles = true}],
	"play_4_journal": [Vector2i(1080, 1920), {level = 24, sheds = 4, time = 0.3, open = "journal"}],
	"tablet": [Vector2i(1024, 768), {level = 26, sheds = 7, time = 0.64, hat = "chef"}],
}


var _log: Logger = preload("res://tests/error_log.gd").new()
var _failed := false


func _initialize() -> void:
	OS.add_logger(_log)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var wanted := args.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	for scene in wanted:
		if not SCENES.has(scene):
			_fail("unknown scene " + scene)
	for scene: String in SCENES:
		if wanted.is_empty() or scene in wanted:
			await _shoot(scene, out)
			for e: String in _log.take().slice(0, 4):
				_fail("%s script error: %s" % [scene, e])
	OS.remove_logger(_log)
	quit(1 if _failed else 0)


func _fail(what: String) -> void:
	_failed = true
	printerr("FAIL ", what)


## An arranged home, with one more piece in the hand.
func _furnish(game: Node, nice: Dictionary) -> void:
	game.ui.action.emit("arrange", "", 1)
	game.garden.keep_places()
	var at := {"house:0": [-0.05, -0.18], "pond:0": [0.16, -0.05], "lantern:0": [-0.2, -0.1]}
	for id: String in at:
		if game.state.places.has(id):
			game.state.places[id] = at[id]
	for i in 4:
		game.state.places["mush:%d" % i] = [0.06 + i * 0.07, 0.12 + 0.02 * (i % 2)]
	for id: String in nice:
		game.state.places[id] = nice[id]
	game.state.places["fern:3"] = []
	game.garden.settle()
	game.ui.rebuild_list()


func _shoot(scene: String, out: String) -> void:
	seed(scene.hash())
	var o: Dictionary = SCENES[scene][1]
	# Store shots for phones are taller than most screens, and window managers shrink windows to
	# fit. So lay the game out in a half-size window and draw it offscreen at twice the detail.
	var wanted: Vector2i = SCENES[scene][0]
	var tall := scene.begins_with("play_")
	var stage: Viewport = root
	root.size = wanted / 2 if tall else wanted
	if tall:
		var big := SubViewport.new()
		big.size = wanted
		big.size_2d_override = wanted / 2
		big.size_2d_override_stretch = true
		big.oversampling_override = 2.0
		big.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(big)
		stage = big
	await process_frame
	var save := "user://shots/%s.json" % scene
	DirAccess.make_dir_recursive_absolute("user://shots")
	var st := GameState.new()
	for key: String in ["level", "sheds"]:
		if o.has(key):
			st.set(key, o[key])
	if st.level > 1:
		st.hearts = pow(10.0, 1.5 + st.level * 0.24)
		st.lifetime_hearts = st.hearts * 9.0
		st.pets = 640
		st.snacks_eaten = 212
		st.butterflies = 9
		st.scales = st.sheds * 26
		st.tummy = o.get("tummy", 58.0)
		st.mood = 86.0
		st.xp = Data.xp_needed(st.level) * 0.62
		st.skin = o.get("skin", Data.SKINS[mini(st.sheds, 9)].key)
		var skin := Data.find(Data.SKINS, st.skin)
		if skin.has("stat"):
			var field: String = {snacks = "snacks_eaten"}.get(skin.stat, skin.stat)
			st.set(field, maxi(st.get(field), skin.goal))
		elif skin.has("code"):
			st.gifts[skin.key] = 1
		for d in Data.DECOR:
			if st.level >= d.unlock:
				st.decor[d.key] = clampi((st.level - d.unlock) * 2 + 1, 1, 30)
		for i in Data.SNACKS.size():
			if st.level >= Data.SNACKS[i].unlock:
				st.eaten[Data.SNACKS[i].key] = [214, 96, 51, 33, 12, 6, 3, 1, 1][i]
		st.care = {brush = 6, rub = 4, song = 3, bowl = 2}
		for i in Data.CRITTERS.size():
			if st.critter_invited(Data.CRITTERS[i].key, true) and i != 4:
				st.critters[Data.CRITTERS[i].key] = 7 - i % 5
	if o.has("hat"):
		st.hats[o.hat] = 1
		st.hats.party = 1
		st.hat = o.hat
	st.check_achievements()
	if not o.has("wish"):
		st.gift_day = GameState.today()
	SaveStore.new(save).write(st, Time.get_unix_time_from_system())
	var game: Node = load("res://scenes/main.tscn").instantiate()
	game.save_path = save
	game.legacy_saves.clear()
	game.force_phone = scene.begins_with("play_")
	stage.add_child(game)
	game.garden.time = o.get("time", 0.2)
	if o.has("tab"):
		game.ui._pick_tab(o.tab)
	if o.has("arrange"):
		_furnish(game, o.get("places", {}))
	for i in 420:
		await process_frame
		if i == 60 and o.has("rain"):
			game.garden.weather.start(o.rain)
		if i == 395 and o.has("wish"):
			game.state.wish = o.wish
			game.feeding.snacks.clear()
		if i == 250 and st.level > 1 and not o.has("wish"):
			game.garden.invite(["frog", "bunny", "duck", "hedgehog"].pick_random())
			if not o.has("hungry"):
				game.feeding.feast()
		if i == 60 and o.has("bubbles"):
			game._bubble_time()
		if i == 300 and o.has("scroll"):
			game.ui._scroll.scroll_vertical = o.scroll
		if i == 415 and o.has("hungry"):
			for n: int in o.hungry.size():
				game.feeding._offer(o.hungry[n], "feast", n)
		if i > 180 and i % 48 == 0 and o.has("bubbles"):
			game.garden.bubbles.touch(game.garden.bubbles.nearest(game.garden.snek.head()))
		if i == 390 and st.level > 1 and not o.has("hungry"):
			game.garden.snek.petted()
			game.garden.fx.hearts(game.garden.snek.head() - Vector2(0, 16), 5)
	if o.has("arrange"):
		var fern: Vector2 = game.garden.pieces["fern:0"].position
		game.garden.arranger.grab(fern - Vector2(0, 20))
		game.garden.arranger.carry(fern + Vector2(90, 60))
	if o.has("bath"):
		game._on_action("bath", "", 1)
	if o.has("tidy"):
		game.state.meals_since_clean = 3
	if o.has("trail"):
		game._on_action("trail", "", 1)
		var trail: FireflyTrail = game.garden.trail
		trail.begin(Vector2(-160, -180))
		for i in 40:
			trail.extend(Vector2(-160 + 8 * i, -180 + 10 * i + sin(i * 0.16) * 100))
		trail.drawing = false
	if o.has("tasty"):
		game._tasty()  # caught in the middle of its second on screen
	if o.has("love"):
		game.garden.snek.adore()
	if o.has("wish"):
		game.garden.show_gift()
	elif game.garden.gift:
		game.garden.remove_gift()
	match o.get("open", ""):
		"journal": game.ui.open_journal()
		"badges": game.ui.open_journal("badges")
		"settings": game.ui._open("settings")
		"welcome": game.ui.show_welcome(7.4 * 3600, 48200)
	if o.has("bubbles"):  # let more of them float up
		for i in 330:
			await process_frame
	if o.has("hungry"):  # the moment Snek spots a snack up close
		for i in 1500:
			await process_frame
			if game.garden.snek._near_food:
				break
	for i in 30 if not o.has("hungry") else 6:
		await process_frame
	# Frame the outfit above the open sheet in the store photos.
	if o.get("tab") == "shed" and not o.has("open"):
		var snek: Snek = game.garden.snek
		var centre: Vector2 = game.ui.free_rect.get_center()
		if game.ui.portrait:
			centre.y = lerpf(game.ui.free_rect.position.y, game.ui.panel_rect.position.y, 0.48)
		else:
			centre.x = lerpf(game.ui.free_rect.position.x, game.ui.panel_rect.position.x, 0.48)
		snek.position = game._to_garden(centre) - snek.head()
	RenderingServer.force_draw()
	var shot := stage.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)  # Google Play refuses screenshots with transparency
	if shot.get_size() != wanted:
		_fail("%s is %s, want %s" % [scene, shot.get_size(), wanted])
	var file := out.path_join(scene)
	var saved := shot.save_webp(file + ".webp", true, 0.9) if scene.begins_with("readme_") else shot.save_png(file + ".png")
	if saved != OK:
		_fail(scene + " could not be saved")
	print(scene, " ", shot.get_size(), " fps ", Engine.get_frames_per_second())
	game.queue_free()
	await process_frame
	if stage != root:
		stage.queue_free()
	await process_frame
