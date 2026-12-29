extends "res://tests/suite.gd"

const DIR := "user://test_saves"

var path := DIR + "/save.json"


func fresh() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	for d in DirAccess.get_directories_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(d))


func put(text: String, at := path) -> void:
	var f := FileAccess.open(at, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func backups() -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".bak"):
			out.append(f)
	return out


func test_roundtrip_is_exact() -> void:
	fresh()
	var st := GameState.new(1000.0)
	st.hearts = 123.4567890123
	st.lifetime_hearts = 1.23456789012345e18
	st.level = 4
	st.best_level = 4
	st.decor.fern = 3
	st.eaten.berry = 12
	st.critters.frog = 2
	st.scales = 20
	st.buy_hat("bow")
	st.check_achievements()
	st.places = {"fern:0": [Plot.rounded(0.1234), Plot.rounded(-0.4321)], "fern:2": []}
	st.gifts.mermaid = 1
	var store := SaveStore.new(path)
	ok(store.write(st, 1000.0), "write")
	var back := SaveStore.new(path).recover(1000.0)
	eq(back.to_dict(), st.to_dict(), "same state")
	eq(FileAccess.file_exists(path + ".tmp"), false, "no temporary file left")


func test_growth_rounded_onto_the_line_is_still_a_good_save() -> void:
	var st: GameState = GameState.from_dict({"xp": 20.0}, 0.0).state
	ok(st.level == 1 and st.xp < 20.0 and st.xp > 19.99, "kept")
	eq(st.gain_xp(0.001), 1, "and the next bite levels up")


func test_older_saves_have_nothing_arranged_and_unknown_pieces_are_skipped() -> void:
	eq(GameState.from_dict({"level": 9}).state.places, {}, "automatic spots")
	var places := {"house:0": [0.1, 0.2], "house:7": [0.1, 0.2], "castle:0": [0, 0], "bowl:0": [1, 0], "": []}
	eq(GameState.from_dict({"places": places}).state.places, {"house:0": [0.1, 0.2], "bowl:0": [1.0, 0.0]}, "only pieces this version draws")


func test_missing_save_starts_fresh_without_writing() -> void:
	fresh()
	var store := SaveStore.new(path)
	var st := store.recover(1000.0)
	eq([st.level, store.problem, store.can_save, FileAccess.file_exists(path)], [1, "", true, false], "fresh")


func test_malformed_saves_are_backed_up_then_replaceable() -> void:
	var bad: Array[String] = [
		"not json", "", "[]", "null", '{"decor": ', '{"decor": []}', '{"care": null}', '{"hearts": "oops"}',
		'{"hearts": true}', '{"hearts": -1}', '{"hearts": 1e999}', '{"saved_at": "yesterday"}', '{"level": 0}',
		'{"level": 2.5}', '{"sheds": true}', '{"pets": 1.5}', '{"tummy": 101}', '{"mood": -1}', '{"skin": []}',
		'{"hat": 3}', '{"decor": {"pebble": 2.9}}', '{"care": {"brush": 26}}', '{"xp": 21}', '{"level": 1512}',
		'{"decor": {"pebble": 10000}}', '{"version": "1"}', '{"scales": 1, "scales_spent": 2}',
		'{"places": []}', '{"places": {"house:0": [0.1]}}', '{"places": {"house:0": [0.1, "x"]}}', '{"places": {"house:0": [0.1, 9]}}',
		'{"places": {"house:0": null}}', '{"hats": {"bow": 2}}', '{"achievements": {"pets1": -1}}', '{"scales": 1e300, "decor": {"house": 1e300}}',
	]
	for text in bad:
		fresh()
		put(text)
		var store := SaveStore.new(path)
		var st := store.recover(1000.0)
		eq([store.problem, store.can_save, st.level, st.hearts], ["invalid_save", true, 1, 0.0], text)
		eq(FileAccess.get_file_as_string(path), text, "original untouched: " + text)
		eq(FileAccess.get_file_as_string(store.preserved_path), text, "backup: " + text)
		ok(store.write(st, 1001.0), "can save again")
	put("not json")
	SaveStore.new(path).recover(1000.0)
	eq(backups().size(), 2, "backups never overwrite each other")


func test_newer_or_unreadable_saves_are_protected() -> void:
	fresh()
	put('{"version": 3, "hearts": 123}')
	var store := SaveStore.new(path)
	var st := store.recover(1000.0)
	eq([store.problem, store.can_save, store.write(st, 1001.0)], ["unsupported_version", false, false], "newer")
	eq(FileAccess.get_file_as_string(path), '{"version": 3, "hearts": 123}', "newer save untouched")
	eq(backups().size(), 0, "no backup needed")
	fresh()
	DirAccess.make_dir_absolute(path)
	store = SaveStore.new(path)
	store.recover(1000.0)
	eq([store.problem, store.can_save], ["read_failed", false], "unreadable")


func test_offline_credit_is_capped_and_granted_once() -> void:
	fresh()
	var st := GameState.new(0.0)
	st.decor.pebble = 10
	st.tummy = 90.0
	st.mood = 70.0
	st.frenzy_left = 20.0
	var want := st.passive_rate(false) * Data.OFFLINE_CAP_SECONDS * Data.OFFLINE_EFFICIENCY
	SaveStore.new(path).write(st, 0.0)
	var store := SaveStore.new(path)
	var back := store.recover(1e6)
	eq(store.away, 1e6, "full time away reported")
	near(store.earned, want, "capped credit")
	eq([back.tummy, back.mood, back.frenzy_left], [0.0, 25.0, 0.0], "tummy, mood and frenzy settle")
	store = SaveStore.new(path)
	store.recover(1e6)
	eq([store.away, store.earned], [0.0, 0.0], "not granted twice")
	store = SaveStore.new(path)
	store.recover(5.0)
	eq([store.away, store.earned], [0.0, 0.0], "a clock set back earns nothing")


func test_invalid_live_state_is_never_written() -> void:
	fresh()
	var st := GameState.new(0.0)
	var store := SaveStore.new(path)
	store.write(st, 10.0)
	var before := FileAccess.get_file_as_string(path)
	st.hearts = NAN
	eq(store.write(st, 20.0), false, "refused")
	eq([FileAccess.get_file_as_string(path), st.saved_at], [before, 10.0], "disk and timestamp kept")


func test_python_save_is_imported_and_left_alone() -> void:
	fresh()
	var old := DIR + "/old.json"
	# Exactly what snekfeed 1.0.0 writes.
	var text := '{"hearts": 5120.5, "run_hearts": 6000.0, "lifetime_hearts": 90000.0, "level": 9, "xp": 100.0, "tummy": 50.0, "mood": 70.0, "decor": {"pebble": 12, "fern": 6, "rock": 3, "mush": 1, "pond": 0, "house": 0}, "care": {"brush": 3, "rub": 1, "bowl": 1, "song": 0}, "scales": 11, "sheds": 1, "skin": "peach", "frenzy_left": 0.0, "bowl_timer": 0.0, "pets": 400, "snacks_eaten": 77, "saved_at": 1000.0, "version": 1}'
	put(text, old)
	var store := SaveStore.new(path)
	var st := store.recover(1000.0, [DIR + "/absent.json", old])
	eq([store.imported, st.level, st.decor.pebble, st.scales, st.skin, st.pets], [true, 9, 12, 11, "peach", 400], "progress")
	eq(st.scales_free(), 11, "old scales can buy hats")
	eq(st.best_level, 15, "an old shed proves Lv 15")
	eq(FileAccess.get_file_as_string(old), text, "old file untouched")
	st = SaveStore.new(path).recover(1000.0, [old])
	eq(st.level, 9, "the new file takes over")
	fresh()
	put("garbage", old)
	store = SaveStore.new(path)
	store.recover(1000.0, [old])
	eq([store.problem, store.imported, FileAccess.get_file_as_string(old)], ["", false, "garbage"], "bad old saves are ignored, not touched")


func test_existing_garden_takes_priority_over_the_playtest() -> void:
	fresh()
	var experiment := DIR + "/pet-experiment.json"
	put('{"version": 2, "level": 15, "dirt": 48}', experiment)
	put('{"version": 2, "level": 8, "hearts": 777, "saved_at": 1000, "decor": {"fern": 1}, "places": {"fern:0": [0.1, 0.2]}, "pending_snacks": ["berry"]}')
	var store := SaveStore.new(path)
	var st := store.recover(1000.0, [experiment])
	eq([store.imported, st.level, st.hearts, st.dirt, st.meals_since_clean], [false, 8, 777.0, 0, 0], "regular progress and clean defaults")
	eq(st.places, {"fern:0": [0.1, 0.2]}, "arrangement stays put")
	eq(st.pending_snacks, ["berry"], "paid snack carries over")
	DirAccess.remove_absolute(path)
	store = SaveStore.new(path)
	st = store.recover(1000.0, [experiment])
	eq([store.problem, st.level], ["restored_backup", 8], "regular backup also takes priority")


func test_playtest_garden_carries_over_once() -> void:
	fresh()
	var experiment := DIR + "/pet-experiment.json"
	var original := '{"version": 2, "level": 12, "dirt": 36, "meals_since_clean": 3, "saved_at": 1000, "decor": {"fern": 1}}'
	put("damaged", experiment)
	put(original, experiment + ".backup")
	var sources: Array[String] = [experiment, experiment + ".backup"]
	var store := SaveStore.new(path)
	var st := store.recover(2000.0, sources)
	eq([store.imported, st.level, st.dirt, st.meals_since_clean], [true, 12, 36, 3], "playtest backup brings over care progress")
	ok(store.earned > 0.0 and FileAccess.file_exists(path), "offline credit is checkpointed to the regular file")
	var hearts := st.hearts
	store = SaveStore.new(path)
	st = store.recover(2000.0, sources)
	eq([store.imported, store.earned, st.hearts], [false, 0.0, hearts], "relaunch uses the regular file and credits once")
	eq(FileAccess.get_file_as_string(experiment), "damaged", "playtest primary is untouched")
	eq(FileAccess.get_file_as_string(experiment + ".backup"), original, "playtest backup is untouched")


func test_backup_codes_travel() -> void:
	var st := GameState.new(50.0)
	st.hearts = 777.0
	st.critters.snail = 4
	var back := SaveStore.import_text("  " + SaveStore.export_text(st) + "\n", 60.0)
	eq(back.state.to_dict(), st.to_dict(), "code")
	eq(SaveStore.import_text(JSON.stringify(st.to_dict()), 60.0).state.hearts, 777.0, "raw json")
	for text: String in ["", "hello", "SNEK2:", "SNEK2:!!!!", "SNEK2:aGVsbG8="]:
		ok(SaveStore.import_text(text, 60.0).has("error"), "rejects '%s'" % text)


func test_restore_spare_copy_after_corruption() -> void:
	fresh()
	var st := GameState.new(100.0)
	st.level = 7
	st.hearts = 1000.0
	var feed := Feeding.new(st)
	feed.buy("berry")
	feed.buy("blue")
	SaveStore.new(path).write(st, 100.0)
	put("damaged")
	var store := SaveStore.new(path)
	var back := store.recover(100.0)
	eq([store.problem, back.level, back.hearts], ["restored_backup", 7, 915.0], "valid copy restores progress")
	eq(FileAccess.get_file_as_string(store.preserved_path), "damaged", "broken file kept")
	var pending := Feeding.new(back)
	eq(pending.snacks.size(), 2, "purchases survive a restart")
	pending.land(0)
	pending.claim(0)
	pending.advance(2.0)
	eq(back.pending_snacks, ["blue"], "only a completed snack leaves the save")
	eq(SaveStore.import_text(SaveStore.export_text(back), 100.0).state.pending_snacks, ["blue"], "backup codes carry snacks")
	DirAccess.remove_absolute(path)
	var restored := SaveStore.new(path).recover(100.0)
	eq(restored.hearts, 915.0, "missing primary recovers from its spare")
	put('{"version": 3}')
	store = SaveStore.new(path)
	store.recover(101.0)
	ok(not store.can_save and store.problem == "unsupported_version", "newer saves take priority over backups")
	for bad: Variant in [["unknown"], ["egg"], [false], "berry"]:
		ok(GameState.from_dict({pending_snacks = bad}).has("error"), "rejects invalid pending snacks")
