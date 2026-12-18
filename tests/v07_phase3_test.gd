extends SceneTree
## v0.7 Phase 3: 12-room path choice, room types, coins, save file, meta shop, hero lock.

const TEST_SAVE := "user://v07_phase3_test_progress.cfg"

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


func frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func fresh_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)


func make_state(seed_value: int, starting := "sword") -> M3RunState:
	var value := M3RunState.new()
	value.definitions.assign(GameData.WEAPONS)
	root.add_child(value)
	value.reset_run(seed_value, starting)
	return value


func _run() -> void:
	fresh_save()
	_test_structure()
	_test_card_sets()
	_test_room_rewards()
	_test_events()
	_test_shop_room()
	_test_save_file()
	_test_meta_shop()
	await _test_scene_flow()
	await _test_menu_shop()
	_report_run_time_estimate()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_structure() -> void:
	var generator := DungeonGenerator.new()
	var all_valid := true
	for seed_value in range(300, 340):
		var rooms := generator.generate(seed_value)
		all_valid = all_valid and rooms.size() == 12 and rooms[0].type == "combat" and rooms[5].type == "mini_boss" and rooms[11].type == "final_boss"
		for index in range(rooms.size()):
			if index in [1, 2, 3, 4, 6, 7, 8, 9, 10]:
				all_valid = all_valid and bool(rooms[index].path_slot)
			# v0.8.2: every room has spawn.count_mult (x4) times the enemies.
			all_valid = all_valid and int(rooms[index].get("enemy_count", 0)) <= 8 * roundi(GameData.difficulty().spawn_count_mult)
			if index > 0:
				all_valid = all_valid and rooms[index].theme != rooms[index - 1].theme
	check(all_valid, "12 rooms: room 1 Combat, 6 Mini Boss, 12 Final Boss, path slots between, themes change per room")
	var rooms := generator.generate(77)
	var mult := roundi(GameData.difficulty().spawn_count_mult)
	# v0.8.2b: combat and treasure rooms x2.5 (elite rooms keep x4).
	var combat_mult := GameData.feedback().spawn_count_mult_combat
	check(int(rooms[0].enemy_count) == roundi(3 * combat_mult) and int(rooms[10].enemy_count) == roundi(8 * combat_mult) and int(rooms[4].enemy_count) > int(rooms[1].enemy_count), "combat ramp stretched over 12 rooms, 3 -> 8 enemies x2.5 (v0.8.2b)")
	var rng := RandomNumberGenerator.new()
	var elite := generator.build_room(3, "elite", 77, 0, rng)
	check(int(elite.enemy_count) >= 2 * mult and int(elite.enemy_count) <= 3 * mult and bool(elite.elite), "Elite room has 2-3 elite enemies x4")
	check(int(generator.build_room(3, "treasure", 77, 0, rng).enemy_count) == roundi(2 * combat_mult), "Treasure room has a light wave of 2 x2.5")
	check(int(generator.build_room(3, "shop", 77, 0, rng).enemy_count) == 0, "Shop room has no fight")


func _test_card_sets() -> void:
	var state := make_state(11)
	state.add_weapon("bow", 0)
	var sets := 0
	var distinct := true
	var mystery_sets := 0
	var mystery_cap := true
	var counts := {}
	for trial in range(600):
		var next_index: int = [1, 2, 3, 4, 6, 7, 8, 9, 10][trial % 9]
		state.last_room_type = "shop" if trial % 3 == 0 else "combat"
		state.make_path_choices(next_index)
		sets += 1
		var seen := {}
		var mysteries := 0
		for card in state.path_choices:
			distinct = distinct and not seen.has(card.type)
			seen[card.type] = true
			counts[card.type] = int(counts.get(card.type, 0)) + 1
			if card.mystery:
				mysteries += 1
			check_placement(card.type, next_index + 1, state.last_room_type)
		mystery_cap = mystery_cap and mysteries <= 1
		mystery_sets += 1 if mysteries > 0 else 0
		distinct = distinct and state.path_choices.size() == 3
	check(distinct, "each set has 3 cards with different room types")
	check(mystery_cap, "at most one ??? card per set")
	var mystery_rate := float(mystery_sets) / float(sets)
	check(mystery_rate > 0.17 and mystery_rate < 0.33, "??? appears in about 25%% of sets (%.2f)" % mystery_rate)
	check(_placement_ok, "placement: no Shop twice in a row, no Rest before room 4, no Elite in room 2")
	check(int(counts.get("combat", 0)) > int(counts.get("rest", 0)) and int(counts.get("combat", 0)) > int(counts.get("challenge", 0)), "Combat (weight 35) appears more than Rest (8) and Challenge (10)")
	state.make_path_choices(5)
	check(state.is_boss_choice() and state.path_choices[0].type == "mini_boss", "before room 6 one fixed Mini Boss card")
	state.make_path_choices(11)
	check(state.is_boss_choice() and state.path_choices[0].type == "final_boss", "before room 12 one fixed Final Boss card")
	check(not state.reroll_path(), "boss card cannot be rerolled")
	# Weights come from data.
	var elite_def := GameData.room_type("elite")
	var saved_weight := elite_def.weight
	elite_def.weight = 0
	var elite_seen := false
	for trial in range(200):
		state.last_room_type = "combat"
		state.make_path_choices(7)
		for card in state.path_choices:
			elite_seen = elite_seen or card.type == "elite"
	elite_def.weight = saved_weight
	check(not elite_seen, "room weights are read from data (weight 0 never rolls)")
	# Combat card shows its weapon type.
	state.last_room_type = "combat"
	var combat_card: Dictionary = {}
	for trial in range(50):
		state.make_path_choices(3)
		for card in state.path_choices:
			if card.type == "combat":
				combat_card = card
	check(not combat_card.is_empty() and String(combat_card.weapon_type) in ["sword", "bow"], "Combat card picks its upgrade weapon type when the set is made")
	# Path reroll from meta.
	state.path_rerolls_left = 1
	state.make_path_choices(3)
	check(state.reroll_path() and state.path_rerolls_left == 0 and state.path_choices.size() == 3 and not state.reroll_path(), "path reroll uses one charge")
	state.queue_free()


var _placement_ok := true


func check_placement(room_type: String, room_number: int, last_type: String) -> void:
	if room_type == "shop" and last_type == "shop":
		_placement_ok = false
	if room_type == "rest" and room_number < 4:
		_placement_ok = false
	if room_type == "elite" and room_number == 2:
		_placement_ok = false


func _test_room_rewards() -> void:
	var state := make_state(21)
	var result := state.complete_room({"type": "combat", "reward_weapon": "sword"})
	check(int(result.gold) == 20 and int(result.coins) == 5 and state.weapon_level("sword") == 2, "Combat: 20 gold, 5 coins, upgrade card for the shown type")
	for _i in range(3):
		state.apply_upgrade("sword")
	var gold := state.gold
	result = state.complete_room({"type": "combat", "reward_weapon": "sword"})
	check(int(result.gold) == 40 and state.gold == gold + 40, "no upgrade available gives 20 gold instead")
	result = state.complete_room({"type": "elite"})
	check(int(result.gold) == 45 and int(result.coins) == 12 and not state.pending_reward.is_empty() and int(state.pending_reward.rarity) >= 1, "Elite: 45 gold, 12 coins, weapon with Elite rarity weights (never Common)")
	var slots := state.slots.size()
	check(not state.claim_reward().is_empty() and state.slots.size() == slots + 1 and state.pending_reward.is_empty(), "reward weapon is placed")
	var elite_common := 0
	for _i in range(300):
		if state.roll_rarity_with(state.config.elite_rarity_weights) == 0:
			elite_common += 1
	check(elite_common == 0, "Elite rarity weights have 0 Common")
	state.add_weapon("bow", 0)
	result = state.complete_room({"type": "challenge"}, true)
	check(int(result.gold) == 50 and int(result.coins) == 15 and state.card_picks == 2 and state.card_choices.all(func(card: Dictionary) -> bool: return card.kind == "upgrade"), "Challenge success: 50 gold, 15 coins, choose 2 upgrade cards")
	state.clear_card_choices()
	result = state.complete_room({"type": "challenge"}, false)
	check(int(result.gold) == 15 and int(result.coins) == 5 and state.card_picks == 0, "Challenge fail: 15 gold, 5 coins, no cards")
	result = state.complete_room({"type": "treasure"})
	check(int(result.gold) == 10 and int(result.coins) == 3 and state.pending_interaction == "chest" and not state.treasure_claimed, "Treasure: 10 gold, 3 coins, then the chest")
	check(not state.claim_treasure().is_empty(), "chest gives one weapon (existing treasure flow)")
	state.finish_interaction()
	result = state.complete_room({"type": "rest"})
	check(int(result.gold) == 0 and int(result.coins) == 0 and state.pending_interaction == "rest", "Rest: no fight, no gold, heal-or-upgrade choice")
	check(state.rest_upgrade() and state.card_picks == 1 and state.pending_interaction == "", "Rest upgrade opens one upgrade card choice")
	state.clear_card_choices()
	result = state.complete_room({"type": "mini_boss"})
	check(int(result.gold) == 60 and int(result.coins) == 20 and int(state.pending_reward.rarity) >= 3, "Mini Boss: 60 gold, 20 coins, weapon Epic or higher")
	var boss_low := 0
	for _i in range(300):
		if state.roll_min_rarity(3) < 3:
			boss_low += 1
	check(boss_low == 0, "boss weapon rolls are always Epic or higher")
	state.discard_reward()
	result = state.complete_room({"type": "final_boss"})
	check(int(result.gold) == 0 and int(result.coins) == 30, "Final Boss: 30 coins")
	check(state.coins_earned == 5 + 5 + 12 + 15 + 5 + 3 + 0 + 20 + 30, "coins add up across the run")
	# Gold rush passive affects earned gold.
	var rush := make_state(22)
	rush.passive_levels["gold_rush"] = 2
	check(rush.earn_gold(100) == 130, "Gold rush: +15% gold per pick")
	rush.queue_free()
	state.queue_free()


func _test_events() -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	root.add_child(player)
	var state := make_state(31)
	# Blood Altar.
	state.event_id = "blood_altar"
	state.pending_interaction = "event"
	player.health.reset_health()
	var hp: float = player.health.current_health
	var result := state.resolve_event("offer", player)
	check(not result.is_empty() and is_equal_approx(player.health.current_health, hp * 0.8) and state.weapon_level("sword") == 2, "Blood Altar: lose 20% current HP for a random upgrade card")
	state.event_id = "blood_altar"
	state.pending_interaction = "event"
	check(not state.resolve_event("leave", player).is_empty() and state.weapon_level("sword") == 2, "Blood Altar: leave changes nothing")
	# Gambler: both outcomes over seeds.
	var wins := 0
	var losses := 0
	for seed_value in range(40):
		var gambler := make_state(1000 + seed_value)
		gambler.gold = 100
		gambler.event_id = "gambler"
		gambler.pending_interaction = "event"
		gambler.resolve_event("pay", player)
		if gambler.gold == 70 and not gambler.pending_reward.is_empty() and int(gambler.pending_reward.rarity) >= 2:
			wins += 1
		elif gambler.gold == 70 and gambler.pending_reward.is_empty():
			losses += 1
		gambler.queue_free()
	check(wins > 0 and losses > 0 and wins + losses == 40, "Gambler: pay 30, about 50%% Rare-or-better weapon (%d wins / %d)" % [wins, wins + losses])
	var broke := make_state(32)
	broke.gold = 10
	broke.event_id = "gambler"
	broke.pending_interaction = "event"
	check(broke.resolve_event("pay", player).is_empty() and broke.gold == 10, "Gambler: cannot pay without 30 gold")
	broke.queue_free()
	# Lost Pack.
	state.event_id = "lost_pack"
	state.pending_interaction = "event"
	state.resolve_event("weapon", player)
	check(int(state.pending_reward.get("rarity", -1)) == 0, "Lost Pack: take a Common weapon")
	state.discard_reward()
	state.event_id = "lost_pack"
	state.pending_interaction = "event"
	var gold := state.gold
	state.resolve_event("gold", player)
	check(state.gold == gold + 15, "Lost Pack: or take 15 gold")
	# Rest heal.
	state.pending_interaction = "rest"
	player.health.current_health = 10.0
	check(state.rest_heal(player) and is_equal_approx(player.health.current_health, 10.0 + player.health.max_health * 0.4), "Rest: heal 40% max HP")
	state.queue_free()
	player.queue_free()


func _test_shop_room() -> void:
	var state := make_state(41)
	state.open_shop()
	var upgrade_offer: Dictionary = {}
	for offer in state.shop_offers:
		if offer.kind == "upgrade":
			upgrade_offer = offer
	# v0.8.2: shop prices x1.5 (loot.shop_price_mult); rerolls unchanged.
	var card_price := roundi(70 * GameData.difficulty().loot_shop_price_mult)
	check(not upgrade_offer.is_empty() and int(upgrade_offer.price) == card_price, "Shop room: one upgrade card for 70 gold x1.5 (%d)" % card_price)
	state.gold = 200
	check(state.buy_offer(int(upgrade_offer.id), null) and state.weapon_level("sword") == 2 and state.gold == 200 - card_price, "buying the shop card levels the weapon type")
	state.gold = 130
	check(state.shop_reroll_cost() == 20 and state.reroll_shop() and state.gold == 110, "first reroll costs 20")
	check(state.shop_reroll_cost() == 30 and state.reroll_shop() and state.gold == 80, "each reroll costs 10 more")
	check(state.shop_reroll_cost() == 40, "third reroll costs 40")
	var sold_kept := state.shop_offers.any(func(offer: Dictionary) -> bool: return offer.id == upgrade_offer.id and offer.sold)
	check(sold_kept, "sold offers stay sold after a reroll")
	state.gold = 5
	check(not state.reroll_shop() and state.gold == 5, "reroll needs enough gold")
	state.queue_free()


func _test_save_file() -> void:
	fresh_save()
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "new" and MetaProgress.coins() == 0, "missing save starts fresh")
	MetaProgress.set_coins_for_test(321)
	MetaProgress.record_run(9, true, 412.5)
	var config := ConfigFile.new()
	check(config.load(TEST_SAVE) == OK and int(config.get_value("progress", "version", 0)) == MetaProgress.VERSION, "save file is a ConfigFile with the current version (v0.8: 2)")
	for key in ["coins", "unlocked_heroes", "meta_levels", "unlocked_cards", "best_time", "wins", "runs_played"]:
		check(config.has_section_key("progress", key), "save stores " + key)
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.load_progress()
	var data := MetaProgress.snapshot()
	check(MetaProgress.load_status == "loaded" and int(data.coins) == 330 and int(data.wins) == 1 and int(data.runs_played) == 1 and is_equal_approx(float(data.best_time), 412.5), "save round-trip keeps coins, wins, runs and best time")
	MetaProgress.record_run(0, true, 500.0)
	check(is_equal_approx(float(MetaProgress.snapshot().best_time), 412.5), "best time keeps the faster run")
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string("this is [not a valid = config \u0000 file")
	file.close()
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "corrupt" and MetaProgress.coins() == 0, "corrupt save starts fresh without crashing")
	var wrong := ConfigFile.new()
	wrong.set_value("progress", "version", 99)
	wrong.set_value("progress", "coins", 999)
	wrong.save(TEST_SAVE)
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "corrupt" and MetaProgress.coins() == 0, "unknown save version starts fresh")
	var settings_before := FileAccess.file_exists("user://menu_settings.cfg")
	MetaProgress.save_progress()
	check(FileAccess.file_exists("user://menu_settings.cfg") == settings_before, "menu_settings.cfg is untouched by progress saves")
	fresh_save()


func _test_meta_shop() -> void:
	fresh_save()
	check(GameData.META_UPGRADES.size() == 10, "ten meta shop items defined as data (v0.8.2c Astral Blinker unlock)")
	var expected := {"max_hp": [5, 80, 40], "damage": [5, 100, 50], "starting_gold": [3, 60, 30], "path_reroll": [2, 150, 150], "second_wind": [1, 400, 0], "card_regen": [1, 120, 0], "card_gold_rush": [1, 100, 0], "card_armor": [1, 150, 0], "hero_vine_warden": [1, 500, 0]}
	var table_ok := true
	for upgrade_id in expected:
		var upgrade := GameData.meta_upgrade(upgrade_id)
		table_ok = table_ok and upgrade != null and upgrade.max_level == expected[upgrade_id][0] and upgrade.base_price == expected[upgrade_id][1] and upgrade.price_step == expected[upgrade_id][2]
	check(table_ok, "meta shop max levels and prices match the spec")
	check(not MetaProgress.buy("max_hp"), "cannot buy without coins")
	MetaProgress.set_coins_for_test(5000)
	var prices: Array[int] = []
	for _i in range(5):
		prices.append(MetaProgress.price(GameData.meta_upgrade("max_hp")))
		MetaProgress.buy("max_hp")
	check(str(prices) == str([80, 120, 160, 200, 240]) and MetaProgress.level("max_hp") == 5, "Max HP price rises 40 per level up to Lv5")
	var coins := MetaProgress.coins()
	check(not MetaProgress.buy("max_hp") and MetaProgress.coins() == coins, "maxed item cannot be bought")
	check(not MetaProgress.is_hero_unlocked("vine_warden") and MetaProgress.is_hero_unlocked("warrior") and MetaProgress.is_hero_unlocked("archer"), "Vine Warden is locked by default")
	check(MetaProgress.buy("hero_vine_warden") and MetaProgress.is_hero_unlocked("vine_warden") and MetaProgress.coins() == coins - 500, "Vine Warden unlocks for 500 coins")
	MetaProgress.use_path_for_test(TEST_SAVE)
	check(MetaProgress.is_hero_unlocked("vine_warden") and MetaProgress.level("max_hp") == 5, "purchases are saved immediately")
	for upgrade_id in ["damage", "damage", "starting_gold", "path_reroll", "second_wind", "card_regen", "card_gold_rush", "card_armor"]:
		MetaProgress.buy(upgrade_id)
	var state := make_state(51)
	var base_damage := state.item_damage(state.slots[0])
	state.passive_levels["damage"] = 1
	state.apply_meta(MetaProgress.snapshot().meta_levels, MetaProgress.unlocked_cards())
	check(is_equal_approx(state.item_damage(state.slots[0]), base_damage * (1.0 + 0.12 + 0.08)), "meta Damage +4%/level adds to the in-run Damage passive")
	check(state.gold == 20 and state.path_rerolls_left == 1 and state.second_wind_left == 1, "Starting gold, Path reroll and Second wind apply at run start")
	check(state.passive_pool().has("regen") and state.passive_pool().has("gold_rush") and state.passive_pool().has("armor"), "unlocked cards join the level-up pool")
	check(state.passive_cap("regen") == 3 and state.passive_cap("gold_rush") == 3 and state.passive_cap("armor") == 5, "unlocked card caps: Regen 3, Gold rush 3, Armor 5")
	state.queue_free()
	var plain := make_state(52)
	check(not plain.passive_pool().has("regen"), "locked cards are not in the pool")
	plain.queue_free()


func _test_scene_flow() -> void:
	fresh_save()
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	scene.run_state = "select"
	ui.show_character_select()
	var vine_card := ui.options.find_child("HeroCard_vine_warden", false, false)
	check(vine_card != null and vine_card.find_child("HeroLock", true, false) != null, "character select shows the Vine Warden lock and price")
	ui._choose_hero("vine_warden")
	check(ui._start_button.disabled and not scene.select_character("vine_warden"), "locked hero cannot start a run")
	ui._choose_hero("warrior")
	check(not ui._start_button.disabled and scene.select_character("warrior"), "unlocked hero starts")
	check(scene.dungeon.size() == 12, "run has 12 rooms")
	# Room 1 clear: reward, path cards, exit locked until a card is picked.
	# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
	scene.room_hits = 3
	scene.debug_defeat_room_enemies()
	await process_frame
	check(scene.run_state == "cleared" and state.weapon_level("sword") == 2, "Combat clear applies its upgrade card")
	check(ui.mode == "path" and ui.options.get_child_count() == 3 and not scene.exit_portal.unlocked, "after a clear: 3 path cards, exit still locked")
	check(not ui.shop_button.visible and not ui.treasure_button.visible, "post-clear Shop/Treasure buttons are removed")
	var first_card := ui.options.get_child(0)
	check(first_card.find_child("Skulls", true, false) != null and first_card.find_child("RewardText", true, false) != null and first_card.find_child("RoomIcon", true, false) != null, "path card shows icon, skulls and reward")
	ui._select_path(0)
	check(ui.mode == "" and scene.exit_portal.unlocked and not state.chosen_path.is_empty(), "picking a card unlocks the exit")
	var chosen_type := String(state.chosen_path.type)
	scene.debug_enter_exit()
	await process_frame
	await process_frame
	check(scene.current_room_index == 1 and String(scene.get_current_room().type) == chosen_type, "the next room is the type picked on the card")
	# Walk the whole run with debug helpers.
	var boss_card_ok := false
	var visited: Array[String] = [String(scene.dungeon[0].type), chosen_type]
	var guard := 0
	while scene.run_state != "victory" and guard < 40:
		guard += 1
		# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
		scene.room_hits = 3
		scene.debug_defeat_room_enemies()
		await process_frame
		if scene.run_state == "victory":
			break
		if scene.current_room_index == 4:
			boss_card_ok = state.is_boss_choice() and String(state.path_choices[0].type) == "mini_boss"
		scene.debug_enter_exit()
		await process_frame
		await process_frame
		visited.append(String(scene.get_current_room().type))
	check(scene.run_state == "victory" and scene.current_room_index == 11, "a full run reaches victory after room 12")
	check(visited.size() == 12 and visited[5] == "mini_boss" and visited[11] == "final_boss", "visited 12 rooms with bosses at 6 and 12 (%s)" % ",".join(visited))
	check(boss_card_ok, "before room 6 the path shows one boss card")
	var snapshot := MetaProgress.snapshot()
	check(int(snapshot.coins) == state.coins_earned and state.coins_earned > 0 and int(snapshot.wins) == 1 and int(snapshot.runs_played) == 1, "victory banks coins, a win and a run (%d coins)" % state.coins_earned)
	check(ui._result_stats.text.contains("COINS +%d" % state.coins_earned) and ui._result_stats.text.contains("TOTAL %d" % MetaProgress.coins()), "results show coins earned and the new total")
	# Coins kept on death.
	scene.run_state = "select"
	scene.select_character("warrior")
	# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
	scene.room_hits = 3
	scene.debug_defeat_room_enemies()
	await process_frame
	var before := MetaProgress.coins()
	var earned := state.coins_earned
	scene.debug_enter_exit()
	await process_frame
	await process_frame
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(10000.0)
	await process_frame
	check(scene.run_state == "defeat" and MetaProgress.coins() == before + earned and earned > 0, "coins are kept on death")
	check(int(MetaProgress.snapshot().runs_played) == 2, "defeat counts a played run")
	# Challenge: take-no-hit fails on a hit; clear-in-30-s succeeds in time.
	scene.run_state = "select"
	scene.select_character("warrior")
	var rng := RandomNumberGenerator.new()
	scene.dungeon[1] = DungeonGenerator.new().build_room(1, "challenge", scene.run_seed, 0, rng)
	scene.current_room_index = 1
	scene._enter_current_room()
	scene.challenge_condition = "no_hit"
	scene._update_enemy_label()
	check(scene.enemy_label.text.begins_with("NO HIT!"), "take-no-hit condition is shown in the HUD")
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(5.0)
	# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
	scene.room_hits = 3
	scene.debug_defeat_room_enemies()
	await process_frame
	check(not bool(scene.last_room_result.success) and int(scene.last_room_result.gold) == 15 and state.card_picks == 0, "Challenge fails after a hit: 15 gold, no cards")
	scene._enter_current_room()
	scene.challenge_condition = "time"
	# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
	scene.room_hits = 3
	scene.debug_defeat_room_enemies()
	await process_frame
	check(bool(scene.last_room_result.success) and ui.mode == "cards" and state.card_picks == 2, "Challenge cleared in time: choose 2 upgrade cards")
	# Elite enemies are tougher and tinted.
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.visual_type = "stone_golem"
	enemy.elite = true
	scene.add_child(enemy)
	check(is_equal_approx(enemy.health.max_health, 36.0 * 2.5) and is_equal_approx(enemy.attack_damage, 10.0 * 1.5) and enemy.pixel_animator.self_modulate != Color.WHITE, "Elite enemies: x2.5 HP, x1.5 damage, visibly tinted")
	enemy.queue_free()
	# Second wind (meta): revive once at 50% HP.
	MetaProgress.set_coins_for_test(400)
	MetaProgress.buy("second_wind")
	ui.force_close()
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(10000.0)
	await process_frame
	await process_frame
	check(scene.run_state != "defeat" and scene.player.is_combat_active() and is_equal_approx(scene.player.health.current_health, scene.player.health.max_health * 0.5), "Second wind revives once at 50% HP")
	await create_timer(1.1).timeout
	scene.player.take_damage(10000.0)
	await process_frame
	check(scene.run_state == "defeat", "Second wind works only once per run")
	scene.queue_free()
	await process_frame


func _test_menu_shop() -> void:
	fresh_save()
	MetaProgress.set_coins_for_test(1000)
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	check(menu.get_node("MenuButtons/UpgradesButton") != null, "main menu has an UPGRADES button")
	menu._show_upgrades()
	await process_frame
	var row := menu.find_child("Upgrade_max_hp", true, false)
	check(row != null and menu.find_child("CoinsLabel", true, false).text.contains("1000"), "UPGRADES page lists items and coins")
	(row.find_child("BuyButton", true, false) as Button).pressed.emit()
	await process_frame
	check(MetaProgress.coins() == 920 and MetaProgress.level("max_hp") == 1, "buying from the menu spends coins and levels the item")
	check(menu.find_child("CoinsLabel", true, false).text.contains("920"), "UPGRADES page refreshes the coin total")
	menu.queue_free()
	await process_frame


## Model-based estimate (INFERRED, not measured play): fight time = enemy HP / effective hero DPS,
## plus spawn time, approach time and menu/transition time per room. Reported, not asserted.
func _report_run_time_estimate() -> void:
	const HERO_DPS := 30.0        # Sword 12 dmg x 2.5 attacks/s at Lv1
	const DPS_GROWTH := 0.12      # per room from levels, cards and drops (assumed)
	const UPTIME := 0.4           # share of time actually hitting (assumed)
	const APPROACH := 4.0         # seconds to engage / reach the last enemy
	const TRANSITION := 6.0       # cards, walking to the exit, loading the room
	const NON_FIGHT := 10.0       # shop / rest / event menus
	var generator := DungeonGenerator.new()
	var totals: Array[float] = []
	for seed_value in range(500, 700):
		var state := make_state(seed_value)
		var rooms := generator.generate(seed_value)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var total := 0.0
		for index in range(rooms.size()):
			var room: Dictionary = rooms[index]
			if index > 0:
				state.make_path_choices(index)
				var pick: Dictionary = state.path_choices[rng.randi_range(0, state.path_choices.size() - 1)]
				room = generator.build_room(index, String(pick.type), seed_value, int(rooms[0].theme_start), rng)
				state.last_room_type = String(pick.type)
			var definition := GameData.room_type(String(room.type))
			var dps := HERO_DPS * (1.0 + DPS_GROWTH * index) * UPTIME
			if not definition.fights:
				total += NON_FIGHT + TRANSITION
				continue
			var hp := 0.0
			match String(room.type):
				"mini_boss":
					hp = 145.0
				"final_boss":
					hp = 240.0
				_:
					hp = 36.0 * int(room.enemy_count) * (2.5 if bool(room.get("elite", false)) else 1.0)
			var spawn_time := float(room.get("spawn_interval", 0.5)) * int(room.enemy_count)
			total += maxf(hp / dps, spawn_time) + APPROACH + TRANSITION
		totals.append(total)
		state.queue_free()
	totals.sort()
	var mean := 0.0
	for value in totals:
		mean += value
	mean /= totals.size()
	print("V07_RUN_TIME_ESTIMATE ", JSON.stringify({"rooms": 12, "seeds": totals.size(), "mean_min": snappedf(mean / 60.0, 0.01), "p10_min": snappedf(totals[totals.size() / 10] / 60.0, 0.01), "p90_min": snappedf(totals[totals.size() * 9 / 10] / 60.0, 0.01), "model": "INFERRED estimate, not real play"}))
	check(mean > 0.0 and totals.size() == 200, "simulated run reports room count and estimated time (%.1f min mean)" % (mean / 60.0))
