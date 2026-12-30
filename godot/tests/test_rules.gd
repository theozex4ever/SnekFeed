extends "res://tests/suite.gd"


func state(values := {}) -> GameState:
	var st := GameState.new(0.0)
	for key: String in values:
		st.set(key, values[key])
	return st


# --- parity with the Python game -----------------------------------------------------


func golden() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden.json"))


func test_formulas_match_python() -> void:
	var g := golden()
	for i in g.xp_needed.size():
		near(Data.xp_needed(i + 1), g.xp_needed[i], "xp_needed(%d)" % (i + 1))
	for pair: Array in g.fmt:
		eq(Num.short(pair[0]), pair[1], "short(%s)" % pair[0])


func test_recorded_sessions_match_python() -> void:
	var g := golden()
	for s in g.sessions.size():
		var session: Dictionary = g.sessions[s]
		var st: GameState = GameState.from_dict(session.start, 0.0).state
		var feeding := Feeding.new(st)
		for i in session.log.size():
			var step: Array = session.log[i]
			match step[0]:
				"pet": st.pet()
				"tick": st.tick(step[1])
				"snack": feeding.buy(step[1])
				"decor": st.buy_decor(step[1])
				"care": st.buy_care(step[1])
				"land":
					for id: int in feeding.snacks.keys():
						feeding.land(id)
					feeding.advance(0.0)
				"claim": feeding.claim(int(step[1]))
				"advance": feeding.advance(step[1])
				"away": st.credit_away(step[1])
				"gain": st.gain_xp(step[1])
			for k in g.watched.size():
				# Journal stars are new in the port, so stay below the first one (10 of a snack).
				near(st.get(g.watched[k]), step[2][k], "session %d step %d %s after %s" % [s, i, g.watched[k], step[0]])
			eq(feeding.snacks.size(), int(step[3]), "session %d step %d snacks" % [s, i])
			if failures.size() > 0:
				return


# --- economy -----------------------------------------------------------------------------


func test_snack_needs_hearts_room_and_unlock() -> void:
	var st := state({hearts = 5.0})
	ok(not st.buy_snack("berry"), "too poor")
	st.hearts = 1000.0
	ok(not st.buy_snack("blue"), "locked")
	st.tummy = Data.TUMMY_MAX
	ok(not st.buy_snack("berry"), "full")
	st.tummy = 0.0
	ok(st.buy_snack("berry"), "allowed")
	eq(st.hearts, 990.0, "charged once")


func test_bulk_decor_price_is_the_sum_of_single_prices() -> void:
	var st := state({hearts = 1e6})
	st.decor.pebble = 4
	var one_by_one := 0.0
	var other := state()
	for i in 10:
		other.decor.pebble = 4 + i
		one_by_one += other.decor_cost("pebble")
	near(st.decor_cost("pebble", 10), one_by_one, "bulk of 10")
	ok(st.buy_decor("pebble", 10), "bulk buy")
	eq(st.decor.pebble, 14, "count")
	near(st.hearts, 1e6 - one_by_one, "charge")


func test_max_affordable_is_exact() -> void:
	for bank: float in [0.0, 14.9, 15.0, 32.25, 1000.0, 123456.0, 1e12]:
		var st := state({hearts = bank})
		var n := st.decor_affordable("pebble")
		ok(n == 1 or st.decor_cost("pebble", n) <= bank, "can pay for %d with %s" % [n, bank])
		ok(st.decor_cost("pebble", n + 1) > bank, "could not buy more than %d with %s" % [n, bank])


func test_locked_or_maxed_things_cannot_be_bought() -> void:
	var st := state({hearts = 1e30})
	ok(not st.buy_decor("dome"), "locked decor")
	for i in 40:
		st.buy_care("brush")
	eq(st.care.brush, 25, "brush cap")


func test_every_table_is_consistent() -> void:
	for table: Array[Dictionary] in [Data.SNACKS, Data.DECOR]:
		for i in range(1, table.size()):
			ok(table[i].unlock > table[i - 1].unlock and table[i].cost > table[i - 1].cost, table[i].key + " in order")
	for c in Data.CRITTERS:
		ok(not Data.find(Data.DECOR, c.needs).is_empty(), c.key + " needs real decor")
	var st := state()
	for a in Data.ACHIEVEMENTS:
		st.stat(a.stat)
	eq(Data.find(Data.ACHIEVEMENTS, "menu").goal, Data.SNACKS.size(), "menu badge counts every snack")
	eq(Data.find(Data.ACHIEVEMENTS, "crit2").goal, Data.CRITTERS.size(), "neighbor badge counts every critter")
	eq(Data.find(Data.ACHIEVEMENTS, "shed2").goal, Data.SHED_SKINS - 1, "skin badge counts every shed skin")


func test_every_achievement_is_reachable() -> void:
	var st := state({pets = 9999, snacks_eaten = 9999, best_level = 40, lifetime_hearts = 1e13, butterflies = 99, sheds = 9, bubbles = 999, best_combo = 99})
	for table: Dictionary in [st.eaten, st.critters, st.hats, st.decor]:
		for key: String in table:
			table[key] = 99
	eq(st.check_achievements().size(), Data.ACHIEVEMENTS.size(), "all unlock")
	eq(st.check_achievements().size(), 0, "only once")


func test_collection_raises_income() -> void:
	var st := state()
	st.eaten.berry = 9
	near(st.collection_mult(), 1.0, "no star at 9")
	st.eat("berry")
	near(st.collection_mult(), 1.01, "star at 10")
	st.achievements.pets1 = 1
	near(st.collection_mult(), 1.03, "badge adds 2%")


func test_hats_spend_scales_without_losing_the_bonus() -> void:
	var st := state({scales = 11})
	var before := st.scale_mult()
	ok(st.buy_hat("bow"), "buy")
	eq(st.scales_free(), 8, "spent")
	eq(st.scale_mult(), before, "bonus kept")
	ok(not st.buy_hat("bow"), "no duplicates")
	ok(not st.buy_hat("crown"), "too expensive")
	eq(st.hat, "bow", "worn")


func test_critters_need_their_decor() -> void:
	var st := state()
	eq(st.pick_critter(true, 0.0), "", "empty garden")
	st.decor.lantern = 1
	eq(st.pick_critter(false, 0.5), "", "moth waits for night")
	eq(st.pick_critter(true, 0.999), "moth", "moth at night")
	st.decor.fern = 3
	st.mood = 10.0
	var gift := st.greet_critter("ladybug")
	ok(gift > 0.0 and st.mood == 22.0 and st.critters.ladybug == 1, "gift, mood and journal")


func test_butterfly_rewards() -> void:
	var st := state({hearts = 100.0})
	eq(st.butterfly_reward(0.9).kind, "lucky", "no decor means hearts")
	st.decor.pebble = 1
	eq(st.butterfly_reward(0.6).kind, "frenzy", "frenzy")
	near(st.mult() / st.mult(false), 7.0, "frenzy multiplies")
	eq(st.butterfly_reward(0.9).kind, "feast", "feast")
	eq(st.butterflies, 3, "counted")


func test_shed_climbs_and_keeps_the_right_things() -> void:
	var st := state({hearts = 1e9, level = 14})
	eq(st.shed(), 0, "too early")
	st.level = 20
	st.best_level = 20
	st.decor.fern = 10
	st.eaten.berry = 50
	st.scales = 0
	var gain := st.shed()
	eq(gain, 31, "gain")
	eq([st.level, st.hearts, st.decor.fern, st.sheds, st.skin], [1, 0.0, 0, 1, "peach"], "reset")
	eq([st.eaten.berry, st.best_level], [50, 20], "journal kept")
	eq(st.shed_level(), 19, "next shed asks for more")
	st.level = 15
	eq(st.shed(), 0, "the old level is no longer enough")
	st.sheds = 50
	eq(st.shed_level(), Data.SHED_MAX_LEVEL, "requirement stops climbing")


# --- feeding --------------------------------------------------------------------------------


func test_purchase_through_meal_credit() -> void:
	var st := state({hearts = 100.0, tummy = 0.0, mood = 0.0})
	var f := Feeding.new(st)
	var id := f.buy("berry")
	eq(st.hearts, 90.0, "charged")
	ok(not f.claim(id), "falling snacks cannot be claimed")
	f.land(id)
	ok(f.claim(id) and not f.claim(id), "claimed once")
	eq(f.advance(0.4), {}, "still chewing")
	near(f.snacks[id].bite(), 0.4 / 0.45, "bite")
	eq(f.advance(0.1), {id = id, key = "berry", levels = 0, bonus = 0.0}, "credit")
	eq([st.tummy, st.xp, st.snacks_eaten, st.eaten.berry], [12.0, 5.0, 1, 1], "effects")
	eq(f.advance(1.0), {}, "never credited twice")


func test_reservations_and_denials() -> void:
	var st := state({hearts = 100.0, tummy = 90.0})
	var f := Feeding.new(st)
	var id := f.buy("berry")
	f.land(id)
	f.claim(id)
	eq(f.denial("berry"), "full", "claimed snack still reserves room")
	eq(f.buy("berry"), -1, "denied")
	eq(st.hearts, 90.0, "denial is free")
	eq(f.denial("blue"), "locked", "locked")
	st.tick(5.0)
	eq(f.denial("berry"), "", "digestion frees room")


func test_cap_and_feast() -> void:
	var st := state({hearts = 1000.0, tummy = 0.0})
	var f := Feeding.new(st)
	for i in 8:
		ok(f.buy("berry") >= 0, "buy %d" % i)
	eq(f.denial("berry"), "cap", "eight at most")
	f.feast()
	eq(f.snacks.size(), 11, "a feast ignores the cap")
	eq(st.hearts, 920.0, "and is free")


func test_auto_bowl_refills_the_frame_after_a_meal() -> void:
	var st := state({hearts = 1000.0, tummy = 0.0})
	st.care.bowl = 1
	var f := Feeding.new(st)
	var id := f.buy("berry")
	f.land(id)
	f.advance(1.0)
	f.claim(id)
	f.advance(0.5)
	eq(f.snacks.size(), 0, "not in the same frame")
	f.advance(0.0)
	eq(f.snacks.values()[0].source, "bowl", "served")
	eq([st.hearts, st.bowl_timer], [980.0, 24.0], "paid, on cooldown")


func test_shed_mid_meal_cancels_everything() -> void:
	var st := state({hearts = 1e6, level = 15, tummy = 0.0})
	var f := Feeding.new(st)
	f.feast()
	var ids := f.snacks.keys()
	f.land(ids[0])
	f.claim(ids[0])
	f.advance(0.4)
	ok(f.shed() > 0, "shed")
	eq(f.advance(1.0), {}, "no credit for the old run")
	st.hearts = 100.0
	var id := f.buy("berry")
	ok(not ids.has(id), "ids are never reused")


# --- wishes, presents and names ------------------------------------------------------


func test_wishes_make_cheap_snacks_worth_serving() -> void:
	var st := state({level = 1})
	st.make_wish(0.5)
	eq(st.wish, "", "a baby with one snack has nothing to wish for")
	st.level = 10
	for i in 20:
		var last := st.wish
		st.make_wish(i / 20.0)
		ok(st.wish != last and st.snack_unlocked(st.wish), "a new, unlocked wish")
	st.wish = "berry"
	eq(st.grant_wish("egg"), 0.0, "something else is fine, just not the wish")
	eq(st.wish, "berry", "and the wish stays")
	eq(st.grant_wish("berry"), 1500.0, "one and a half dumplings of growth")
	eq(st.grant_wish("berry"), 0.0, "granted once")


func test_daily_present() -> void:
	var st := state()
	eq(st.gift_ready(100), false, "not before Snek's first level")
	st.best_level = 2
	st.decor.rock = 1
	var first: float = st.open_gift(100).hearts
	eq([st.open_gift(100), st.gift_ready(99)], [{}, false], "one a day, and turning the clock back gives none")
	var later: float = st.open_gift(160).hearts
	ok(later > first, "two months away still counts as the next visit")
	var scales := 0
	for day in range(161, 166):
		scales += st.open_gift(day).scales
	eq([st.visits, scales, st.scales], [7, 3, 3], "the seventh holds scales")


func test_names_are_tidied() -> void:
	eq(GameState.tidy_name("  Noodle "), "Noodle", "trimmed")
	eq(GameState.tidy_name("\n\t "), "Snek", "never blank")
	eq(GameState.tidy_name("Sir Hissington III").length() <= 12, true, "fits the interface")


# --- pacing -----------------------------------------------------------------------------------


## A steady player: one pet a second, best snack when there is room, best payback first.
## Each snack costs 3.5 s of falling, walking and chewing.
func play_to_shed(st: GameState, limit: float) -> float:
	var t := 0.0
	var dt := 0.5
	var pets_due := 0.0
	var busy := 0.0
	while st.level < st.shed_level() and t < limit:
		st.tick(dt)
		t += dt
		busy -= dt
		pets_due += dt
		if pets_due >= 1.0:
			pets_due -= 1.0
			st.pet()
		if busy <= 0.0 and st.has_room():
			for i in range(Data.SNACKS.size() - 1, -1, -1):
				var s := Data.SNACKS[i]
				if st.can_buy_snack(s.key) and (s.key == st.best_snack() or st.tummy < 20.0):
					st.buy_snack(s.key)
					st.eat(s.key)
					busy = 3.5
					break
		var pick := ""
		var payback := INF
		for d in Data.DECOR:
			if st.level >= d.unlock and st.decor_cost(d.key) / d.rate < payback:
				payback = st.decor_cost(d.key) / d.rate
				pick = d.key
		if st.tummy > 70.0 or st.decor_cost(pick) < st.hearts * 0.5:
			st.buy_decor(pick)
		for c in Data.CARE:
			if c.key != "bowl" and st.care_cost(c.key) < st.hearts * 0.5:
				st.buy_care(c.key)
		st.check_achievements()
	return t


func test_later_runs_stay_worth_playing() -> void:
	var st := state()
	var minutes: Array[int] = []
	for i in Data.SHED_SKINS - 1:
		minutes.append(int(play_to_shed(st, 6.0 * 3600.0) / 60.0))
		if st.shed() == 0:
			break
	print("    minutes per shed: ", minutes, "  total ", minutes.reduce(func(a: int, b: int) -> int: return a + b))
	eq(minutes.size(), Data.SHED_SKINS - 1, "every skin is reachable")
	ok(minutes[0] >= 25 and minutes[0] <= 75, "first shed fits a session or two: %d" % minutes[0])
	for m in minutes:
		ok(m >= 15 and m <= 180, "no run is trivial or a wall: %s" % [minutes])


# --- wardrobe & bubbles ---------------------------------------------------------------------


func test_wardrobe_rows_have_art_and_a_way_to_get_them() -> void:
	for i in Data.SKINS.size():
		var skin := Data.SKINS[i]
		var art := "res://art/heads/pixel/%s.png" if SnekFace.is_pixel(skin) else "res://art/heads/%s.svg"
		ok(ResourceLoader.exists(art % skin.key), "head art for " + skin.key)
		eq(int(skin.has("goal")) + int(skin.has("code")), int(i >= Data.SHED_SKINS), skin.key + " comes from a shed, a goal or a gift code, never two of them")
		if skin.get("tail", false):
			ok(ResourceLoader.exists("res://art/tails/%s.svg" % skin.key), "tail art for " + skin.key)
	for hat in Data.HATS:
		ok(ResourceLoader.exists("res://art/hats/%s.svg" % hat.key), "art for " + hat.key)
		ok(hat.has("cost") != hat.has("goal"), hat.key + " is bought or earned, never both")
	for row: Dictionary in Data.HATS + Data.SKINS:
		if row.has("goal"):
			ok(Data.STAT_WORDS.has(row.stat), "words for " + row.stat)
			ok(state().stat(row.stat) < row.goal, row.key + " starts locked")


func test_gift_skins_open_only_with_their_code() -> void:
	var st := state({sheds = 99, pets = 1e6, snacks_eaten = 1e6, bubbles = 1e6, best_combo = 999, butterflies = 999, best_level = 40, visits = 99})
	var gifts := Data.SKINS.filter(func(s: Dictionary) -> bool: return s.has("code"))
	eq(gifts.size(), 2, "two gifts")
	for skin in gifts:
		ok(skin.key not in st.unlocked_skins(), "no amount of playing opens " + skin.key)
		ok(skin.code.length() == 64 and skin.code.is_valid_hex_number(), skin.key + " stores a fingerprint, not the code")
	for wrong: String in ["", " ", "GOLD", "mermaid", gifts[0].code]:
		eq(st.redeem(wrong), "", "refuses '%s'" % wrong)
	st.gifts.mermaid = 1
	st.skin = "mermaid"
	var back: GameState = GameState.from_dict(st.to_dict(), 0.0).state
	eq([back.skin, back.gifts.mermaid, back.gifts.gold_dragon], ["mermaid", 1, 0], "a gift is saved")
	ok(GameState.from_dict({gifts = {mermaid = 2}}).has("error"), "owned once")


func test_gift_codes_forgive_typing() -> void:
	# A made-up gift, so the real codes stay out of the repository.
	var row := {key = "test", code = "AB12CD".sha256_text()}
	for text: String in ["AB12-CD", " ab12cd ", "ab-12 cd", "Ab12\u2013cD"]:
		eq(GameState.gift_code(text).sha256_text(), row.code, "reads '%s'" % text)


func test_earned_hats_are_never_for_sale() -> void:
	var st := state({scales = 500, visits = 3})
	ok(not st.buy_hat("teacup"), "cannot be bought")
	eq(st.claim_hats().map(func(h: Dictionary) -> String: return h.key), ["teacup"], "earned by visiting")
	eq([st.hats.teacup, st.claim_hats().size(), st.scales_spent], [1, 0, 0], "once, for free")


func test_earned_skins_survive_a_save_and_need_their_goal() -> void:
	var st := state({butterflies = 15, skin = "ghost", bubbles = 7, best_combo = 5})
	ok("ghost" in st.unlocked_skins(), "earned without shedding")
	var back: GameState = GameState.from_dict(st.to_dict(), 0.0).state
	eq([back.skin, back.bubbles, back.best_combo], ["ghost", 7, 5], "kept")
	st.butterflies = 14
	eq(GameState.from_dict(st.to_dict(), 0.0).state.skin, "mint", "an unearned skin is taken off")


func test_shedding_past_the_last_skin_keeps_the_outfit() -> void:
	var st := state({sheds = 9, level = 40, skin = "rose"})
	ok(st.shed() > 0, "shed")
	eq(st.skin, "rose", "still wearing the favourite")


func test_bubbles_pay_like_pets_and_a_full_show_pays_in_full() -> void:
	var st := state({mood = 0.0})
	near(st.pop_bubble(false, 1), 1.0, "a pop is a pet")
	near(st.pop_bubble(true, 2), Data.BUBBLE_GOLD_PETS, "gold")
	eq([st.bubbles, st.best_combo], [2, 2], "counted")
	near(st.finish_bubbles(0), 0.0, "nothing popped")
	near(st.finish_bubbles(Data.BUBBLE_FULL * 3), Data.BUBBLE_FINISH_PETS, "capped at a full show")
	near(st.mood, Data.BUBBLE_MOOD, "a happier Snek")


# --- terrarium & arranging ------------------------------------------------------------------


func test_terrarium_grows_with_the_home() -> void:
	for i in range(1, Data.PLOTS.size()):
		ok(Data.PLOTS[i].items > Data.PLOTS[i - 1].items and Data.PLOTS[i].area > Data.PLOTS[i - 1].area, "size %d is a step up" % i)
	eq(Data.PLOTS[0].items, 0, "an empty home has a size")
	var st := state({level = 20})
	eq(st.plot(), 0, "starts small")
	st.decor.pebble = Data.PLOTS[1].items - 1
	eq([st.plot(), st.plot(1)], [0, 1], "one more item grows it")
	st.decor.fern = 1
	eq(st.plot(), 1, "any kind counts")
	st.decor.pebble = 9999
	eq(st.plot(), Data.PLOTS.size() - 1, "and stops at the largest")
	st.shed()
	eq(st.plot(), 0, "a tiny Snek gets a cozy home again")


func furnished(free := Vector2(800, 600), size := 0) -> Plot:
	var plot := Plot.new()
	plot.shape(free)
	plot.resize(Plot.width(size))
	return plot


func every_piece() -> Array[String]:
	var ids: Array[String] = [Plot.BOWL]
	for d in Data.DECOR:
		for i: int in d.cap:
			ids.append(Plot.id(d.key, i))
	return ids


func test_every_piece_has_a_spot_inside_every_garden() -> void:
	for free: Vector2 in [Vector2(800, 600), Vector2(520, 480), Vector2(1500, 500), Vector2(500, 1100)]:
		for size in Data.PLOTS.size():
			var plot := furnished(free, size)
			ok(absf(plot.area.get_area() / (Plot.WORLD_AREA * Data.PLOTS[size].area) - 1.0) < 1e-3, "the same room on every screen")
			for id in every_piece():
				ok(plot.area.has_point(plot.spot(id, {})), "%s size %d %s automatic" % [free, size, id])
				ok(plot.area.has_point(plot.spot(id, {id: [1.9, -1.9]})), "%s size %d %s far out" % [free, size, id])


func test_arranged_pieces_stay_put_while_the_garden_grows() -> void:
	var small := furnished(Vector2(800, 600), 1)
	var places := {"house:0": small.offset(Vector2(-120, 40)), "mush:2": small.offset(Vector2(210, -90))}
	for size in range(1, Data.PLOTS.size()):
		var plot := furnished(Vector2(800, 600), size)
		ok(plot.spot("house:0", places).distance_to(Vector2(-120, 40)) < 0.2, "house at size %d" % size)
		ok(plot.spot("mush:2", places).distance_to(Vector2(210, -90)) < 0.2, "mushroom at size %d" % size)
	var auto := furnished(Vector2(800, 600), 5)
	ok(auto.spot("house:0", {}).length() > small.spot("house:0", {}).length() * 1.2, "automatic spots spread out")
	var turned := furnished(Vector2(500, 900), 1)
	ok(turned.area.has_point(turned.spot("house:0", places)), "still inside after turning the phone")


func test_new_pieces_find_room() -> void:
	var plot := furnished(Vector2(800, 600), 2)
	var taken: Array[Vector3] = [Plot.footprint(Vector2(0, 0), "house")]
	var p := plot.clear_spot(Vector2.ZERO, "mush", taken)
	var me := Plot.footprint(p, "mush")
	ok(Vector2(me.x, me.y).distance_to(Vector2(taken[0].x, taken[0].y)) >= me.z + taken[0].z, "beside the house, not in it")
	ok(p.length() < 160.0, "but close by: %s" % p)
	for x in range(-600, 601, 40):
		for y in range(-600, 601, 40):
			taken.append(Vector3(x, y, 40))
	ok(plot.area.has_point(plot.clear_spot(Vector2.ZERO, "mush", taken)), "a packed garden still takes it")


func test_put_away_pieces_still_earn_and_return_after_a_shed() -> void:
	var st := state({level = 20})
	st.decor.pebble = 3
	st.decor.house = 1
	st.care.bowl = 1
	eq(st.home_pieces(), PackedStringArray(["pebble:0", "pebble:1", "pebble:2", "house:0", "bowl:0"]), "what the garden draws")
	var rate := st.base_rate()
	st.places = {"pebble:1": [], "pebble:2": [0.25, -0.1], "house:0": [0.1, 0.1]}
	eq([st.pieces_of("pebble", true), st.pieces_of("pebble", false)], [["pebble:0", "pebble:2"], ["pebble:1"]], "out and away")
	eq([st.base_rate(), st.plot()], [rate, 1], "the basket costs nothing")
	st.shed()
	eq(st.places, {"pebble:2": [0.25, -0.1], "house:0": [0.1, 0.1]}, "places are remembered, the basket is emptied")


func test_rain_lovers_come_more_often_in_the_rain() -> void:
	var st := state()
	st.decor.fern = 3
	st.decor.pebble = 5
	var snails := func(rain: bool) -> int:
		var n := 0
		for i in 100:
			n += int(st.pick_critter(false, i / 100.0, rain) == "snail")
		return n
	eq([snails.call(false), snails.call(true)], [50, 80], "snails out of 100 visits")
	eq(state().pick_critter(true, 0.0, true), "", "rain alone invites nobody")


func test_personality_follows_recent_shared_experiences() -> void:
	var st: GameState = GameState.from_dict({version = 2}).state
	eq(st.personality(), [], "old saves can grow new traits")
	var income := st.pet_value()
	st.remember("cuddly")
	eq(st.personality(), [], "one interaction doesn't define Snek")
	st.remember("cuddly")
	st.remember("curious")
	st.remember("curious")
	eq(st.personality(), ["curious", "cuddly"], "two interests can coexist")
	near(st.pet_value(), income, "traits don't affect income")
	var back: GameState = GameState.from_dict(st.to_dict()).state
	back.credit_away(864000)
	back.level = back.shed_level()
	ok(back.shed() > 0, "shed")
	eq(back.personality(), st.personality(), "memory survives saving, absence and shedding")
	for i in 20:
		back.remember("playful")
	eq(back.personality(), ["playful"], "new habits displace older ones")
	eq(back.habits.playful, GameState.HABIT_LIMIT, "a favorite cannot grow forever")
	for bad in [-1, 0.5, 17, "four"]:
		ok(GameState.from_dict({habits = {playful = bad}}).has("error"), "reject malformed memories")


func test_favorite_snack_is_available() -> void:
	var st := state()
	eq(st.favorite_snack(), "", "no favorite before the first bite")
	st.eaten.berry = 1
	st.eaten.blue = 4
	eq(st.favorite_snack(), "berry", "locked favorites wait until they return")
	st.level = Data.snack("blue").unlock
	eq(st.favorite_snack(), "blue", "most eaten unlocked snack")


func test_daily_wishes_rotate_without_gating_the_reward() -> void:
	var st: GameState = GameState.from_dict({version = 2}).state
	ok(not st.start_daily(100) and st.daily_wishes().is_empty(), "wait for level two")
	st.best_level = 2
	var seen := {}
	for day in range(100, 112):
		ok(st.start_daily(day), "fresh day")
		var wishes := st.daily_wishes()
		eq(wishes.size(), 3, "three wishes")
		seen[str(wishes)] = true
		for key in wishes:
			var row := Data.find(Data.DAILY_WISHES, key)
			ok(ResourceLoader.exists("res://art/%s.svg" % row.art), "wish has an illustration")
		ok(wishes[0] in ["pets", "boops"] and wishes[1] in ["blooms", "lights"], "two free activities even after a shed")
		ok(not st.start_daily(day) and not st.start_daily(day - 1), "reopening or setting the clock back preserves the list")
	eq(seen.size(), 12, "twelve different combinations")


func test_wish_rewards_are_once_per_day_and_never_need_a_streak() -> void:
	var st := state({level = 15, best_level = 15})
	for day in [120, 135, 200]:
		ok(st.start_daily(day), "come back whenever")
		eq([st.daily_done(), st.daily_hearts], [0, 0.0], "new daily progress")
		var wishes := st.daily_wishes()
		var before := st.hearts
		for i in 3:
			var key := wishes[i]
			var row := Data.find(Data.DAILY_WISHES, key)
			for n in row.goal:
				eq(st.advance_daily(key), n == row.goal - 1, "only reaching the goal completes a wish")
			eq(st.daily_done(), i + 1, "count full wishes")
			ok(not st.advance_daily(key), "a completed wish cannot repeat")
			if i == 0:
				near(st.hearts, before, "one is not enough")
			else:
				ok(st.daily_hearts > 0, "second grants a gift")
				near(st.hearts, before + st.daily_hearts, "one reward even after all three")
			st = GameState.from_dict(st.to_dict()).state
		if day == 120:
			ok(st.shed() > 0, "shed")
			eq(st.daily_done(), 3, "shedding cannot reopen the reward")
		st.claim_hats()
		eq(st.hats.moon, int(day == 200), "Moon Pillow on the third completed day")
	eq([st.wish_days, st.visits], [3, 0], "independent from presents")
	ok(GameState.from_dict({daily_progress = {bath = 2}}).has("error"), "invalid progress rejected")
	ok(GameState.from_dict({daily_progress = {lights = -1}}).has("error"), "no negative progress")


func test_stories_survive_shedding_and_upgrade_old_saves() -> void:
	var st: GameState = GameState.from_dict({version = 2, level = 15, best_level = 15}).state
	for row in Data.STORIES:
		eq(st.stories[row.key], 0, "old saves begin with no stories")
		ok(ResourceLoader.exists("res://art/%s.svg" % row.art), "illustration for " + row.key)
	st.stories.duet = 4
	ok(st.shed() > 0, "shed")
	eq(GameState.from_dict(st.to_dict()).state.stories.duet, 4, "keep memories across sheds and saves")
	ok(GameState.from_dict({stories = {duet = -1}}).has("error"), "reject invalid counts")


func test_friendships_use_individual_greetings_and_survive_sheds() -> void:
	var st: GameState = GameState.from_dict({version = 2, level = 15, best_level = 15, critters = {frog = 5, bunny = 2}}).state
	ok(st.can_invite("frog", 100), "existing greetings count")
	ok(not st.can_invite("bunny", 100) and not st.can_invite("unknown", 100), "only friends can visit on request")
	st.greet_critter("bunny")
	ok(st.is_friend("bunny"), "third greeting makes friends")
	st.invite_day = 100
	ok(not st.can_invite("frog", 100) and not st.can_invite("bunny", 99), "one shared invitation, even after clock rollback")
	st.greet_critter("frog")
	st.claim_hats()
	eq([st.hats.pal_frog, st.hats.pal_bunny, st.hats.frog], [1, 0, 0], "only the right keepsake unlocks")
	ok(st.shed() > 0, "shed")
	st = GameState.from_dict(st.to_dict()).state
	ok(not st.can_invite("frog", 100) and st.can_invite("frog", 101), "the invitation refreshes tomorrow")
	eq([st.critters.frog, st.critters.bunny, st.hats.pal_frog], [6, 3, 1], "keep both bonds and gift")
	ok(GameState.from_dict({invite_day = -1}).has("error"), "invalid invitation day")


func test_all_best_friends_have_unique_wearable_gifts() -> void:
	var names := {}
	for row in Data.CRITTERS:
		var st := state()
		names[row.friend_name] = true
		st.critters[row.key] = Data.BEST_FRIEND_AT
		var hat := "pal_" + str(row.key)
		ok(not st.buy_hat(hat), "never for sale")
		st.claim_hats()
		eq(st.hats[hat], 1, row.friend_name + " gives a hat")
		eq(st.claim_hats().size(), 0, "no duplicates")
	eq(names.size(), Data.CRITTERS.size(), "unique names")
