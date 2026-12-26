class_name Game
extends Node2D
## Wires the rules, the garden and the interface together, and owns saving.

const AUTOSAVE_EVERY := 15.0
const STROKE_DISTANCE := 45.0  ## finger travel over Snek per pet, in garden units
const WELCOME_MIN_AWAY := 60.0
const ASLEEP_AFTER := 5.0  ## a longer gap between frames means the app was in the background
const FINGER_SLACK := 14.0

@export var force_phone := false  ## for screenshots: lay out as a phone whatever the screen
var save_path := SaveStore.PATH

var state: GameState
var feeding: Feeding
var store: SaveStore
var garden := Garden.new()
var ui := GameUI.new()
var debug := false
var legacy_saves := SaveStore.legacy_paths()

var _butterfly_t := randf_range(Data.BUTTERFLY_MIN_GAP * 0.5, Data.BUTTERFLY_MAX_GAP * 0.6)
var _critter_t := randf_range(25.0, 50.0)
var _wish_t := 20.0
var _sneeze_t := 45.0
var bubble_rest := 0.0  ## seconds until the bubble wand is full again
var _skins_known: PackedStringArray = []
var _save_t := AUTOSAVE_EVERY
var _clock := 0.0  ## wall time of the last frame
var _stroking := false
var _stroke := 0.0
var _stroke_pets := 0  ## pets in this one stroke; a purr starts on the second
var _last_pointer := Vector2.ZERO
var _thought := Node2D.new()
var _thought_snack := Sprite2D.new()
var _thought_heart := Sprite2D.new()
var _shape := Vector4.ZERO


func _ready() -> void:
	Prefs.load_all()
	debug = OS.is_debug_build() and OS.get_environment("SNEKFEED_DEBUG") == "1"
	add_child(garden)
	add_child(ui)
	_build_thought()
	garden.fx.font = Look.bold if Look.bold else _load_font()
	ui.action.connect(_on_action)
	ui.import_requested.connect(_import)
	ui.reset_requested.connect(_reset)
	garden.bubbles.popped.connect(_bubble_popped)
	garden.bubbles.finished.connect(_bubbles_done)
	store = SaveStore.new(save_path)
	_clock = Time.get_unix_time_from_system()
	var caught_up := _adopt(store.recover(_clock, legacy_saves))
	# Evening players meet the glowshrooms first; everyone else starts in the morning.
	var hour: int = Time.get_datetime_dict_from_system().hour
	garden.time = 0.62 if (hour >= 20 or hour < 6) and state.best_level >= 7 else 0.06
	get_window().size_changed.connect(_fit)
	_fit()
	garden.snek.reset(state.level)
	garden.sync_decor(state.decor, state.care.bowl > 0, true)
	_report_recovery()
	if caught_up:
		_save()


func _load_font() -> Font:
	Look.fonts()
	return Look.bold


## Returns whether the save had rewards waiting, which it now holds.
func _adopt(st: GameState) -> bool:
	state = st
	bubble_rest = state.wand_rest(Time.get_unix_time_from_system())
	var caught_up := state.claim_hats().size() + state.check_achievements().size() > 0
	feeding = Feeding.new(state)
	ui.bind(state, feeding)
	garden.snek.set_level(state.level)
	garden.snek.set_skin(state.skin)
	garden.snek.set_hat(state.hat)
	Sfx.retro = garden.snek.is_retro()
	_skins_known = state.unlocked_skins()
	garden.sync_foods(feeding, feeding.land)
	return caught_up


func _report_recovery() -> void:
	var messages := {
		"invalid_save": "Couldn't read your save. Kept a backup and started fresh.",
		"unsupported_version": "This save is from a newer version. Playing without saving.",
		"read_failed": "Couldn't open your save. Playing without saving.",
		"preserve_failed": "Couldn't back up your broken save. Playing without saving.",
		"checkpoint_failed": "Couldn't save progress. Will try again soon.",
	}
	if store.problem != "":
		ui.toast(messages[store.problem], Data.PEACH)
	if store.imported:
		ui.toast("%s moved in with all your progress!" % state.name, Data.BUTTER)
	_welcome(store.away, store.earned)


func _welcome(away: float, earned: float) -> void:
	if away > WELCOME_MIN_AWAY and earned >= 1.0:
		ui.show_welcome(away, earned)


# --- screen -------------------------------------------------------------------------------


## Pick a canvas size from the physical screen, then lay everything out inside it.
func _fit() -> void:
	var window := get_window()
	var px := Vector2(window.size)
	if px.x < 1.0 or px.y < 1.0:
		return
	var density := maxf(1.0, DisplayServer.screen_get_scale())
	var small := force_phone or minf(px.x, px.y) / density < 560.0
	var compact := small or OS.has_feature("mobile")
	var short := 540.0 if small else 720.0
	var k := short / minf(px.x, px.y)
	var view := (px * k).round()
	# A very square window would starve the garden, so give it more canvas.
	if maxf(view.x, view.y) < short * 1.25 and view.x >= view.y:
		view *= 1.2
	var safe := _safe_insets(px) * (view.x / px.x)
	if Vector4(view.x, view.y, safe.x + safe.y * 7.0, safe.z + safe.w * 7.0) == _shape:
		return
	_shape = Vector4(view.x, view.y, safe.x + safe.y * 7.0, safe.z + safe.w * 7.0)
	window.content_scale_size = Vector2i(view)
	ui.build(view, safe, compact)
	garden.fit(view, ui.free_rect)


func _safe_insets(px: Vector2) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if not safe.has_area():
		return Vector4.ZERO
	return Vector4(
		maxf(0, safe.position.x), maxf(0, safe.position.y),
		maxf(0, px.x - safe.end.x), maxf(0, px.y - safe.end.y))


# --- loop ------------------------------------------------------------------------------------


func _process(delta: float) -> void:
	_notice_absence()
	var dt := minf(delta, 0.1)
	state.tick(dt)
	var meal := feeding.advance(dt)
	if not meal.is_empty():
		_eaten(meal)
	garden.sync_foods(feeding, _landed)

	var snek := garden.snek
	snek.blessed = move_toward(snek.blessed, 1.0 if state.frenzy_left > 0.0 else 0.0, dt * 2.0)
	snek.curiosity = Vector2.INF
	if garden.butterfly:
		snek.curiosity = garden.butterfly.position
	elif garden.critter:
		snek.curiosity = garden.critter.position
	garden.bubbles.paused = ui.modal_open()
	snek.toy = garden.bubbles.nearest(snek.face()) if garden.bubbles.running and not garden.bubbles.paused else Vector2.INF
	snek.advance(dt, feeding, garden.food_positions(), state.tummy > Data.TUMMY_MAX * 0.85)
	if garden.bubbles.running and not garden.bubbles.paused:
		garden.bubbles.touch(snek.face(), snek.head_radius() * 0.8, true)
	bubble_rest = maxf(0.0, bubble_rest - dt)
	ui.show_bubbles(state.best_level >= Data.BUBBLE_UNLOCK, garden.bubbles, bubble_rest)
	Sfx.night = garden.night()
	Sfx.hush = 1.0 if garden.bubbles.running else 0.0
	if snek.wants_zzz():
		garden.fx.zzz(snek.face() + Vector2(0.9, -0.9) * snek.head_radius())
	_sneeze_t -= dt
	if _sneeze_t <= 0.0:
		_sneeze_t = randf_range(70.0, 160.0)
		if snek.sneeze():
			Sfx.play("sneeze")
	_update_thought()

	_butterfly_t -= dt
	if _butterfly_t <= 0.0:
		_butterfly_t = randf_range(Data.BUTTERFLY_MIN_GAP, Data.BUTTERFLY_MAX_GAP)
		garden.summon_butterfly()
	_critter_t -= dt
	if _critter_t <= 0.0:
		_critter_t = randf_range(Data.CRITTER_MIN_GAP, Data.CRITTER_MAX_GAP)
		var visitor := state.pick_critter(garden.night() > 0.5, randf())
		if visitor != "":
			garden.invite(visitor)

	_wish_t -= dt
	if _wish_t <= 0.0:
		_wish_t = randf_range(Data.WISH_MIN_GAP, Data.WISH_MAX_GAP) * 1.6
		state.make_wish(randf())
	snek.night = garden.night() > 0.5
	if state.mood > 80.0 and snek.state in [Snek.Mood.IDLE, Snek.Mood.WANDER] and randf() < dt * 0.16:
		garden.fx.hum(snek.face() + Vector2(0.9, -1.1) * snek.head_radius())

	_save_t -= dt
	if _save_t <= 0.0:
		_check_badges()
		_offer_gift()
		_save()


func _offer_gift() -> void:
	if garden.gift == null and state.gift_ready(GameState.today()):
		garden.show_gift()


## Phones, sleeping laptops and hidden browser tabs all stop calling _process. Whatever the
## reason, a long gap on the wall clock is time away and earns the ordinary offline credit.
func _notice_absence(now := -1.0) -> void:
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	var gap := now - _clock
	_clock = now
	if gap > ASLEEP_AFTER:
		_welcome(gap, state.credit_away(gap))
		_save()


func _notification(what: int) -> void:
	if state == null:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_stop_stroking()
			garden.snek.pointer = Vector2.INF
			_save()  # the system may close us without another word
		NOTIFICATION_WM_CLOSE_REQUEST:
			_quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back()


func _back() -> void:
	if ui.modal_open():
		ui.close_modal()
	elif not OS.has_feature("web"):
		_quit()


func _quit() -> void:
	_notice_absence()
	_save()
	get_tree().quit()


func _save() -> void:
	_save_t = AUTOSAVE_EVERY
	if not store.write(state, Time.get_unix_time_from_system()) and store.can_save:
		ui.toast("Couldn't save progress. Will try again soon.", Data.PEACH)


# --- input ---------------------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(_to_garden(event.position))
		else:
			_stop_stroking()
			if DisplayServer.is_touchscreen_available():
				garden.snek.pointer = Vector2.INF  # a lifted finger isn't anywhere
	elif event is InputEventMouseMotion:
		var p := _to_garden(event.position)
		garden.snek.pointer = p
		if garden.bubbles.running and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			garden.bubbles.touch(p, _slack())  # swiping through bubbles pops them all
		if _stroking and garden.snek.hit(p, _slack()):
			_stroke += p.distance_to(_last_pointer)
			if _stroke >= STROKE_DISTANCE:
				_stroke = 0.0
				_pet(p)
		_last_pointer = p
	elif event.is_action_pressed("ui_cancel"):
		_back()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M: _on_action("mute", "", 1)
			KEY_J: ui.open_journal()
			KEY_B when not debug: _on_action("bubbles", "", 1)
			KEY_H when debug: state.earn(maxf(1000.0, state.hearts * 9.0))
			KEY_L when debug: _level_up(state.gain_xp(Data.xp_needed(state.level) - state.xp))
			KEY_B when debug: garden.summon_butterfly()
			KEY_C when debug: garden.invite(Data.CRITTERS.pick_random().key)
			KEY_N when debug: garden.time = fposmod(garden.time + 0.1, 1.0)


func _to_garden(p: Vector2) -> Vector2:
	return (p - garden.position) / garden.scale


func _slack() -> float:
	return FINGER_SLACK if DisplayServer.is_touchscreen_available() else 0.0


func _stop_stroking() -> void:
	_stroking = false
	Sfx.purring = false


func _press(p: Vector2) -> void:
	if garden.bubbles.running and garden.bubbles.touch(p, _slack() + 4.0):
		pass
	elif garden.butterfly and garden.butterfly.hit(p, _slack()):
		_catch_butterfly()
	elif garden.gift_hit(p, _slack()):
		_open_gift()
	elif garden.critter and garden.critter.hit(p, _slack()):
		_greet()
	elif garden.snek.hit(p, _slack()):
		_stroking = true
		_stroke = 0.0
		_stroke_pets = 0
		if garden.snek.snoot_hit(p):
			_boop(p)
		else:
			_pet(p)
		_last_pointer = p


# --- events ------------------------------------------------------------------------------------------


## A pet, but on the snoot.
func _boop(p: Vector2) -> void:
	_pet(p, "boop")
	garden.snek.booped()
	garden.fx.popup(garden.snek.face() - Vector2(0, garden.snek.head_radius() * 1.5), "boop!", Data.LILAC_DEEP, 26)


func _pet(p: Vector2, sound := "pet") -> void:
	var value := state.pet()
	garden.snek.petted()
	garden.fx.hearts(p - Vector2(0, 10), 3)
	garden.fx.popup(p - Vector2(0, 30), "+" + Num.short(value))
	ui.punch_hearts()
	Sfx.play(sound)
	if _stroking and _stroke_pets >= 1:
		Sfx.purring = true
	_stroke_pets += 1
	Prefs.buzz(12)
	if state.pets % 10 == 0:
		_check_badges()


func _landed(id: int) -> void:
	feeding.land(id)
	Sfx.play("plop")
	if garden.foods.has(id):
		garden.fx.crumbs(garden.foods[id].position + Vector2(0, 8), Color8(170, 215, 185), 5)


func _eaten(meal: Dictionary) -> void:
	var snek := garden.snek
	var row := Data.snack(meal.key)
	snek.swallow()
	var at := snek.head()
	garden.fx.crumbs(at + Vector2(0, 8), row.color, 9)
	garden.fx.hearts(at - Vector2(0, 20), 2)
	garden.fx.popup(at - Vector2(0, 44), "+%s growth" % Num.short(row.xp + meal.bonus), Data.LILAC_DEEP, 20)
	Sfx.play("munch")
	if meal.bonus > 0.0:
		_wish_t = randf_range(Data.WISH_MIN_GAP, Data.WISH_MAX_GAP)
		snek.adore()
		garden.fx.hearts(at - Vector2(0, 24), 12)
		garden.fx.ring(at, Data.PINK, 100)
		ui.toast("Just what %s wanted!" % state.name, Data.PINK, "snacks/" + meal.key)
		Sfx.play("greet")
	if meal.levels > 0:
		_level_up(meal.levels)
	_check_badges()


func _level_up(levels: int) -> void:
	var snek := garden.snek
	snek.set_level(state.level)
	snek.celebrate()
	garden.fx.ring(snek.head(), Data.BUTTER, 110)
	garden.fx.sparkles(snek.head(), 30, Data.BUTTER, 70)
	Sfx.play("level")
	Prefs.buzz(30)
	ui.punch_level()
	for lv in range(maxi(2, state.level - levels + 1), state.level + 1):
		var fresh := state.unlocks_at(lv)
		ui.toast("%s grew to Lv %d!%s" % [state.name, lv, "  New: " + ", ".join(fresh) if fresh.size() > 0 else ""], Data.BUTTER)
	ui.refresh(true)


func _catch_butterfly() -> void:
	var at := garden.butterfly.position
	garden.remove_butterfly()
	var reward := state.butterfly_reward(randf())
	garden.fx.ring(at, Data.BUTTER, 90)
	garden.fx.sparkles(at, 26, Data.BUTTER, 80)
	Sfx.play("flutter")
	Prefs.buzz(25)
	match reward.kind:
		"lucky":
			garden.fx.popup(at - Vector2(0, 20), "+" + Num.short(reward.amount), Data.PINK_DEEP, 32)
			ui.toast("Lucky butterfly! +%s hearts" % Num.short(reward.amount), Data.BUTTER, "icons/heart")
		"frenzy":
			ui.toast("Butterfly blessing! Hearts x%d for %ds" % [int(Data.FRENZY_MULT), int(reward.amount)], Data.BUTTER)
		"feast":
			feeding.feast()
			ui.toast("Butterfly feast! Free snacks rain down", Data.BUTTER)
	_check_badges()


func _open_gift() -> void:
	var at := garden.gift.position - Vector2(0, 24)
	garden.remove_gift()
	var inside := state.open_gift(GameState.today())
	if inside.is_empty():
		return
	for color: Color in [Data.PINK, Data.BUTTER, Data.MINT, Data.LILAC]:
		garden.fx.sparkles(at, 12, color, 90)
	garden.fx.ring(at, Data.BUTTER, 110)
	garden.fx.popup(at - Vector2(0, 26), "+" + Num.short(inside.hearts), Data.PINK_DEEP, 32)
	garden.snek.adore()
	var also := " and %d Shimmer Scales" % inside.scales if inside.scales > 0 else ""
	ui.toast("Present no. %d: %s hearts%s" % [state.visits, Num.short(inside.hearts), also], Data.BUTTER, "fx/gift")
	Sfx.play("badge")
	Prefs.buzz(30)
	_check_badges()
	_save()


func _greet() -> void:
	var c := garden.critter
	var first: bool = state.critters[c.key] == 0
	var gift := state.greet_critter(c.key)
	c.greet()
	garden.fx.hearts(c.position - Vector2(0, 40), 6)
	garden.fx.popup(c.position - Vector2(0, 60), "+" + Num.short(gift), Data.PINK_DEEP, 26)
	Sfx.play("greet")
	Prefs.buzz(20)
	var row := Data.find(Data.CRITTERS, c.key)
	if first:
		ui.toast("%s joined your journal!" % row.name, Data.MINT, "critters/" + c.key)
	_check_badges()


func _bubble_time() -> bool:
	if ui.modal_open() or garden.bubbles.running or bubble_rest > 0.0 or state.best_level < Data.BUBBLE_UNLOCK:
		return false
	bubble_rest = Data.BUBBLE_REST
	state.wand_ready_at = Time.get_unix_time_from_system() + bubble_rest
	_save()  # restarting must not refill the wand
	garden.bubbles.start()
	Sfx.play("blow")
	ui.toast("Bubble time! Pop them to play a tune", Data.SKY, "icons/bubbles")
	return true


func _bubble_popped(at: Vector2, golden: bool, combo: int, by_snek: bool) -> void:
	var value := state.pop_bubble(golden, combo)
	Sfx.play("pop", garden.bubbles.pitch())
	garden.fx.sparkles(at, 12 if golden else 4, Data.BUTTER if golden else Data.WHITE, 60)
	garden.fx.hum(at)  # a note, not a number: this is a song, and Snek is the thing to look at
	if golden:
		Sfx.play("chime")
		garden.fx.popup(at, "+" + Num.short(value), Data.PINK_DEEP, 28)
		garden.fx.ring(at, Data.BUTTER, 80)
		Prefs.buzz(20)
	else:
		Prefs.buzz(8)
	if by_snek:
		garden.snek.petted()
	if combo % 10 == 0:
		garden.fx.popup(at - Vector2(0, 34), "%d in a row!" % combo, Data.LILAC_DEEP, 30)
		garden.fx.hearts(garden.snek.face(), 6)
	ui.punch_hearts()


func _bubbles_done(count: int) -> void:
	if count > 0:
		var amount := state.finish_bubbles(count)
		var at := garden.snek.face()
		garden.snek.adore()
		garden.fx.hearts(at, 14)
		garden.fx.ring(at, Data.SKY, 130)
		garden.fx.popup(at - Vector2(0, 60), "+" + Num.short(amount), Data.PINK_DEEP, 32)
		ui.toast("%d bubbles! +%s hearts" % [count, Num.short(amount)], Data.SKY, "icons/bubbles")
		Sfx.play("finale")
	_check_badges()
	_save()


## Earned hats and skins arrive with the badges.
func _check_wardrobe() -> void:
	var fresh := state.claim_hats()
	for hat in fresh:
		ui.toast("New hat: %s!" % hat.name, Data.LILAC, "hats/" + hat.key)
	var skins := state.unlocked_skins()
	for key in skins:
		if key not in _skins_known:
			var row := Data.find(Data.SKINS, key)
			ui.toast("New skin: %s!" % row.name, Data.LILAC, "icons/scale")
			fresh.append(row)
	_skins_known = skins
	if not fresh.is_empty():
		Sfx.play("hat")
		garden.fx.sparkles(garden.snek.face(), 20, Data.LILAC, 70)
		if ui.tab == "shed":
			ui.rebuild_list()


func _check_badges() -> void:
	_check_wardrobe()
	for a in state.check_achievements():
		ui.toast("%s: +2%% hearts" % a.name, Data.BUTTER, "icons/badge")
		Sfx.play("badge")


func _on_action(kind: String, key: String, count: int) -> void:
	var done := true
	match kind:
		"mute":
			Sfx.muted = not Sfx.muted
		"bubbles":
			done = _bubble_time()
		"backup":
			state.saved_at = Time.get_unix_time_from_system()
			ui.backup_text = SaveStore.export_text(state)
		"snack":
			var why := feeding.denial(key)
			done = feeding.buy(key) >= 0
			if done:
				Sfx.play("buy")
			elif why == "cap":
				ui.toast("That's plenty of snacks for now!")
			elif why == "full":
				ui.toast("%s's tummy is full! Time to digest a bit." % state.name, Data.PEACH)
		"decor":
			var had: int = state.decor[key]
			done = state.buy_decor(key, count)
			if done:
				Sfx.play("buy")
				garden.sync_decor(state.decor, state.care.bowl > 0)
				if had >= Data.find(Data.DECOR, key).cap:
					garden.bump(key)
				_check_badges()
		"care":
			done = state.buy_care(key)
			if done:
				Sfx.play("buy")
				garden.sync_decor(state.decor, state.care.bowl > 0)
				ui.toast("%s is now Lv %d" % [Data.find(Data.CARE, key).name, state.care[key]])
		"name":
			state.name = GameState.tidy_name(key)
		"skin":
			done = key in state.unlocked_skins()
			if done:
				state.skin = key
				_dress()
		"hat":
			if state.hats.get(key, 0) > 0:
				state.hat = "" if state.hat == key else key
				_dress()
			else:
				done = state.buy_hat(key)
				if done:
					_dress()
					_check_badges()
					_save()
		"shed":
			_shed()
		_:
			done = false
	if not done:
		Sfx.play("deny")
	ui.refresh(true)


func _dress() -> void:
	garden.snek.set_skin(state.skin)
	garden.snek.set_hat(state.hat)
	garden.snek.celebrate()
	garden.fx.sparkles(garden.snek.face(), 18, Data.LILAC, 60)
	Sfx.retro = garden.snek.is_retro()
	Sfx.play("hat")
	ui.rebuild_list()


func _shed() -> void:
	var gain := feeding.shed()
	if gain == 0:
		Sfx.play("deny")
		return
	var snek := garden.snek
	for i in range(0, snek.segments.size(), 4):
		garden.fx.sparkles(snek.segments[i], 5, Data.LILAC, 40)
	garden.fx.ring(snek.head(), Data.LILAC, 200)
	snek.reset(state.level)
	snek.set_skin(state.skin)
	Sfx.retro = snek.is_retro()
	_skins_known = state.unlocked_skins()  # the toast below announces the new one
	garden.bubbles.stop()
	snek.celebrate()
	garden.sync_decor(state.decor, false)
	garden.remove_critter()
	var news := "%s has a brand new skin! +%d Shimmer Scales" if state.sheds < Data.SHED_SKINS else "%s feels brand new! +%d Shimmer Scales"
	ui.toast(news % [state.name, gain], Data.BUTTER, "icons/scale")
	Sfx.play("shed")
	Prefs.buzz(60)
	_check_badges()
	ui.rebuild_list()
	_save()


func _import(text: String) -> void:
	var now := Time.get_unix_time_from_system()
	var result := SaveStore.import_text(text, now)
	if result.has("error"):
		ui.toast("That code doesn't look right. Nothing was changed.", Data.PEACH)
		Sfx.play("deny")
		return
	var st: GameState = result.state
	st.saved_at = now  # moving a save between devices is not time away
	_replace(st)
	ui.toast("Welcome home, %s!" % state.name, Data.BUTTER)


func _reset() -> void:
	_replace(GameState.new())


func _replace(st: GameState) -> void:
	ui.close_modal()
	garden.remove_butterfly()
	garden.remove_critter()
	garden.remove_gift()
	garden.bubbles.stop()
	_adopt(st)
	garden.snek.reset(st.level)
	garden.sync_decor(st.decor, st.care.bowl > 0, true)
	ui.rebuild_list()
	_save()


# --- thought bubble -------------------------------------------------------------------------------------


func _build_thought() -> void:
	_thought.draw.connect(func() -> void:
		for c: Array in [[Vector2(-20, 32), 4.0], [Vector2(-12, 22), 6.5], [Vector2.ZERO, 24.0]]:
			_thought.draw_circle(c[0], c[1] + 1.8, Color(Data.INK, 0.18), true, -1.0, true)
			_thought.draw_circle(c[0], c[1], Color.WHITE, true, -1.0, true))
	_thought.add_child(_thought_snack)
	_thought_heart.texture = preload("res://art/icons/heart.svg")
	_thought_heart.scale = Vector2.ONE * 20.0 / _thought_heart.texture.get_width()
	_thought_heart.position = Vector2(17, -17)
	_thought.add_child(_thought_heart)
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	for part: CanvasItem in [_thought, _thought_snack, _thought_heart]:
		part.material = bright
	_thought.visible = false
	_thought.z_index = 2
	garden.add_child(_thought)


func _update_thought() -> void:
	var craving := state.wish != ""
	_thought.visible = (craving or state.is_peckish()) and feeding.snacks.is_empty() and garden.snek.state != Snek.Mood.SLEEP
	_thought_heart.visible = craving
	if not _thought.visible:
		return
	var tex: Texture2D = load("res://art/snacks/%s.svg" % (state.wish if craving else state.best_snack()))
	_thought_snack.texture = tex
	_thought_snack.scale = Vector2.ONE * 32.0 / tex.get_width()
	var side := garden.snek.head_radius() * 1.35
	var at := garden.snek.face() + Vector2(side, -side * 1.4)
	if at.x > garden.area.size.x - 30.0:
		at.x -= side * 2.0
	_thought.position = at.clamp(Vector2(30, 30), garden.area.size - Vector2(30, 30))
