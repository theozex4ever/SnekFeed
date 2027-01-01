class_name Game
extends Node2D
## Wires the rules, the garden and the interface together, and owns saving.

const AUTOSAVE_EVERY := 15.0
const STROKE_DISTANCE := 45.0  ## finger travel over Snek per pet, in garden units
const STROKE_REST := 0.1  ## seconds between the pets of one stroke, so fast rubbing stays a cuddle and not a flood
const WELCOME_MIN_AWAY := 60.0
const ASLEEP_AFTER := 5.0  ## a longer gap between frames means the app was in the background
const FINGER_SLACK := 14.0
const BACK_GAP := 450  ## milliseconds; Android repeats a held button sooner than this

@export var force_phone := false  ## for screenshots: lay out as a phone whatever the screen
var save_path := SaveStore.PATH

var state: GameState
var feeding: Feeding
var store: SaveStore
var garden := Garden.new()
var ui := GameUI.new()
var care := PetCare.new()
var debug := false
var legacy_saves := SaveStore.legacy_paths()

var _butterfly_t := randf_range(Data.BUTTERFLY_MIN_GAP * 0.5, Data.BUTTERFLY_MAX_GAP * 0.6)
var _critter_t := randf_range(25.0, 50.0)
var _wish_t := 20.0
var _rain_t := randf_range(Data.RAIN_FIRST_MIN, Data.RAIN_FIRST_MAX)
var _life := GardenLife.new()
var _whim_t := 8.0
var _previous_whim := ""
var _last_touch := Vector2.INF
var _last_back := -BACK_GAP - 1
var _pet_memory_t := 0.0
var _sneeze_t := 45.0
var _tasty_rest := 0.0
var bubble_rest := 0.0  ## seconds until the bubble wand is full again
var _skins_known: PackedStringArray = []
var _save_t := AUTOSAVE_EVERY
var _clock := 0.0  ## wall time of the last frame
var _stroking := false
var _stroke := 0.0
var _stroke_rest := 0.0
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
	garden.add_child(care)
	add_child(ui)
	_build_thought()
	garden.snek.expressed.connect(_expressed)
	garden.fx.font = Look.bold if Look.bold else _load_font()
	ui.action.connect(_on_action)
	garden.visitor_changed.connect(func(present: bool) -> void: ui.visitor_present = present)
	ui.import_requested.connect(_import)
	ui.reset_requested.connect(_reset)
	garden.bubbles.popped.connect(_bubble_popped)
	garden.bubbles.finished.connect(_bubbles_done)
	garden.weather.cleared.connect(_rain_over)
	store = SaveStore.new(save_path)
	_clock = Time.get_unix_time_from_system()
	var caught_up := _adopt(store.recover(_clock, legacy_saves))
	# Evening players meet the glowshrooms first; everyone else starts in the morning.
	var hour: int = Time.get_datetime_dict_from_system().hour
	garden.time = 0.62 if (hour >= 20 or hour < 6) and state.best_level >= 7 else 0.06
	get_window().size_changed.connect(_fit)
	_fit()
	garden.sync_home(state, true)
	garden.snek.reset(state.level)
	_report_recovery()
	WebPage.on_leave(_pause)
	if caught_up:
		_save()


func _load_font() -> Font:
	Look.fonts()
	return Look.bold


## Returns whether the save had rewards waiting, which it now holds.
func _adopt(st: GameState) -> bool:
	state = st
	_life = GardenLife.new()
	_whim_t = 8.0
	_previous_whim = ""
	_last_touch = Vector2.INF
	_pet_memory_t = 0.0
	state.pet_care = true
	bubble_rest = state.wand_rest(Time.get_unix_time_from_system())
	var caught_up := state.claim_hats().size() + state.check_achievements().size() > 0
	feeding = Feeding.new(state)
	ui.bind(state, feeding)
	if _new_day():
		caught_up = true
	garden.snek.set_level(state.level)
	garden.snek.set_skin(state.skin)
	garden.snek.set_hat(state.hat)
	Sfx.retro = garden.snek.is_retro()
	_skins_known = state.unlocked_skins()
	return caught_up


func _report_recovery() -> void:
	var messages := {
		"restored_backup": "Recovered your garden from its backup.",
		"invalid_save": "Couldn't read your save. Kept a backup and started fresh.",
		"unsupported_version": "This save is from a newer version. Playing without saving.",
		"read_failed": "Couldn't open your save. Playing without saving.",
		"preserve_failed": "Couldn't back up your broken save. Playing without saving.",
		"checkpoint_failed": "Couldn't save progress. Will try again soon.",
	}
	if store.problem != "":
		ui.toast(messages[store.problem], Data.PEACH)
	if not WebPage.keeps_saves():
		ui.toast("This browser won't keep your garden. Copy your code in Settings before you go.", Data.PEACH)
	if store.imported:
		ui.toast("%s moved in with all your progress!" % state.name, Data.BUTTER)
	_welcome(store.away, store.earned)


func _welcome(away: float, earned: float) -> void:
	if away > WELCOME_MIN_AWAY:
		_life.returning = true
	if away > WELCOME_MIN_AWAY and earned >= 1.0:
		ui.show_welcome(away, earned)


# --- screen -------------------------------------------------------------------------------


## Pick a canvas size from the physical screen, then lay everything out inside it.
func _fit() -> void:
	if WebPage.asking:
		return  # only the keyboard; GameUI asks again once it is gone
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
	garden.trail.drawing = false
	_last_touch = Vector2.INF
	_shape = Vector4(view.x, view.y, safe.x + safe.y * 7.0, safe.z + safe.w * 7.0)
	window.content_scale_size = Vector2i(view)
	ui.build(view, safe, compact)
	garden.fit(view, ui.free_rect)
	if care.bathing:
		care.bath.fit(ui.free_rect)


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
	if garden.scenery.visible:
		snek.curiosity = Vector2.INF
	elif garden.butterfly:
		snek.curiosity = garden.butterfly.position
	elif garden.critter:
		snek.curiosity = garden.critter.position
	else:
		snek.curiosity = Vector2.INF
	garden.bubbles.paused = ui.modal_open()
	if ui.modal_open():
		_let_go()
	snek.toy = garden.bubbles.nearest(snek.face()) if garden.bubbles.running and not garden.bubbles.paused else Vector2.INF
	snek.following = garden.trail.active and not ui.modal_open()
	if snek.following:
		snek.toy = garden.trail.target()
		if snek.toy.is_finite() and snek.head().distance_to(snek.toy) <= 23.0:
			_light_firefly(snek.toy)
	snek.bathing = care.bathing
	_whims(dt)
	snek.advance(dt, feeding, {} if garden.scenery.visible else garden.food_positions(), state.tummy > Data.TUMMY_MAX * 0.85)
	if garden.bubbles.running and not garden.bubbles.paused:
		garden.bubbles.touch(snek.face(), snek.head_radius() * 0.8, true)
	care.sync(state, garden)
	bubble_rest = maxf(0.0, bubble_rest - dt)
	_tasty_rest = maxf(0.0, _tasty_rest - dt)
	ui.show_bubbles(state.best_level >= Data.BUBBLE_UNLOCK, garden.bubbles, bubble_rest)
	if garden.bubbles.running or garden.trail.active:
		ui.play_progress(garden.bubbles, garden.trail)
	Sfx.night = float(garden.trail.active) if garden.scenery.visible else garden.night()
	Sfx.hush = 1.0 if garden.bubbles.running else 0.0
	Sfx.rain = 0.0 if garden.scenery.visible else garden.weather.wet
	garden.weather.sunny = garden.night() < 0.2
	if not garden.scenery.visible and snek.wants_zzz():
		garden.fx.zzz(snek.face() + Vector2(0.9, -0.9) * snek.head_radius())
	_stroke_rest -= dt
	_sneeze_t -= dt
	if _sneeze_t <= 0.0:
		_sneeze_t = randf_range(70.0, 160.0)
		if snek.sneeze():
			Sfx.play("sneeze")
	_update_thought()
	if snek.trail() != "" and randf() < dt * 3.5:
		garden.fx.trail(snek.trail(), snek.segments[randi() % snek.segments.size()] + Vector2(randf_range(-1, 1), randf_range(-1, 0.4)) * snek.radius)

	_visitors(dt)

	_rain_t -= dt
	if _rain_t <= 0.0:
		_rain()

	_wish_t -= dt
	if _wish_t <= 0.0:
		_wish_t = randf_range(Data.WISH_MIN_GAP, Data.WISH_MAX_GAP) * 1.6
		state.make_wish(randf())
	snek.night = not garden.scenery.visible and garden.night() > 0.5
	if state.mood > 80.0 and snek.whim == "" and snek.state in [Snek.Mood.IDLE, Snek.Mood.WANDER] and randf() < dt * 0.16:
		garden.fx.hum(snek.face() + Vector2(0.9, -1.1) * snek.head_radius())

	_save_t -= dt
	if _save_t <= 0.0:
		_check_badges()
		_new_day()
		_offer_gift()
		_save()


func _visitors(dt: float) -> void:
	var paused := garden.scenery.visible or garden.arranger.active or ui.modal_open() or ui.sheet_open
	if garden.critter:
		garden.critter.set_process(not paused)
	if garden.butterfly:
		garden.butterfly.set_process(not paused)
	if paused:
		return
	_butterfly_t -= dt
	if _butterfly_t <= 0.0:
		_butterfly_t = randf_range(Data.BUTTERFLY_MIN_GAP, Data.BUTTERFLY_MAX_GAP)
		garden.summon_butterfly()
	_critter_t -= dt
	if _critter_t <= 0.0 and not garden.critter:
		_critter_t = randf_range(Data.CRITTER_MIN_GAP, Data.CRITTER_MAX_GAP)
		var visitor := state.pick_critter(garden.night() > 0.5, randf(), garden.weather.raining)
		if visitor != "":
			_visit(visitor)


## Only borrow quiet moments. A pending order counts even before it lands.
func _whims(dt: float) -> void:
	var snek := garden.snek
	_pet_memory_t = maxf(0, _pet_memory_t - dt)
	if garden.scenery.visible or garden.arranger.active or ui.sheet_open or ui.modal_open() \
			or not feeding.snacks.is_empty() or _stroking:
		snek.end_whim()
		return
	if snek.whim in state.stories and not _life.valid(snek.whim, garden):
		snek.end_whim()
	if snek.whim != "" or not snek.can_start_whim():
		return
	var moment := _life.notice(garden)
	if moment != "":
		_life.begin(moment, garden)
		_whim_t = randf_range(12.0, 20.0)
		return
	_whim_t -= dt
	if _whim_t > 0:
		return
	_whim_t = randf_range(16.0, 32.0)
	var traits := state.personality()
	if randf() < 0.5 and _life.visit(garden, state, traits):
		_previous_whim = snek.whim
		return
	traits.erase(_previous_whim)
	# Even a new Snek has little surprises. Let learned habits come up more often.
	var choices: Array[String] = ["hello", "playful", "mischievous"]
	if snek.curiosity.is_finite() or not garden.pieces.is_empty():
		choices.append("curious")
	if snek.night:
		choices.append("sleepyhead")
	choices.erase(_previous_whim)
	if not traits.is_empty() and randf() < 0.8:
		choices = traits
	_indulge(choices.pick_random())
	_previous_whim = snek.whim


func _indulge(kind: String) -> void:
	var snek := garden.snek
	var target := Vector2.INF
	match kind:
		"cuddly":
			target = snek.pointer if garden.area.has_point(snek.pointer) else _last_touch
		"playful":
			target = snek.segments[-1]
		"mischievous":
			var side := Vector2.from_angle(snek.heading + PI / 2) * 105
			target = snek.head() + side
			if not snek.roam().has_point(target):
				target = snek.head() - side
		"curious", "sleepyhead":
			if kind == "curious" and snek.curiosity.is_finite():
				target = snek.curiosity
			else:
				var spots: Array = garden.pieces.values()
				if kind == "sleepyhead":
					var rocks := garden.shown("rock")
					if not rocks.is_empty():
						spots = rocks
				var nearest := INF
				for piece: Node2D in spots:
					var distance := piece.position.distance_to(snek.head())
					if distance < nearest:
						target = piece.position
						nearest = distance
		"foodie":
			if state.wish != "" or state.favorite_snack() == "":
				kind = "hello"
	snek.start_whim(kind, target)


func _expressed(kind: String) -> void:
	if kind in state.stories:
		if not _life.valid(kind, garden):
			return
		_life.respond(kind, garden)
		state.stories[kind] += 1
		if state.stories[kind] == 1:
			var story := Data.find(Data.STORIES, kind)
			ui.toast("New journal story: " + story.title, Data.MINT, "icons/book")
			_save()
		return
	var snek := garden.snek
	var at := snek.face() + Vector2(0.8, -0.9) * snek.head_radius()
	if Prefs.calm:
		return
	match kind:
		"sleepyhead": garden.fx.zzz(at)
		"cuddly": garden.fx.hearts(at, 3)
		"mischievous", "playful": garden.fx.hum(at)
		"curious": garden.fx.sparkles(at, 5, Data.BUTTER, 16)
		"hello": garden.fx.hearts(at, 1)


func _rain() -> void:
	var seconds := randf_range(Data.RAIN_MIN_SECONDS, Data.RAIN_MAX_SECONDS)
	_rain_t = seconds + randf_range(Data.RAIN_MIN_GAP, Data.RAIN_MAX_GAP)
	garden.weather.start(seconds)
	garden.snek.celebrate()
	_critter_t = minf(_critter_t, randf_range(8.0, 20.0))  # someone was waiting for this
	if not garden.scenery.visible:
		ui.toast("Pitter, patter... it's raining!", Data.SKY, "icons/rain")


## Everything glitters for a moment.
func _rain_over() -> void:
	if garden.scenery.visible:
		return
	for piece: Node2D in garden.pieces.values():
		if randf() < 0.5:
			garden.fx.sparkles(piece.position - Vector2(0, 24), 3, Data.WHITE, 24)
	if garden.weather.sunny:
		Sfx.play("chime")


func _new_day() -> bool:
	if not state.start_daily(GameState.today()):
		return false
	ui.toast("New daily wishes in My Snek!", Data.BUTTER, "icons/star")
	ui.refresh_daily()
	return true


func _daily(key: String) -> void:
	_new_day()
	if not state.advance_daily(key):
		# A snack can finish while the wish list is open.
		if key == "snacks" and ui.tab == "daily":
			ui.refresh_daily()
		return
	var done := state.daily_done()
	if done == Data.DAILY_NEEDED:
		garden.snek.adore()
		if not Prefs.calm:
			garden.fx.sparkles(garden.snek.face(), 14, Data.BUTTER, 56)
		ui.toast("Wishes granted! +%s hearts" % Num.short(state.daily_hearts), Data.BUTTER, "fx/gift")
		Sfx.play("chime")
		_check_badges()
	elif done == 1:
		ui.toast("One wish granted! One more for a gift.", Data.BUTTER, "icons/star")
	ui.refresh_daily()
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
		_new_day()
		_welcome(gap, state.credit_away(gap))
		_save()


func _notification(what: int) -> void:
	if state == null:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_pause()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Godot reports one press of Android's back button twice, and more often while it is held.
			var now := Time.get_ticks_msec()
			if now - _last_back > BACK_GAP:
				_back()
			_last_back = now


## Out of sight. The system may close us without another word.
func _pause() -> void:
	garden.trail.drawing = false
	garden.bubbles.dragging = false
	if care.bathing:
		care.bath.release()
	_stop_stroking()
	_let_go()
	garden.snek.pointer = Vector2.INF
	_save()


func _back() -> void:
	if ui.modal_open():
		ui.close_modal()
	elif ui.sheet_open:
		ui.close_sheet()
	elif care.bathing or garden.trail.active or garden.bubbles.running:
		_finish_play()
	elif garden.arranger.active:
		_arrange(false)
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


## A piece in the hand follows the pointer everywhere, the shop panel included.
func _input(event: InputEvent) -> void:
	if ui.modal_open():
		_let_go()
		garden.trail.drawing = false
		garden.bubbles.dragging = false
		if care.bathing:
			care.bath.release()
	if care.bathing and care.bath.dragging:
		if event is InputEventMouseMotion:
			care.bath.stroke(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			care.bath.release()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if garden.bubbles.dragging:
		if event is InputEventMouseMotion:
			garden.bubbles.sweep(_to_garden(event.position), _slack())
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			garden.bubbles.sweep(_to_garden(event.position), _slack())
			garden.bubbles.dragging = false
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if garden.trail.drawing:
		if event is InputEventMouseMotion:
			garden.trail.extend(_trail_point(_to_garden(event.position)))
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			garden.trail.extend(_trail_point(_to_garden(event.position)))
			garden.trail.drawing = false
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if garden.arranger.held == "":
		return
	if event is InputEventMouseMotion:
		garden.arranger.carry(_to_garden(event.position), ui.panel_rect.has_point(event.position))
		ui.offer_basket(garden.arranger.over_basket)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_set_down()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if care.bathing:
				care.bath.begin(event.position)
			else:
				_press(_to_garden(event.position))
		else:
			if care.bathing:
				care.bath.release()
			garden.bubbles.dragging = false
			_stop_stroking()
			if DisplayServer.is_touchscreen_available():
				garden.snek.pointer = Vector2.INF  # a lifted finger isn't anywhere
	elif event is InputEventMouseMotion:
		var p := _to_garden(event.position)
		garden.snek.pointer = p
		if _stroking and garden.snek.hit(p, _slack()):
			_stroke += p.distance_to(_last_pointer)
			if _stroke >= STROKE_DISTANCE and _stroke_rest <= 0.0:
				_stroke = 0.0
				_stroke_rest = STROKE_REST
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
			KEY_C when debug: _visit(Data.CRITTERS.pick_random().key)
			KEY_R when debug: _rain()
			KEY_T when debug: _tasty()
			KEY_N when debug: garden.time = fposmod(garden.time + 0.1, 1.0)


func _to_garden(p: Vector2) -> Vector2:
	return (p - garden.position) / garden.scale


func _slack() -> float:
	return FINGER_SLACK * garden.zoom if DisplayServer.is_touchscreen_available() else 0.0


func _stop_stroking() -> void:
	_stroking = false
	Sfx.purring = false


func _bathed() -> void:
	state.bathe()
	state.remember("sleepyhead")
	_finish_play()
	_daily("bath")
	garden.snek.adore()
	garden.fx.hearts(garden.snek.face(), 10)
	ui.toast("Squeaky clean!", Data.SKY, "icons/bath")
	Sfx.play("chime")
	_save()


func _press(p: Vector2) -> void:
	if care.mess.distance_to(p) < 42.0 * garden.zoom and state.clean_up():
		garden.fx.sparkles(care.mess, 18, Data.BUTTER)
		care.sync(state, garden)
		garden.snek.adore()
		Sfx.play("chime")
		ui.toast("All tidy!", Data.MINT, "icons/sparkle")
		_save()
	elif garden.trail.active:
		garden.trail.begin(_trail_point(p))
	elif garden.bubbles.running:
		garden.bubbles.begin(p, _slack())
	elif garden.arranger.grab(p, _slack()):
		Sfx.play("tap")
		Prefs.buzz(12)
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


# --- arranging the home -------------------------------------------------------------------------------


func _arrange(on: bool) -> void:
	if on == garden.arranger.active:
		return
	if on:
		_stop_stroking()
		garden.arranger.start()
	else:
		garden.arranger.stop()
		_save()
	ui.set_arranging(on)


## Something else needs attention, so a piece in the hand goes back to its place.
func _let_go() -> void:
	if garden.arranger.held != "":
		garden.arranger.cancel()
		ui.offer_basket(false)


func _set_down() -> void:
	var hand := garden.arranger
	var id := hand.held
	var away := hand.over_basket
	var moved := hand.moved
	var at := hand.drop()
	ui.offer_basket(false)
	if not moved:
		return
	garden.keep_places()
	Sfx.play("plop")
	Prefs.buzz(12)
	if away:
		_put_away(id)
	else:
		state.places[id] = garden.plot.offset(at)
		garden.fx.crumbs(at, Color8(170, 215, 185), 5)
	ui.rebuild_list()


func _put_away(id: String) -> void:
	garden.keep_places()
	garden.fx.sparkles(garden.pieces[id].position - Vector2(0, 20), 10, Data.WHITE)
	state.places[id] = []
	garden.sync_home(state)


## The - and + buttons in the arrange panel. Returns whether there was a piece to move.
func _move_basket(key: String, count: int) -> bool:
	var found := state.pieces_of(key, count < 0)
	if found.is_empty():
		return false
	if count < 0:
		_put_away(found[-1])
	else:
		state.places.erase(found[0])
		garden.sync_home(state)
	Sfx.play("plop")
	ui.rebuild_list()
	return true


## Back to automatic spots, with nothing put away.
func _tidy() -> void:
	state.places.clear()
	garden.sync_home(state)
	garden.settle()
	Sfx.play("hat")
	ui.rebuild_list()


# --- events ------------------------------------------------------------------------------------------


## A pet, but on the snoot.
func _boop(p: Vector2) -> void:
	_pet(p, "boop")
	garden.snek.booped()
	garden.fx.popup(garden.snek.face() - Vector2(0, garden.snek.head_radius() * 1.5), "boop!", Data.LILAC_DEEP, 26)
	_maybe_tasty(Data.TASTY_BOOP)


func _pet(p: Vector2, sound := "pet") -> void:
	var value := state.pet()
	_last_touch = p
	# A long stroke can award dozens of pets. Count one memory per few seconds.
	if _pet_memory_t <= 0:
		state.remember("mischievous" if sound == "boop" else "cuddly")
		_pet_memory_t = 3.0
	garden.snek.petted()
	garden.fx.hearts(p - Vector2(0, 10), 3)
	garden.fx.popup(p - Vector2(0, 30), "+" + Num.short(value))
	ui.punch_hearts()
	Sfx.play(sound)
	if _stroking and _stroke_pets >= 1:
		Sfx.purring = true
	_stroke_pets += 1
	Prefs.buzz(12)
	_daily("pets")
	if sound == "boop":
		_daily("boops")
	if state.pets % 10 == 0:
		_check_badges()


func _landed(id: int) -> void:
	feeding.land(id)
	if garden.scenery.visible:
		return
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
	elif "foodie" in state.personality() and meal.key == state.favorite_snack():
		snek.adore()
	_daily("snacks")
	if meal.levels > 0:
		_level_up(meal.levels)
	if state.needs_cleanup() and not care.mess.is_finite() and not care.bathing:
		ui.toast("Tap the sparkly poo to clean up", Data.BUTTER, "fx/poo")
	_check_badges()


func _level_up(levels: int) -> void:
	_new_day()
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
	state.remember("curious")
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
	_maybe_tasty(Data.TASTY_BUTTERFLY)
	_check_badges()


## The old arcade joke: now and then someone leans in to approve.
func _tasty() -> void:
	_tasty_rest = Data.TASTY_REST
	Sfx.play("tasty")
	ui.tasty()


func _maybe_tasty(chance: float) -> void:
	if _tasty_rest <= 0.0 and randf() < chance:
		_tasty()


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


func _visit(key: String, invited := false) -> void:
	if garden.critter:
		return
	garden.invite(key, state.critters[key], invited)
	if state.is_friend(key):
		var row := Data.find(Data.CRITTERS, key)
		ui.toast("%s came to see %s!" % [row.friend_name, state.name], Data.MINT, "critters/" + key)


func _greet() -> void:
	var c := garden.critter
	if not c or c.greeted:
		return
	if c.invited:
		state.invite_day = maxi(state.invite_day, GameState.today())
	state.remember("curious")
	var gift := state.greet_critter(c.key)
	c.greet(state.critters[c.key])
	garden.fx.hearts(c.position - Vector2(0, 40), 6)
	garden.fx.popup(c.position - Vector2(0, 60), "+" + Num.short(gift), Data.PINK_DEEP, 26)
	Sfx.play("greet")
	Prefs.buzz(20)
	var row := Data.find(Data.CRITTERS, c.key)
	if state.hat == "pal_" + c.key:
		var keepsake := Data.find(Data.HATS, state.hat)
		ui.toast("%s spotted the %s!" % [row.friend_name, keepsake.name], Data.PINK, "critters/" + c.key)
		garden.snek.adore()
		if not Prefs.calm:
			garden.fx.hearts(garden.snek.face(), 5)
	match c.greetings:
		1: ui.toast("Meet %s the %s!" % [row.friend_name, row.name], Data.MINT, "critters/" + c.key)
		Data.FRIEND_AT: ui.toast("Friends! Invite %s from the Journal." % row.friend_name, Data.MINT, "critters/" + c.key)
		Data.BEST_FRIEND_AT: ui.toast("%s and %s are best friends!" % [row.friend_name, state.name], Data.PINK, "critters/" + c.key)
	_check_badges()
	_save()


func _trail_point(p: Vector2) -> Vector2:
	var bounds := garden.snek.roam()
	return p.clamp(bounds.position, bounds.end)


func _light_firefly(at: Vector2) -> void:
	var trail := garden.trail
	var flower := trail.visit()
	_daily("lights")
	if flower.is_finite():
		_daily("blooms")
		garden.fx.sparkles(flower, 16, Data.BUTTER, 50)
		garden.fx.ring(flower, Data.PINK, 70)
		garden.snek.petted()
		Prefs.buzz(14)
		if trail.blooms == FireflyTrail.FLOWERS:
			state.remember("playful")
			for at_flower in trail.flowers:
				garden.fx.hearts(at_flower, 4)
	Sfx.play("pop", 0.9 + 0.04 * trail.visited)
	garden.fx.sparkles(at, 6, Data.BUTTER, 30)
	if trail.visited == trail.points.size():
		garden.snek.adore()
		garden.fx.hearts(at, 6)
		var joy := minf(10.0, trail.visited * 1.5)
		state.mood = minf(Data.MOOD_MAX, state.mood + joy)
		Sfx.play("chime")


func _finish_play() -> void:
	if garden.bubbles.running:
		garden.bubbles.stop()
		_bubbles_done(garden.bubbles.count)
		return
	care.stop()
	garden.trail.stop()
	garden.sync_playfield()
	ui.show_activity("")


func _bubble_time() -> bool:
	if care.bathing or garden.trail.active or garden.arranger.active or ui.modal_open() or garden.bubbles.running or bubble_rest > 0.0 or state.best_level < Data.BUBBLE_UNLOCK:
		return false
	bubble_rest = Data.BUBBLE_REST
	state.wand_ready_at = Time.get_unix_time_from_system() + bubble_rest
	_save()  # restarting must not refill the wand
	_stop_stroking()
	garden.bubbles.start()
	garden.sync_playfield()
	ui.show_activity("bubbles")
	Sfx.play("blow")
	ui.play_progress(garden.bubbles, garden.trail)
	return true


func _bubble_popped(at: Vector2, golden: bool, combo: int, by_snek: bool) -> void:
	var value := state.pop_bubble(golden, combo)
	_daily("bubbles")
	Sfx.play("pop", garden.bubbles.pitch())
	garden.fx.sparkles(at, 12 if golden else 4, Data.BUTTER if golden else Data.WHITE, 60)
	garden.fx.hum(at)  # a note, not a number: this is a song, and Snek is the thing to look at
	if golden:
		Sfx.play("chime")
		garden.fx.popup(at, "+" + Num.short(value), Data.PINK_DEEP, 28)
		garden.fx.ring(at, Data.BUTTER, 80)
		Prefs.buzz(20)
		_maybe_tasty(Data.TASTY_GOLDEN)
	else:
		Prefs.buzz(8)
	if by_snek:
		garden.snek.petted()
		garden.fx.ring(at, Data.PINK, 48)
	if combo % 10 == 0:
		garden.fx.popup(at - Vector2(0, 34), "%d in a row!" % combo, Data.LILAC_DEEP, 30)
		garden.fx.hearts(garden.snek.face(), 6)
	ui.punch_hearts()


func _bubbles_done(count: int) -> void:
	garden.sync_playfield()
	ui.show_activity("")
	if count > 0:
		state.remember("playful")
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
	if kind != "mute":
		_let_go()  # a button pressed with the keyboard may be about to change the home
	match kind:
		"invite":
			done = not garden.critter and not garden.scenery.visible and not garden.arranger.active and state.can_invite(key, GameState.today())
			if done:
				ui.close_modal()
				_visit(key, true)
		"mute":
			Sfx.muted = not Sfx.muted
		"bubbles":
			done = _bubble_time()
		"bath", "trail":
			done = not (garden.arranger.active or garden.bubbles.running or garden.trail.active or care.bathing or ui.modal_open())
			if done:
				_stop_stroking()
				if kind == "bath":
					care.start(state, ui)
					garden.sync_playfield(care.bathing)
					care.bath.rinsed.connect(_bathed)
					ui.show_activity("bath", "Bath time")
				else:
					garden.trail.start()
					garden.sync_playfield()
					ui.show_activity("trail")
					ui.play_progress(garden.bubbles, garden.trail)
		"finish":
			_finish_play()
		"backup":
			ui.backup_text = SaveStore.export_text(state)
		"snack":
			var why := feeding.denial(key)
			var quantity := mini(count, feeding.available(key))
			done = quantity > 0
			for i in quantity:
				feeding.buy(key)
			if done:
				state.remember("foodie")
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
				var before := state.plot(had - state.decor[key])
				garden.sync_home(state)
				if had >= Data.find(Data.DECOR, key).cap:
					garden.bump(key)
				if state.plot() > before:
					_grew()
				if key == "rock" and had == 0:
					_tasty()  # it is a warm rock, after all
				_check_badges()
		"care":
			done = state.buy_care(key)
			if done:
				Sfx.play("buy")
				garden.sync_home(state)
				ui.toast("%s is now Lv %d" % [Data.find(Data.CARE, key).name, state.care[key]])
		"arrange":
			_arrange(count > 0)
		"basket":
			done = _move_basket(key, count)
		"tidy":
			_tidy()
		"code":
			done = _redeem(key)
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


## The terrarium reached its next size.
func _grew() -> void:
	ui.toast("The terrarium grew into a %s!" % Data.PLOTS[state.plot()].name, Data.MINT, "icons/move")
	garden.fx.ring(Vector2.ZERO, Data.WHITE, garden.area.size.x * 0.5)
	garden.snek.celebrate()
	Sfx.play("badge")
	Prefs.buzz(30)


func _redeem(code: String) -> bool:
	var before := state.unlocked_skins()
	var key := state.redeem(code)
	if key == "":
		ui.toast("Hmm, that code doesn't open anything.", Data.PEACH)
		return false
	state.skin = key
	_skins_known = state.unlocked_skins()
	ui.close_modal()
	_dress()
	for color: Color in [Data.PINK, Data.BUTTER, Data.MINT, Data.LILAC]:
		garden.fx.sparkles(garden.snek.face(), 12, color, 110)
	garden.fx.ring(garden.snek.face(), Data.BUTTER, 160)
	garden.snek.adore()
	var skin: String = Data.find(Data.SKINS, key).name
	ui.toast(("%s is already yours!" if key in before else "A gift just for you: %s!") % skin, Data.BUTTER, "fx/gift")
	Sfx.play("finale")
	_save()
	return true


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
	garden.sync_home(state)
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
	var fresh := GameState.new()
	fresh.gifts = state.gifts  # a gift stays a gift
	_replace(fresh)


func _replace(st: GameState) -> void:
	ui.close_modal()
	_arrange(false)
	garden.weather.stop()
	garden.remove_butterfly()
	garden.remove_critter()
	garden.remove_gift()
	garden.bubbles.stop()
	care.stop()
	garden.trail.stop()
	garden.sync_playfield()
	ui.show_activity("")
	_adopt(st)
	garden.clear_foods()
	garden.sync_home(st, true)
	garden.snek.reset(st.level)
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
	var dream := state.favorite_snack() if garden.snek.whim == "foodie" and not craving else ""
	_thought.visible = not garden.scenery.visible and (craving or dream != "" or state.is_peckish()) and feeding.snacks.is_empty() and garden.snek.state != Snek.Mood.SLEEP
	_thought_heart.visible = craving
	if not _thought.visible:
		return
	var snack := state.wish if craving else dream
	if snack == "":
		snack = state.best_snack()
	var tex: Texture2D = load("res://art/snacks/%s.svg" % snack)
	_thought_snack.texture = tex
	_thought_snack.scale = Vector2.ONE * 32.0 / tex.get_width()
	var side := garden.snek.head_radius() * 1.35
	var at := garden.snek.face() + Vector2(side, -side * 1.4)
	var inside := garden.area.grow(-30.0 * garden.zoom)
	if at.x > inside.end.x:
		at.x -= side * 2.0
	_thought.position = at.clamp(inside.position, inside.end)
	_thought.scale = Vector2(garden.zoom, garden.zoom)
