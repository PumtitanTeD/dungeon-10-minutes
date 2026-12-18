extends SceneTree
## v0.8 progress: save migration (version 1 -> 2), stash capacity, sell prices and the sell
## confirmation, "Bring on next run", per-mode records, top-5 lists and the NEW RECORD flag.

const TEST_SAVE := "user://v08_progress_test_progress.cfg"

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func frames(count := 2) -> void:
	for _i in range(count):
		await process_frame


func fresh_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)


func _run() -> void:
	Loc.set_language("en")
	_test_migration()
	_test_round_trip()
	_test_stash_rules()
	await _test_sell_confirmation()
	_test_records()
	await _test_results_and_panel()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_migration() -> void:
	fresh_save()
	var old := ConfigFile.new()
	old.set_value(MetaProgress.SECTION, "version", 1)
	old.set_value(MetaProgress.SECTION, "coins", 345)
	old.set_value(MetaProgress.SECTION, "unlocked_heroes", PackedStringArray(["vine_warden"]))
	old.set_value(MetaProgress.SECTION, "meta_levels", {"damage": 2, "hero_vine_warden": 1})
	old.set_value(MetaProgress.SECTION, "unlocked_cards", PackedStringArray(["regen"]))
	old.set_value(MetaProgress.SECTION, "best_time", 131.5)
	old.set_value(MetaProgress.SECTION, "wins", 3)
	old.set_value(MetaProgress.SECTION, "runs_played", 9)
	old.set_value(MetaProgress.SECTION, "intro_seen", true)
	old.save(TEST_SAVE)
	MetaProgress.load_progress()
	var data := MetaProgress.snapshot()
	check(MetaProgress.load_status == "migrated", "a version 1 save is migrated, not rejected (%s)" % MetaProgress.load_status)
	check(int(data.coins) == 345 and data.unlocked_heroes == ["vine_warden"] and int(data.meta_levels.damage) == 2 and data.unlocked_cards == ["regen"] and bool(data.intro_seen), "coins, unlocks, meta levels and intro flag survive")
	check(is_equal_approx(float(data.best_time), 131.5) and int(data.wins) == 3 and int(data.runs_played) == 9, "old totals survive")
	var normal := MetaProgress.mode_stats("normal")
	check(int(normal.runs) == 9 and int(normal.wins) == 3 and is_equal_approx(float(normal.best_time), 131.5), "old stats become Normal mode stats")
	var top := MetaProgress.top_results("normal")
	check(top.size() == 1 and bool(top[0].migrated) and is_equal_approx(float(top[0].time), 131.5), "the old best time is kept as one migrated Normal result")
	check(MetaProgress.stash().is_empty() and MetaProgress.bring_next() == -1, "the stash starts empty")
	var saved := ConfigFile.new()
	saved.load(TEST_SAVE)
	check(int(saved.get_value(MetaProgress.SECTION, "version", 0)) == MetaProgress.VERSION and MetaProgress.VERSION == 3, "the save is rewritten as the current version (v0.8.5: 3)")
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "loaded" and MetaProgress.coins() == 345, "the migrated save loads as the current version")
	# Unknown future version: start fresh without crashing.
	var future := ConfigFile.new()
	future.set_value(MetaProgress.SECTION, "version", 99)
	future.save(TEST_SAVE)
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "corrupt" and MetaProgress.coins() == 0, "an unknown version starts fresh")
	var settings := ConfigFile.new()
	check(settings.load(M55UiKit.settings_file()) in [OK, ERR_FILE_NOT_FOUND], "settings file is separate and untouched")


func _test_round_trip() -> void:
	fresh_save()
	MetaProgress.load_progress()
	var bow := MetaProgress.stash_add("bow", 3)
	var blade := MetaProgress.stash_add("chain_blade", 4, true)
	MetaProgress.set_bring_next(blade)
	MetaProgress.record_run(12, true, 99.0, {"mode": "hardcore", "hero": "warrior", "floor": 12, "used_stash_item": {"type": "bow", "rarity": 3, "fused": false}})
	MetaProgress.load_progress()
	var stash := MetaProgress.stash()
	check(MetaProgress.load_status == "loaded" and stash.size() == 2 and int(stash[0].uid) == bow and String(stash[1].type) == "chain_blade" and bool(stash[1].fused), "stash round-trips through the save")
	check(MetaProgress.bring_next() == blade, "Bring on next run is saved")
	var result: Dictionary = MetaProgress.results()[0]
	for key in ["id", "mode", "hero", "time", "floor", "tier", "used_stash_item", "version", "date"]:
		check(result.has(key), "a stored result has %s" % key)
	check(String(result.mode) == "hardcore" and String(result.hero) == "warrior" and String(result.version) == GameData.GAME_VERSION and String(result.date) != "" and Dictionary(result.used_stash_item).get("type", "") == "bow", "result values are stored (%s)" % str(result))
	var invalid := ConfigFile.new()
	invalid.load(TEST_SAVE)
	invalid.set_value(MetaProgress.SECTION, "stash", [{"uid": 5, "type": "laser", "rarity": 2}, {"uid": 6, "type": "bow", "rarity": 9}, {"uid": 7, "type": "staff", "rarity": 1}])
	invalid.save(TEST_SAVE)
	MetaProgress.load_progress()
	check(MetaProgress.stash().size() == 1 and String(MetaProgress.stash()[0].type) == "staff" and MetaProgress.bring_next() == -1, "invalid stash entries are dropped on load")


func _test_stash_rules() -> void:
	fresh_save()
	MetaProgress.load_progress()
	var config := GameData.progress_config()
	check(config == load("res://data/run/progress_config.tres") and config.stash_capacity == 20 and MetaProgress.stash_capacity() == 20, "stash capacity is 20 (data)")
	check(Array(config.sell_prices) == [5, 10, 25, 60, 150, 350, 800] and is_equal_approx(config.fused_sell_mult, 1.5), "sell prices per rarity and fused x1.5 live in data")
	var expected := [5, 10, 25, 60, 150, 350, 800]
	var prices_ok := true
	for rarity in range(7):
		prices_ok = prices_ok and MetaProgress.sell_price({"rarity": rarity, "fused": false}) == expected[rarity]
	check(prices_ok, "sell prices: 5, 10, 25, 60, 150, 350, 800")
	check(MetaProgress.sell_price({"rarity": 2, "fused": true}) == 38 and MetaProgress.sell_price({"rarity": 6, "fused": true}) == 1200, "fused weapons sell for x1.5")
	var added := 0
	for index in range(20):
		if MetaProgress.stash_add(["sword", "bow", "staff", "whip"][index % 4], index % 7) > 0:
			added += 1
	check(added == 20, "20 items can be added (%d)" % added)
	check(MetaProgress.stash().size() == 20 and MetaProgress.stash_full(), "20 items fill the stash")
	check(MetaProgress.stash_add("bow", 1) == -1 and MetaProgress.stash().size() == 20, "a 21st item is refused")
	check(MetaProgress.stash_add("laser", 1) == -1 and MetaProgress.stash_add("bow", 7) == -1, "invalid items are refused")
	var first := MetaProgress.stash()[1]
	var coins := MetaProgress.coins()
	check(MetaProgress.sell(int(first.uid)) == 10 and MetaProgress.coins() == coins + 10 and MetaProgress.stash().size() == 19, "selling an Uncommon gives 10 coins and frees a slot")
	check(MetaProgress.sell(int(first.uid)) == 0, "an item cannot be sold twice")
	var taken_uid := int(MetaProgress.stash()[0].uid)
	MetaProgress.set_bring_next(taken_uid)
	var taken := MetaProgress.take_stash_item(taken_uid)
	check(String(taken.type) == "sword" and MetaProgress.stash_item(taken_uid).is_empty() and MetaProgress.bring_next() == -1, "a brought item leaves the stash and clears Bring on next run")
	check(not MetaProgress.set_bring_next(taken_uid), "a used item cannot be marked again")
	# Replace (full stash after a Hardcore win): sell one item, keep the new one, one save.
	while not MetaProgress.stash_full():
		MetaProgress.stash_add("staff", 3)
	var victim := MetaProgress.stash()[0]
	MetaProgress.set_bring_next(int(victim.uid))
	var before_coins := MetaProgress.coins()
	var gained := MetaProgress.replace_stash_item(int(victim.uid), "storm_edge", 5, true)
	check(gained == MetaProgress.sell_price(victim) and MetaProgress.coins() == before_coins + gained, "replacing sells the old item for its normal price (+%d)" % gained)
	var after := MetaProgress.stash()
	check(after.size() == 20 and MetaProgress.stash_item(int(victim.uid)).is_empty() and String(after[-1].type) == "storm_edge" and bool(after[-1].fused) and MetaProgress.bring_next() == -1, "the new item takes the freed slot and the old mark is cleared")
	MetaProgress.load_progress()
	check(MetaProgress.stash().size() == 20 and MetaProgress.coins() == before_coins + gained, "the replacement is saved")
	check(MetaProgress.replace_stash_item(99999, "bow", 1) == -1 and MetaProgress.replace_stash_item(int(after[0].uid), "laser", 1) == -1 and MetaProgress.stash().size() == 20, "an unknown uid or invalid item changes nothing")


func _test_sell_confirmation() -> void:
	fresh_save()
	MetaProgress.load_progress()
	var uid := MetaProgress.stash_add("bow", 2)
	var other := MetaProgress.stash_add("whip", 0)
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames()
	menu._show_upgrades("items")
	await frames()
	var page := menu.find_child("Page_items", true, false) as Control
	check(page != null and page.visible and menu.find_child("StashItem_%d" % uid, true, false) != null and menu.find_child("StashItem_%d" % other, true, false) != null, "Items tab lists the stash")
	check((menu.find_child("SellValue", true, false) as RichTextLabel).text.contains("25"), "item details show the sell value")
	(menu.find_child("SellButton", true, false) as Button).pressed.emit()
	await frames()
	check(menu.is_sell_confirm_open() and MetaProgress.stash().size() == 2 and MetaProgress.coins() == 0, "Sell asks for confirmation first; nothing is sold yet")
	check((menu.find_child("SellText", true, false) as Label).text.contains("25"), "the confirmation names the price")
	(menu.find_child("SellNo", true, false) as Button).pressed.emit()
	await frames()
	check(not menu.is_sell_confirm_open() and MetaProgress.stash().size() == 2, "Cancel keeps the item")
	(menu.find_child("SellButton", true, false) as Button).pressed.emit()
	await frames()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	menu._unhandled_key_input(escape)
	await frames()
	check(not menu.is_sell_confirm_open() and menu._page == "upgrades" and MetaProgress.stash().size() == 2, "Back closes only the confirmation")
	(menu.find_child("SellButton", true, false) as Button).pressed.emit()
	await frames()
	(menu.find_child("SellYes", true, false) as Button).pressed.emit()
	await frames()
	check(MetaProgress.stash_item(uid).is_empty() and MetaProgress.coins() == 25 and MetaProgress.stash().size() == 1, "SELL sells the item for 25 coins")
	check((menu.find_child("CoinsLabel", true, false) as RichTextLabel).text.contains("25"), "the coin total updates")
	(menu.find_child("BringButton", true, false) as Button).pressed.emit()
	await frames()
	check(MetaProgress.bring_next() == other and (menu.find_child("BringButton", true, false) as Button).text == "BRINGING ON NEXT RUN", "Bring on next run marks the item")
	(menu.find_child("BringButton", true, false) as Button).pressed.emit()
	await frames()
	check(MetaProgress.bring_next() == -1, "pressing again clears the mark")
	menu.queue_free()
	await frames(1)


func _test_records() -> void:
	fresh_save()
	MetaProgress.load_progress()
	check(MetaProgress.record_run(5, true, 140.0, {"mode": "normal", "hero": "warrior", "floor": 12}), "first Normal victory is a NEW RECORD")
	check(not MetaProgress.record_run(5, true, 150.0, {"mode": "normal", "hero": "archer", "floor": 12}), "a slower victory is not a record")
	check(not MetaProgress.record_run(5, false, 60.0, {"mode": "normal", "hero": "archer", "floor": 4}), "a defeat is never a Normal record")
	check(MetaProgress.record_run(5, true, 120.0, {"mode": "normal", "hero": "vine_warden", "floor": 12}), "a faster victory is a NEW RECORD")
	check(MetaProgress.record_run(5, true, 200.0, {"mode": "hardcore", "hero": "warrior", "floor": 12}), "Hardcore records are separate from Normal")
	check(MetaProgress.record_run(1, false, 300.0, {"mode": "endless", "hero": "warrior", "floor": 14, "tier": 1}), "first Endless floor is a NEW RECORD")
	check(not MetaProgress.record_run(1, false, 320.0, {"mode": "endless", "hero": "warrior", "floor": 14, "tier": 1}), "same floor, slower: not a record")
	check(MetaProgress.record_run(1, false, 280.0, {"mode": "endless", "hero": "archer", "floor": 14, "tier": 1}), "same floor, faster: time breaks the tie")
	check(not MetaProgress.record_run(1, false, 100.0, {"mode": "endless", "hero": "archer", "floor": 9}), "a lower floor is not a record")
	check(MetaProgress.record_run(1, false, 900.0, {"mode": "endless", "hero": "archer", "floor": 31, "tier": 3}), "a higher floor is a NEW RECORD")
	var normal := MetaProgress.mode_stats("normal")
	var hardcore := MetaProgress.mode_stats("hardcore")
	var endless := MetaProgress.mode_stats("endless")
	check(int(normal.runs) == 4 and int(normal.wins) == 3 and is_equal_approx(float(normal.best_time), 120.0), "Normal: 4 runs, 3 wins, best 2:00")
	check(int(hardcore.runs) == 1 and int(hardcore.wins) == 1 and is_equal_approx(float(hardcore.best_time), 200.0), "Hardcore: own runs, wins and best time")
	check(int(endless.runs) == 5 and int(endless.wins) == 0 and int(endless.best_floor) == 31, "Endless: best floor 31")
	var top := MetaProgress.top_results("normal")
	check(top.size() == 3 and is_equal_approx(float(top[0].time), 120.0) and is_equal_approx(float(top[2].time), 150.0), "Normal top list: victories only, fastest first")
	var endless_top := MetaProgress.top_results("endless")
	check(int(endless_top[0].floor) == 31 and int(endless_top[1].floor) == 14 and is_equal_approx(float(endless_top[1].time), 280.0), "Endless top list: highest floor, then fastest")
	for index in range(8):
		MetaProgress.record_run(0, true, 300.0 + index, {"mode": "normal", "hero": "warrior", "floor": 12})
	check(MetaProgress.top_results("normal").size() == 5, "Records show the top 5 per mode")
	check(MetaProgress.top_results("normal", 50).size() == 11, "every result is stored")
	var config := GameData.progress_config()
	var kept := config.results_kept
	config.results_kept = 12
	for index in range(10):
		MetaProgress.record_run(0, false, 10.0, {"mode": "normal", "hero": "warrior", "floor": 1})
	check(MetaProgress.results().size() == 12 and MetaProgress.top_results("normal")[0].time == 120.0 and MetaProgress.top_results("endless")[0].floor == 31, "old results are pruned but top results are kept")
	config.results_kept = kept
	check(int(MetaProgress.snapshot().runs_played) == 28 and int(MetaProgress.snapshot().wins) == 12, "overall totals count every mode")


func _test_results_and_panel() -> void:
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	var ui: M3Interface = scene.m3_interface
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	scene.elapsed_time = 50.0
	scene._finish_run(true)
	await frames()
	(ui.options.find_child("Extract_0", true, false) as Button).pressed.emit()
	await frames()
	check(scene.new_record and ui._record_stamp.visible and ui._new_record_label.get_parsed_text().contains("NEW RECORD!"), "results show NEW RECORD! (on the v0.8.2c record stamp)")
	check(ui._result_mode_label.text.contains("mode_hardcore.png") and ui._result_mode_label.get_parsed_text().contains("HARDCORE"), "results show the mode")
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	scene.elapsed_time = 999.0
	scene._finish_run(true)
	await frames()
	(ui.options.find_child("Extract_0", true, false) as Button).pressed.emit()
	await frames()
	check(not scene.new_record and not ui._record_stamp.visible, "no NEW RECORD when the record is not beaten")
	scene.queue_free()
	await frames(1)
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames()
	var records_button := menu.get_node("MenuButtons/RecordsButton") as Button
	check(records_button != null and records_button.icon == UiIcons.texture("trophy") and records_button.text == "RECORDS", "main menu has a Records button with the trophy icon")
	records_button.pressed.emit()
	await frames()
	check(menu._page == "records" and menu.find_child("RecordColumns", true, false).get_child_count() == GameData.MODES.size(), "Records panel shows one column per mode")
	var normal_column := menu.find_child("Records_normal", true, false)
	var rows := 0
	for index in range(6):
		if normal_column.find_child("Record_%d" % index, true, false) != null:
			rows += 1
	check(rows == 5, "Normal column shows the top 5 (%d)" % rows)
	var medals_ok := true
	for index in range(3):
		var medal := normal_column.find_child("Record_%d" % index, true, false).find_child("Medal", true, false) as TextureRect
		medals_ok = medals_ok and medal != null and medal.texture == UiIcons.texture(["medal_gold", "medal_silver", "medal_bronze"][index])
	check(medals_ok and normal_column.find_child("Record_3", true, false).find_child("Medal", true, false) == null, "gold, silver and bronze medals on the top 3")
	var first_value := (normal_column.find_child("Record_0", true, false).find_child("Value", true, false) as RichTextLabel)
	check(first_value.get_parsed_text().contains("02:00") and first_value.text.contains("timer.png"), "Normal rows show the time with the timer icon")
	var endless_value := (menu.find_child("Records_endless", true, false).find_child("Record_0", true, false).find_child("Value", true, false) as RichTextLabel)
	check(endless_value.get_parsed_text().contains("Floor 31") and endless_value.text.contains("floor_counter.png"), "Endless rows show the floor with the floor icon")
	check((menu.find_child("Records_hardcore", true, false).find_child("RunsWins", true, false) as Label).text == "Runs 3   Wins 3", "runs and wins per mode")
	menu.queue_free()
	await frames(1)
