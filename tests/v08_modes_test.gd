extends SceneTree
## v0.8 modes: Hardcore multipliers and rarity shift, extraction on victory only, Endless
## (boss every 10 rooms, tier steps), mode select -> stash pick -> run with the brought item.

const TEST_SAVE := "user://v08_modes_test_progress.cfg"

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


func make_state(mode_id: String, seed_value := 7) -> M3RunState:
	var value := M3RunState.new()
	value.definitions.assign(GameData.WEAPONS)
	value.mode = GameData.mode(mode_id)
	root.add_child(value)
	value.reset_run(seed_value, "sword")
	return value


func new_scene() -> Node2D:
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	return scene


func _run() -> void:
	Loc.set_language("en")
	fresh_save()
	_test_mode_data()
	_test_hardcore_damage_and_rarity()
	await _test_enemy_multipliers()
	_test_endless_generator()
	await _test_endless_run()
	await _test_extraction()
	await _test_setup_flow()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_mode_data() -> void:
	check(GameData.mode_ids() == ["normal", "hardcore", "endless", "boss_rush"], "four modes in order: Normal, Hardcore, Endless, Boss Rush (v0.8.5)")
	var hardcore := load("res://data/modes/hardcore.tres") as RunModeDefinition
	check(hardcore != null and hardcore == GameData.mode("hardcore"), "Hardcore tuning lives in data/modes/hardcore.tres")
	# v0.8.2b (C2): player x0.8, enemy HP x1.5 / dmg x1.4; bosses unchanged.
	check(is_equal_approx(hardcore.player_damage_mult, 0.8) and is_equal_approx(hardcore.enemy_hp_mult, 1.5) and is_equal_approx(hardcore.enemy_damage_mult, 1.4) and is_equal_approx(hardcore.boss_hp_mult, 2.2) and is_equal_approx(hardcore.boss_damage_mult, 1.8), "Hardcore multipliers: player x0.8, enemy HP x1.5 / dmg x1.4, boss HP x2.2 / dmg x1.8")
	check(is_equal_approx(hardcore.rare_weight_mult, 0.7) and is_equal_approx(hardcore.epic_up_weight_mult, 0.4) and hardcore.extraction and not hardcore.endless, "Hardcore rarity shift (Rare x0.7, Epic+ x0.4) and extraction")
	var normal := GameData.mode("normal")
	check(is_equal_approx(normal.player_damage_mult, 1.0) and is_equal_approx(normal.enemy_hp_mult, 1.0) and not normal.shifts_rarity() and not normal.extraction and not normal.endless, "Normal is unchanged")
	var endless := GameData.mode("endless")
	check(endless.endless and endless.boss_every == 10 and is_equal_approx(endless.tier_enemy_hp_mult, 1.5) and is_equal_approx(endless.tier_enemy_damage_mult, 1.3) and endless.tier_enemy_count_add == 1 and endless.tier_enemy_count_cap == 12 and is_equal_approx(endless.tier_spawn_speed_add, 0.1) and not endless.extraction, "Endless tier tuning: HP x1.5, dmg x1.3, +1 enemy (cap 12), spawn +10%, no extraction")
	check(GameData.mode("unknown") == normal, "an unknown mode id falls back to Normal")
	for run_mode in GameData.MODES:
		# v0.8.5: Boss Rush has no mode icon yet and uses the Final Boss room icon.
		var expected_icon: String = "room_final_boss" if run_mode.boss_rush else "mode_" + run_mode.id
		check(UiIcons.texture(run_mode.icon) != null and run_mode.icon == expected_icon, "%s uses its mode icon (%s)" % [run_mode.id, expected_icon])


func _test_hardcore_damage_and_rarity() -> void:
	var normal := make_state("normal")
	var hardcore := make_state("hardcore")
	for state in [normal, hardcore]:
		state.add_weapon("bow", 3)
		# v0.8.2b: from room 4 the full multiplier (rooms 1-3 ramp, tests/v082b_path_test.gd).
		state.set_room_number(4)
	check(is_equal_approx(hardcore.item_damage(hardcore.slots[0]), normal.item_damage(normal.slots[0]) * 0.8) and is_equal_approx(hardcore.item_damage(hardcore.slots[1]), normal.item_damage(normal.slots[1]) * 0.8), "Hardcore weapon damage is x0.8 for every weapon")
	normal.passive_levels["damage"] = 2
	hardcore.passive_levels["damage"] = 2
	check(is_equal_approx(hardcore.item_damage(hardcore.slots[0]), normal.item_damage(normal.slots[0]) * 0.8), "x0.8 stays a flat factor with other bonuses")
	var shifted := hardcore.mode.shift_weights(PackedInt32Array([55, 25, 11, 5, 2, 1, 1]))
	var total := 0.0
	for weight in shifted:
		total += weight
	check(is_equal_approx(total, 100.0), "shifted weights are renormalized to the same total (%.2f)" % total)
	check(is_equal_approx(shifted[2], 7.7) and is_equal_approx(shifted[3], 2.0) and is_equal_approx(shifted[4], 0.8) and is_equal_approx(shifted[5], 0.4) and is_equal_approx(shifted[6], 0.4), "Rare x0.7 and Epic, Legendary, Mythic, Divine x0.4")
	check(is_equal_approx(shifted[0] / shifted[1], 55.0 / 25.0) and shifted[0] > 55.0, "Common and Uncommon take up the rest in their old ratio")
	var elite := hardcore.mode.shift_weights(hardcore.config.elite_rarity_weights)
	check(elite[0] == 0.0 and elite[1] > 25.0 and elite[3] < 22.0, "elite weights shift down too (Common stays 0)")
	var counts := {"normal": 0, "hardcore": 0}
	var rare_counts := {"normal": 0, "hardcore": 0}
	for state in [normal, hardcore]:
		var key: String = state.mode.id
		for _i in range(6000):
			var rolled: int = state.roll_rarity()
			if rolled >= 3:
				counts[key] += 1
			if rolled == 2:
				rare_counts[key] += 1
	var ratio := float(counts.hardcore) / maxf(1.0, float(counts.normal))
	check(ratio > 0.28 and ratio < 0.55, "Hardcore rolls Epic+ about 0.4x as often (%d vs %d)" % [counts.hardcore, counts.normal])
	check(rare_counts.hardcore < rare_counts.normal, "Hardcore rolls Rare less often (%d vs %d)" % [rare_counts.hardcore, rare_counts.normal])
	normal.roll_min_rarity(3)
	check(hardcore.roll_min_rarity(3) >= 3, "boss minimum rarity still holds in Hardcore")
	normal.queue_free()
	hardcore.queue_free()


func _test_enemy_multipliers() -> void:
	var scene := await new_scene()
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	scene.clear_enemies()
	await frames()
	var room: Dictionary = scene.get_current_room()
	scene._spawn_room_enemy(room)
	await frames()
	var enemy: Node = scene.get_tree().get_first_node_in_group("enemies")
	var base: Node = (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate()
	# v0.8.2b: room 1 of the Hardcore ramp: 1 + (1.5 - 1) x 0.5 = x1.25 HP, 1 + 0.4 x 0.5 = x1.2 damage.
	check(enemy != null and is_equal_approx(enemy.health.max_health, (base.get_node("Health") as HealthComponent).max_health * 1.25) and is_equal_approx(enemy.health.current_health, enemy.health.max_health), "Hardcore room 1 enemy HP x1.25 (%.1f)" % enemy.health.max_health)
	check(is_equal_approx(enemy.attack_damage, base.attack_damage * 1.2), "Hardcore room 1 enemy damage x1.2")
	base.free()
	scene.clear_enemies()
	await frames()
	scene._spawn_room_enemy({"type": "final_boss", "theme": "stone_ruins", "tier": 0})
	await frames()
	var boss: Node = scene.get_tree().get_first_node_in_group("enemies")
	# v0.8.3: boss HP is boss.<id>.hp; skill damage scales by damage_mult.
	check(boss != null and is_equal_approx(boss.health.max_health, GameData.boss_skills().value("temple_colossus.hp") * 2.2) and is_equal_approx(boss.damage_mult, 1.8), "Hardcore Final Boss HP x2.2 and damage x1.8")
	scene.clear_enemies()
	await frames()
	scene.current_room_index = 5
	check(is_equal_approx(scene.enemy_hp_mult({"tier": 0}, false), 1.5) and is_equal_approx(scene.enemy_damage_mult({"tier": 0}, true), 1.8), "controller multipliers come from the mode")
	scene.queue_free()
	await frames(1)


func _test_endless_generator() -> void:
	var generator := DungeonGenerator.new(GameData.mode("endless"))
	var rooms := generator.generate(4242)
	check(rooms.size() == 10 and String(rooms[9].type) == "mini_boss", "Endless starts with 10 rooms; room 10 is a Mini Boss")
	generator.extend(rooms, 4242)
	generator.extend(rooms, 4242)
	generator.extend(rooms, 4242)
	var bosses := []
	for index in range(rooms.size()):
		if String(rooms[index].type) in DungeonGenerator.BOSS_ROOM_TYPES:
			bosses.append("%d:%s" % [index + 1, rooms[index].type])
	check(bosses == ["10:mini_boss", "20:final_boss", "30:mini_boss", "40:final_boss"], "every 10th room is a boss: Mini at 10, 30; Final at 20, 40 (%s)" % str(bosses))
	var themes_ok := true
	for index in range(1, rooms.size()):
		themes_ok = themes_ok and rooms[index].theme != rooms[index - 1].theme
	check(themes_ok, "themes keep rotating per room")
	check(int(rooms[0].tier) == 0 and int(rooms[9].tier) == 0 and int(rooms[10].tier) == 1 and int(rooms[29].tier) == 2 and int(rooms[35].tier) == 3, "tier = bosses beaten before the room (rooms 1-10 tier 0, 11-20 tier 1, ...)")
	var rng := RandomNumberGenerator.new()
	var tier0 := generator.build_room(3, "combat", 4242, 0, rng)
	var tier1 := generator.build_room(13, "combat", 4242, 0, rng)
	var tier9 := generator.build_room(93, "combat", 4242, 0, rng)
	# v0.8.2: every count is then multiplied (v0.8.2b: spawn.count_mult_combat, x2.5).
	var mult := GameData.feedback().spawn_count_mult_combat
	check(int(tier1.enemy_count) == roundi((float(tier0.enemy_count) / mult + 1.0) * mult), "each tier adds +1 enemy, x2.5 (%d -> %d)" % [tier0.enemy_count, tier1.enemy_count])
	check(int(tier9.enemy_count) == roundi(12 * mult), "enemy count caps at 12, x2.5 (%d)" % tier9.enemy_count)
	check(is_equal_approx(float(tier1.spawn_interval), float(tier0.spawn_interval) / 1.1), "spawn speed +10% per tier")
	var normal_room := DungeonGenerator.new().build_room(3, "combat", 4242, 0, RandomNumberGenerator.new())
	check(int(tier0.enemy_count) == int(normal_room.enemy_count) and is_equal_approx(float(tier0.spawn_interval), float(normal_room.spawn_interval)), "inside tier 0 rooms ramp like Normal")
	var ramp_early := generator.build_room(10, "combat", 4242, 0, rng)
	var ramp_late := generator.build_room(18, "combat", 4242, 0, rng)
	check(int(ramp_early.enemy_count) < int(ramp_late.enemy_count), "inside a tier rooms ramp up gently again")
	var mode := GameData.mode("endless")
	check(is_equal_approx(mode.tier_hp_mult(2), 2.25) and is_equal_approx(mode.tier_damage_mult(2), 1.69), "tier multipliers compound (tier 2: HP x2.25, dmg x1.69)")
	var normal_rooms := DungeonGenerator.new().generate(4242)
	check(normal_rooms.size() == 12 and String(normal_rooms[5].type) == "mini_boss" and String(normal_rooms[11].type) == "final_boss", "Normal still has 12 rooms with bosses at 6 and 12")
	var state := make_state("endless")
	state.make_path_choices(9)
	check(state.is_boss_choice() and String(state.path_choices[0].type) == "mini_boss", "Endless room 10 shows the Mini Boss card")
	state.make_path_choices(19)
	check(state.is_boss_choice() and String(state.path_choices[0].type) == "final_boss", "Endless room 20 shows the Final Boss card")
	state.make_path_choices(24)
	check(state.path_choices.size() == 3 and not state.is_boss_choice(), "Endless keeps the normal path-card flow past room 12")
	state.queue_free()


func _test_endless_run() -> void:
	var scene := await new_scene()
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	scene.run_state = "select"
	scene.select_character("archer", "endless")
	check(state.mode.id == "endless" and scene.is_endless() and scene.dungeon.size() == 10, "Endless run starts")
	check(scene.room_label.text.begins_with("Floor 1"), "HUD shows the floor (%s)" % scene.room_label.text)
	check(ui._mode_icon.visible and ui._mode_icon.texture == UiIcons.texture("mode_endless") and ui._tier_label.visible and ui._tier_label.text == "Tier 0", "HUD shows the Endless icon and tier")
	var guard := 0
	var final_boss_seen := false
	while scene.current_room_index < 21 and guard < 40:
		guard += 1
		var room_type := String(scene.get_current_room().get("type", ""))
		if room_type == "final_boss":
			final_boss_seen = true
		scene.debug_defeat_room_enemies()
		await frames(1)
		if room_type == "final_boss":
			check(scene.run_state == "cleared", "Endless Final Boss room %d is cleared, not a victory" % (scene.current_room_index + 1))
		scene.debug_enter_exit()
		await frames(2)
	check(final_boss_seen and scene.run_state in ["spawning", "combat", "cleared"], "the Final Boss in room 20 does not end an Endless run")
	check(scene.current_room_index == 21 and state.bosses_beaten == 2 and state.tier() == 2, "two bosses beaten -> tier 2 on floor 22 (tier %d)" % state.tier())
	check(int(scene.get_current_room().tier) == 2 and is_equal_approx(scene.enemy_hp_mult(scene.get_current_room(), false), 2.25), "floor 22 enemies have tier-2 HP (x2.25)")
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(100000.0)
	await frames(2)
	check(scene.run_state == "defeat", "death ends the Endless run")
	check(not scene.extraction_pending and ui.mode != "extract", "no extraction in Endless")
	var text: String = ui._result_stats.get_parsed_text()
	check(text.contains("FLOOR 22") and text.contains("TIER 2"), "results show the floor and tier (%s)" % text.replace("\n", " / "))
	check(scene.result_hint.text.contains("Time"), "results show the time")
	var stats := MetaProgress.mode_stats("endless")
	var top := MetaProgress.top_results("endless")
	check(int(stats.best_floor) == 22 and not top.is_empty() and int(top[0].floor) == 22 and int(top[0].tier) == 2 and String(top[0].hero) == "archer", "the Endless result stores floor 22, tier 2 and the hero")
	check(scene.new_record and ui._new_record_label.visible, "first Endless result is a NEW RECORD")
	scene.queue_free()
	await frames(1)


func _test_extraction() -> void:
	fresh_save()
	var scene := await new_scene()
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	# Hardcore death: no extraction.
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(100000.0)
	await frames(2)
	check(scene.run_state == "defeat" and not scene.extraction_pending and ui.mode != "extract" and MetaProgress.stash().is_empty(), "Hardcore death: no extraction")
	# Normal victory: no extraction.
	scene.run_state = "select"
	scene.select_character("warrior", "normal")
	scene._finish_run(true)
	await frames()
	check(not scene.extraction_pending and ui.mode != "extract" and ui.result_panel.visible, "Normal victory: no extraction")
	# Hardcore victory: pick 1 of the held weapons.
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	state.add_weapon("bow", 4)
	state.slots.append({"id": 900, "type": "runeblade", "rarity": 3, "fused": true})
	for _i in range(4):
		state.apply_upgrade("bow")
	scene._finish_run(true)
	await frames()
	check(scene.extraction_pending and ui.mode == "extract" and not ui.result_panel.visible, "Hardcore victory opens the extraction screen before the results")
	var grid := ui.options.find_child("ExtractGrid", true, false)
	check(grid != null and grid.get_child_count() == state.slots.size(), "every held weapon can be picked (%d)" % state.slots.size())
	ui.close_modal()
	check(ui.mode == "extract", "extraction cannot be closed without a pick")
	(grid.find_child("Extract_1", true, false) as Button).pressed.emit()
	await frames()
	var stash := MetaProgress.stash()
	check(stash.size() == 1 and String(stash[0].type) == "bow" and int(stash[0].rarity) == 4 and not bool(stash[0].fused), "the picked weapon goes to the stash with its type and rarity")
	check(not stash[0].has("level"), "level does not carry over")
	check(not scene.extraction_pending and ui.result_panel.visible and ui._result_stats.get_parsed_text().contains("Kept in your stash"), "results show after extraction")
	# Fused weapon keeps its fused id.
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	state.slots.append({"id": 901, "type": "runeblade", "rarity": 3, "fused": true})
	scene._finish_run(true)
	await frames()
	(ui.options.find_child("Extract_1", true, false) as Button).pressed.emit()
	await frames()
	stash = MetaProgress.stash()
	check(stash.size() == 2 and String(stash[1].type) == "runeblade" and bool(stash[1].fused) and int(stash[1].rarity) == 3, "a fused weapon keeps its fused id")
	# Full stash: pick a weapon, then a stash item to replace (auto-sold), or keep nothing.
	while not MetaProgress.stash_full():
		MetaProgress.stash_add("sword", 0)
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	state.add_weapon("whip", 5)
	scene._finish_run(true)
	await frames()
	check(ui.mode == "extract" and ui.options.find_child("ExtractGrid", true, false) != null and ui.options.find_child("ExtractSkip", true, false) != null, "a full stash still lists the held weapons, plus Don't keep anything")
	(ui.options.find_child("Extract_1", true, false) as Button).pressed.emit()
	await frames()
	var replace_grid := ui.options.find_child("ReplaceGrid", true, false)
	check(ui.mode == "extract_replace" and replace_grid != null and replace_grid.get_child_count() == MetaProgress.stash_capacity(), "then the stash is shown to pick an item to replace (%d)" % (replace_grid.get_child_count() if replace_grid else 0))
	var runeblade_uid := int(stash[1].uid)
	var runeblade_button := replace_grid.find_child("Replace_%d" % runeblade_uid, false, false) as Button
	check(runeblade_button != null and runeblade_button.text.contains("+90"), "each stash item shows its sell price (fused Epic: +90)")
	ui.close_modal()
	check(ui.mode == "extract_replace" and MetaProgress.stash_item(runeblade_uid).size() > 0, "the replace screen cannot be closed without a choice")
	var coins_before := MetaProgress.coins()
	runeblade_button.pressed.emit()
	await frames()
	check(MetaProgress.stash_item(runeblade_uid).is_empty() and MetaProgress.coins() == coins_before + 90, "the replaced item is sold for its normal price (+90)")
	stash = MetaProgress.stash()
	check(stash.size() == MetaProgress.stash_capacity() and String(stash[-1].type) == "whip" and int(stash[-1].rarity) == 5, "the picked weapon takes its place; the stash stays at capacity")
	var result_text := ui._result_stats.get_parsed_text()
	check(ui.result_panel.visible and result_text.contains("Sold") and result_text.contains("+90"), "results show the sold item and the coin amount (%s)" % result_text.replace("\n", " / "))
	# Full stash, Don't keep anything: nothing changes.
	var before := MetaProgress.stash()
	coins_before = MetaProgress.coins()
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	scene._finish_run(true)
	await frames()
	(ui.options.find_child("Extract_0", true, false) as Button).pressed.emit()
	await frames()
	(ui.options.find_child("ExtractSkip", true, false) as Button).pressed.emit()
	await frames()
	check(MetaProgress.stash() == before and MetaProgress.coins() == coins_before and ui.result_panel.visible and not scene.extraction_pending, "Don't keep anything keeps the stash and coins unchanged")
	scene.run_state = "select"
	scene.select_character("warrior", "hardcore")
	scene._finish_run(true)
	await frames()
	(ui.options.find_child("ExtractSkip", true, false) as Button).pressed.emit()
	await frames()
	check(MetaProgress.stash() == before and ui.result_panel.visible, "Don't keep anything also works on the first screen")
	scene.queue_free()
	await frames(1)


func _test_setup_flow() -> void:
	fresh_save()
	var scene := await new_scene()
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	scene.run_state = "select"
	ui.show_character_select()
	ui._choose_hero("archer")
	ui._start_selected_run()
	check(ui.mode == "mode_select" and ui.options.get_child_count() == 4, "after hero select: mode select with 4 cards (v0.8.5 Boss Rush)")
	for mode_id in ["normal", "hardcore", "endless"]:
		var card := ui.options.find_child("ModeCard_" + mode_id, false, false) as Button
		check(card != null and (card.find_child("ModeIcon", true, false) as TextureRect).texture == UiIcons.texture("mode_" + mode_id), "%s card shows its mode icon" % mode_id)
	check(ui._start_button.visible and ui._start_button.text == "START RUN", "empty stash: the mode screen starts the run")
	ui._on_close_pressed()
	check(ui.mode == "character" and ui._selected_hero == "archer", "Back returns to hero select and keeps the hero")
	# With stash items: mode select -> stash pick.
	var bow_uid := MetaProgress.stash_add("bow", 2)
	var fused_uid := MetaProgress.stash_add("thunder_lash", 5, true)
	ui._start_selected_run()
	ui._choose_mode("hardcore")
	check(ui._start_button.text == "NEXT", "with stash items the mode screen says NEXT")
	ui._start_selected_run()
	check(ui.mode == "stash_pick" and ui.options.find_child("StashNone", true, false) != null and ui.options.find_child("StashItem_%d" % bow_uid, true, false) != null and ui.options.find_child("StashItem_%d" % fused_uid, true, false) != null, "stash pick lists Bring nothing and every item")
	ui._on_close_pressed()
	check(ui.mode == "mode_select" and ui._selected_mode == "hardcore", "Back from stash pick returns to mode select")
	ui._start_selected_run()
	(ui.options.find_child("StashItem_%d" % fused_uid, true, false) as Button).pressed.emit()
	ui._start_selected_run()
	await frames()
	check(scene.run_state in ["spawning", "combat"] and state.mode.id == "hardcore" and scene.selected_character == "archer", "the run starts in the chosen mode")
	check(state.slots.size() == 2 and String(state.slots[0].type) == "bow" and String(state.slots[1].type) == "thunder_lash" and state.is_fused(state.slots[1]) and int(state.slots[1].rarity) == 5, "the brought item sits next to the starting weapon")
	check(MetaProgress.stash_item(fused_uid).is_empty() and not MetaProgress.stash_item(bow_uid).is_empty(), "the brought item leaves the stash; others stay")
	check(state.used_stash_item == {"type": "thunder_lash", "rarity": 5, "fused": true}, "used_stash_item is recorded for the run")
	check(ui._mode_icon.visible and ui._mode_icon.texture == UiIcons.texture("mode_hardcore") and not ui._tier_label.visible, "HUD shows the Hardcore icon")
	# A brought base weapon enters at Lv1.
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(100000.0)
	await frames(2)
	var results := MetaProgress.results()
	check(not results.is_empty() and Dictionary(results[-1].used_stash_item).get("type", "") == "thunder_lash", "the result stores used_stash_item")
	scene.run_state = "select"
	scene.select_character("warrior", "normal", bow_uid)
	check(state.slots.size() == 2 and String(state.slots[1].type) == "bow" and int(state.slots[1].rarity) == 2 and state.weapon_level("bow") == 1, "a brought weapon enters at Lv1 in slot 2")
	check(MetaProgress.stash().is_empty(), "both items were used up")
	scene.queue_free()
	await frames(1)
