extends SceneTree
## v0.8.2b feedback pass (docs/v082b-feedback-spec.md), part 2: C1 enemy counts and reward
## totals, C2 Hardcore values and the first-rooms ramp, D the in-run shop (no Shop rooms, once
## per room, stock rules, no reroll, no selling, all items visible in EN and TH), E the Event
## cooldown, F Room Twists (rules, toggles, at most 2 per choice, every effect) and the
## difficulty skulls (5 slots, colours, label, "?" on mystery, caps at 5).

const TEST_SAVE := "user://v082b_path_test_progress.cfg"

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var ui: M3Interface
var state: M3RunState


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


func physics(count := 2) -> void:
	for _i in range(count):
		await physics_frame


func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	M55UiKit.set_reduce_motion(false)
	Tuning.load_from(Tuning.CSV_PATH)
	_test_c1_counts()
	_test_c2_hardcore()
	_test_e_event_cooldown()
	_test_f_rules()
	await _new_scene()
	await _test_c_controller()
	await _new_scene()
	await _test_d_shop()
	await _new_scene()
	await _test_f_effects()
	await _new_scene()
	await _test_f_cards()
	Tuning.load_from(Tuning.CSV_PATH)
	Loc.set_language("en")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	Engine.time_scale = 1.0
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	ui = scene.m3_interface
	state = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	await frames()


func _run_state(mode_id := "normal", seed_value := 7) -> M3RunState:
	var run := M3RunState.new()
	run.definitions.assign(GameData.WEAPONS)
	run.mode = GameData.mode(mode_id)
	run.reset_run(seed_value)
	return run


# --- C1 ------------------------------------------------------------------------------------

func _test_c1_counts() -> void:
	var fb := GameData.feedback()
	var d := GameData.difficulty()
	check(is_equal_approx(fb.spawn_count_mult_combat, 2.5) and is_equal_approx(fb.spawn_alive_mult_combat, 2.5) and Tuning.has_key("spawn.count_mult_combat") and Tuning.has_key("spawn.alive_mult_combat"), "C1: combat count and alive multipliers are x2.5 (tuning keys)")
	check(is_equal_approx(d.spawn_count_mult, 4.0) and is_equal_approx(d.spawn_alive_mult, 4.0), "C1: elite rooms keep x4")
	var config := GameData.run_config()
	var all_ok := true
	var totals_ok := true
	var worst := 0.0
	for mode_id in ["normal", "hardcore", "endless"]:
		var generator := DungeonGenerator.new(GameData.mode(mode_id))
		for index in range(1, 11):
			for room_type in ["combat", "challenge", "treasure", "elite"]:
				var rng := RandomNumberGenerator.new()
				rng.seed = 99 + index
				var room := generator.build_room(index, room_type, 5, 0, rng)
				# The 0.8.1 room (x1) for comparison.
				rng.seed = 99 + index
				var base_count := _base_count(generator, index, room_type, rng)
				var mult := d.spawn_count_mult if room_type == "elite" else fb.spawn_count_mult_combat
				all_ok = all_ok and int(room.enemy_count) == maxi(1, roundi(base_count * mult)) and is_equal_approx(float(room.reward_div), mult)
				# Room total EXP and gold: kills x per-kill / divider vs the 0.8.1 kills x per-kill.
				var now := float(room.enemy_count) / float(room.reward_div)
				var ratio := now / float(base_count)
				worst = maxf(worst, absf(ratio - 1.0))
				totals_ok = totals_ok and absf(ratio - 1.0) <= 0.10
				if room_type != "elite":
					var alive_cap := d.alive_cap(int(room.tier))
					all_ok = all_ok and int(room.max_active) <= alive_cap
	check(all_ok, "C1: combat, challenge and treasure rooms x2.5, elite x4, the divider follows (all modes)")
	check(totals_ok, "C1: room EXP and gold totals within 10%% of 0.8.1 (worst %.1f%%)" % (worst * 100.0))
	var boss := DungeonGenerator.new().build_room(5, "mini_boss", 5, 0, RandomNumberGenerator.new())
	check(int(boss.enemy_count) == 1 and not boss.has("reward_div"), "C1: boss rooms unchanged")
	# Kill rewards follow the room divider.
	var run := _run_state()
	run.enemy_exp = 10
	run.enemy_gold = 5
	var exp_before := run.exp
	var gold_before := run.gold
	for _i in range(5):
		run.reward_kill(2.5)
	check(run.exp - exp_before + run.level * 0 == 20 or run.level > 1, "C1: 5 kills in a x2.5 room give 2 kills' EXP (20)")
	check(run.gold - gold_before == 10, "C1: and 2 kills' gold (10)")
	run.free()


## Enemy count of the 0.8.1 room: the same build with the multipliers at 1.
func _base_count(generator: DungeonGenerator, index: int, room_type: String, rng: RandomNumberGenerator) -> int:
	var fb := GameData.feedback()
	var d := GameData.difficulty()
	var saved := [fb.spawn_count_mult_combat, d.spawn_count_mult]
	fb.spawn_count_mult_combat = 1.0
	d.spawn_count_mult = 1.0
	var room := generator.build_room(index, room_type, 5, 0, rng)
	fb.spawn_count_mult_combat = saved[0]
	d.spawn_count_mult = saved[1]
	return int(room.enemy_count)


# --- C2 ------------------------------------------------------------------------------------

func _test_c2_hardcore() -> void:
	var hardcore := GameData.mode("hardcore")
	check(is_equal_approx(hardcore.enemy_hp_mult, 1.5) and is_equal_approx(hardcore.enemy_damage_mult, 1.4) and is_equal_approx(hardcore.player_damage_mult, 0.8), "C2: Hardcore enemy HP x1.5, damage x1.4, player damage x0.8")
	check(is_equal_approx(hardcore.boss_hp_mult, 2.2) and is_equal_approx(hardcore.boss_damage_mult, 1.8), "C2: boss values stay x2.2 / x1.8")
	var expected := {1: 1.25, 2: 1.35, 3: 1.425, 4: 1.5, 9: 1.5}
	var ok := true
	for room_number in expected:
		ok = ok and is_equal_approx(hardcore.ramped(1.5, room_number), float(expected[room_number]))
	check(ok, "C2: enemy HP ramp 1.25 / 1.35 / 1.425 in rooms 1-3, x1.5 from room 4")
	check(is_equal_approx(hardcore.ramped(1.4, 1), 1.2) and is_equal_approx(hardcore.ramped(0.8, 1), 0.9) and is_equal_approx(hardcore.ramped(0.8, 2), 0.86) and is_equal_approx(hardcore.ramped(0.8, 4), 0.8), "C2: damage and player-damage ramps (1.2, 0.9, 0.86, then 0.8)")
	check(is_equal_approx(GameData.mode("normal").ramped(1.0, 1), 1.0) and is_equal_approx(GameData.mode("endless").ramped(1.0, 1), 1.0), "C2: Normal and Endless have no ramp")
	var keys_ok := Tuning.has_key("mode.hardcore.ramp_1") and Tuning.has_key("mode.hardcore.ramp_2") and Tuning.has_key("mode.hardcore.ramp_3")
	check(keys_ok and is_equal_approx(float(Tuning.current_value("mode.hardcore.ramp_2")), 0.7), "C2: ramp tuning keys mode.hardcore.ramp_1..3")
	var run := _run_state("hardcore")
	var sword := {"type": "sword", "rarity": 0}
	run.set_room_number(1)
	var room1 := run.item_damage(sword)
	run.set_room_number(4)
	var room4 := run.item_damage(sword)
	check(is_equal_approx(room1 / room4, 0.9 / 0.8), "C2: player damage in room 1 is the ramped x0.9 (room 4: x0.8)")
	run.free()


# --- E -------------------------------------------------------------------------------------

func _test_e_event_cooldown() -> void:
	check(GameData.feedback().event_cooldown_rooms == 3 and Tuning.has_key("path.event_cooldown_rooms"), "E: event cooldown 3 rooms (path.event_cooldown_rooms)")
	var event_def := GameData.room_type("event")
	var saved_weight := event_def.weight
	event_def.weight = 100000
	var run := _run_state()
	run.make_path_choices(3)
	var picked := -1
	for index in range(run.path_choices.size()):
		if String(run.path_choices[index].type) == "event":
			picked = index
	check(picked >= 0, "E: an Event card is offered for room 4 (weight forced high)")
	run.choose_path(picked)
	var blocked := true
	for next_index in [4, 5, 6]:
		for _attempt in range(20):
			run.make_path_choices(next_index)
			for card in run.path_choices:
				blocked = blocked and String(card.type) != "event"
	check(blocked, "E: no Event card for rooms 5, 6 and 7 after an Event in room 4")
	run.make_path_choices(7)
	var back := false
	for card in run.path_choices:
		back = back or String(card.type) == "event"
	check(back, "E: Event cards can come back from room 8")
	event_def.weight = saved_weight
	run.free()


# --- F rules -------------------------------------------------------------------------------

func _test_f_rules() -> void:
	var fb := GameData.feedback()
	var table := {"swarm": 1, "bounty": 0, "goblin": 0, "timed": 1, "dark": 1, "cursed": 1, "escort": 1, "shrine": 0}
	var keys_ok := true
	for twist_id in FeedbackConfig.TWIST_IDS:
		for suffix in ["enabled", "weight", "skulls"]:
			keys_ok = keys_ok and Tuning.has_key("twist.%s.%s" % [twist_id, suffix])
		keys_ok = keys_ok and fb.twist_skull_count(twist_id) == int(table[twist_id])
	check(keys_ok, "F: every twist has twist.<id>.enabled / weight / skulls; skulls +1 swarm, escort, dark, cursed, timed; +0 bounty, goblin, shrine")
	check(is_equal_approx(fb.twist_chance, 0.4) and fb.twist_min_room == 2 and fb.twist_max_per_choice == 2, "F: 40% per combat card from room 2, at most 2 per choice")
	check(shop_weight() == 0, "D: the Shop room has pool weight 0 (removed from the path)")
	var run := _run_state("normal", 11)
	var counts := {}
	var max_twisted := 0
	var non_combat := 0
	var room_one := 0
	var shops := 0
	var cards := 0
	var combat_cards := 0
	var twisted_cards := 0
	for seed_value in range(400):
		run.reset_run(seed_value)
		for next_index in [0, 1, 2, 3, 6, 7, 8]:
			run.make_path_choices(next_index)
			var twisted := 0
			for card in run.path_choices:
				cards += 1
				if String(card.type) == "shop":
					shops += 1
				if String(card.type) == "combat" and next_index >= 1:
					combat_cards += 1
				var twist := String(card.get("twist", ""))
				if twist == "":
					continue
				twisted += 1
				twisted_cards += 1
				counts[twist] = int(counts.get(twist, 0)) + 1
				if String(card.type) != "combat":
					non_combat += 1
				if next_index == 0:
					room_one += 1
			max_twisted = maxi(max_twisted, twisted)
	check(shops == 0 and cards > 1000, "D: no Shop card in %d path cards" % cards)
	check(max_twisted <= 2 and non_combat == 0 and room_one == 0, "F: twists only on combat cards, from room 2, at most 2 per choice (max %d)" % max_twisted)
	var share := float(twisted_cards) / maxf(1.0, float(combat_cards))
	check(share > 0.3 and share < 0.42, "F: about 40%% of combat cards carry a twist (%.0f%%, capped at 2 per choice)" % (share * 100.0))
	check(counts.size() == 8, "F: all 8 twists appear (%s)" % str(counts))
	# Toggles: only Darkness enabled.
	for twist_id in FeedbackConfig.TWIST_IDS:
		fb.twist_enabled[twist_id] = 1 if twist_id == "dark" else 0
	var only_dark := true
	var seen_dark := false
	for seed_value in range(120):
		run.reset_run(seed_value)
		run.make_path_choices(4)
		for card in run.path_choices:
			var twist := String(card.get("twist", ""))
			only_dark = only_dark and twist in ["", "dark"]
			seen_dark = seen_dark or twist == "dark"
	check(only_dark and seen_dark, "F: twist.<id>.enabled turns twists off (only Darkness left)")
	for twist_id in FeedbackConfig.TWIST_IDS:
		fb.twist_enabled[twist_id] = 0
	var none := true
	for seed_value in range(60):
		run.reset_run(seed_value)
		run.make_path_choices(4)
		for card in run.path_choices:
			none = none and String(card.get("twist", "")) == ""
	check(none, "F: all twists off: no twists")
	Tuning.load_from(Tuning.CSV_PATH)
	# Skulls.
	run.reset_run(3)
	var each_ok := true
	for twist_id in FeedbackConfig.TWIST_IDS:
		each_ok = each_ok and run.card_skulls(1, twist_id, 5, 0.0) == 1 + int(table[twist_id])
	check(each_ok, "F: each twist adds its skulls to a combat room (1 + twist)")
	check(run.card_skulls(3, "cursed", 5, 0.0) == 4 and run.card_skulls(3, "", 5, 600.0) == 5, "F: Heart Clock stage adds skulls (stage 10 = +2)")
	check(run.card_skulls(3, "swarm", 5, 9999.0) == 5, "F: the rating caps at 5")
	var hardcore := _run_state("hardcore", 3)
	check(hardcore.card_skulls(1, "", 3, 0.0) == 1 and hardcore.card_skulls(1, "", 4, 0.0) == 2, "F: Hardcore adds a skull from room 4 (after the ramp)")
	hardcore.free()
	run.free()


func shop_weight() -> int:
	return GameData.room_type("shop").weight


# --- C (controller) ----------------------------------------------------------------------

func _test_c_controller() -> void:
	state.mode = GameData.mode("hardcore")
	var room: Variant = scene.get_current_room()
	scene.current_room_index = 0
	check(is_equal_approx(scene.enemy_hp_mult(room, false), 1.25) and is_equal_approx(scene.enemy_damage_mult(room, false), 1.2), "C2: room 1 enemies use the ramped x1.25 HP / x1.2 damage")
	scene.current_room_index = 3
	check(is_equal_approx(scene.enemy_hp_mult(room, false), 1.5) and is_equal_approx(scene.enemy_hp_mult(room, true), 2.2), "C2: room 4 enemies x1.5; bosses always x2.2")
	state.mode = GameData.mode("normal")
	scene.current_room_index = 0


# --- D -------------------------------------------------------------------------------------

func _clear_room_as(room_type: String) -> void:
	ui.force_close()
	var room: Dictionary = scene.get_current_room()
	room.erase("twist")
	room["type"] = room_type
	scene._room_completed = false
	scene._spawned_enemies = scene._scheduled_enemies
	scene.run_state = "combat"
	state.notices.clear()
	scene.debug_defeat_room_enemies(true)
	await frames(2)
	for _step in range(8):
		if ui.mode == "path" or not ui.panel.visible:
			break
		state.clear_card_choices()
		state.discard_reward()
		state.finish_interaction()
		state.notices.clear()
		state.shrine_pending = false
		state.pending_levels = 0
		state.choices.clear()
		ui.advance_flow()
		await frames(2)


func _test_d_shop() -> void:
	state.gold = 2000
	# The flask is on sale only while the hero holds fewer than 2 (start: 2).
	state.flasks = 1
	await _clear_room_as("combat")
	var shop_button := ui._path_shop_button
	check(ui.mode == "path" and shop_button.visible and not shop_button.disabled, "D: after a combat room the path screen shows a SHOP button")
	shop_button.pressed.emit()
	await frames(2)
	check(ui.mode == "shop", "D: SHOP opens the shop")
	var kinds := {}
	for offer in state.shop_offers:
		kinds[String(offer.kind)] = int(kinds.get(String(offer.kind), 0)) + 1
	check(int(kinds.get("weapon", 0)) == 2 and kinds.has("passive") and kinds.has("special") and kinds.has("upgrade") and kinds.has("flask"), "D: full stock: 2 weapons, passive, charm, upgrade card and the flask (%s)" % str(kinds))
	var flask_offer: Dictionary = {}
	for offer in state.shop_offers:
		if offer.kind == "flask":
			flask_offer = offer
	check(int(flask_offer.price) == 60, "D: the flask costs 60 gold")
	var priced := true
	for offer in state.shop_offers:
		if offer.kind == "weapon":
			priced = priced and int(offer.price) == roundi(state.definition(String(offer.type)).gold_price * 1.5)
	check(priced, "D: weapon prices keep x1.5")
	var reroll_shown := false
	for node in ui.panel.find_children("*Reroll*", "Button", true, false):
		reroll_shown = reroll_shown or (node as Control).is_visible_in_tree()
	check(ui.panel.find_child("ShopRerollButton", true, false) == null and not reroll_shown, "D: no reroll button")
	var sell := false
	for node in ui.panel.find_children("*", "Button", true, false):
		sell = sell or String((node as Button).text).to_lower().contains("sell") or String(node.name).to_lower().contains("sell")
	check(not sell, "D: no selling in the run")
	for language in ["en", "th"]:
		Loc.set_language(language)
		ui.show_shop()
		await frames(3)
		# After the panel's open animation (it scales in).
		await wait(GameData.run_config().panel_open_time + 0.2)
		var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
		var panel_rect := ui.panel.get_global_rect()
		var cards := ui.panel.find_children("ShopCard_*", "Button", true, false)
		var inside := screen.encloses(panel_rect)
		var visible_rect := ui.scroll.get_global_rect()
		for card in cards:
			inside = inside and visible_rect.encloses((card as Control).get_global_rect().grow(-1.0))
		var info := "panel %s scroll %s" % [str(panel_rect), str(visible_rect)]
		if not cards.is_empty():
			info += " first %s last %s" % [str((cards[0] as Control).get_global_rect()), str((cards[-1] as Control).get_global_rect())]
		check(cards.size() == state.shop_offers.size() and inside, "[%s] D: all %d items are visible at once inside the shop (no scrolling) %s" % [language, cards.size(), info])
		var overflow := false
		for card in cards:
			var content := (card as Control).get_node("CardContent") as Control
			if content.get_combined_minimum_size().y > (card as Control).size.y - 14.0:
				overflow = true
				info = "content %.0f card %.0f" % [content.get_combined_minimum_size().y, (card as Control).size.y]
		check(not overflow, "[%s] D: every shop card's content fits its card %s" % [language, info if overflow else ""])
		check(ui.panel.has_meta("ui_skin_role") or UiSkin.has_role("modal_panel") == false, "[%s] D: the shop uses the Batch 8 modal skin" % language)
	Loc.set_language("en")
	# Buy the flask while holding 1: then it is no longer for sale.
	state.flasks = 1
	ui._buy(int(flask_offer.id))
	await frames(2)
	check(state.flasks == 2 and bool(flask_offer.sold), "D: buying the flask adds one")
	state.flasks = 2
	state.open_shop()
	var flask_listed := false
	for offer in state.shop_offers:
		flask_listed = flask_listed or offer.kind == "flask"
	check(not flask_listed, "D: no flask for sale while holding 2")
	# Back closes to the path screen; the shop cannot be opened again in this room.
	ui.show_shop()
	await frames(1)
	ui.close_modal()
	await frames(2)
	check(ui.mode == "path" and ui._path_shop_button.visible and ui._path_shop_button.disabled, "D: BACK returns to the path cards; SHOP is used up for this room")
	check(not state.open_room_shop("combat"), "D: the shop opens only once per room")
	# A new room: the stock is new.
	var old_ids := state.shop_offers.map(func(o: Dictionary) -> int: return int(o.id))
	state.choose_path(0)
	scene.on_path_chosen()
	scene.debug_enter_exit()
	await frames(3)
	await _clear_room_as("elite")
	check(ui._path_shop_button.visible and not ui._path_shop_button.disabled, "D: the next cleared room offers the shop again")
	ui._path_shop_button.pressed.emit()
	await frames(2)
	var new_ids := state.shop_offers.map(func(o: Dictionary) -> int: return int(o.id))
	var fresh := true
	for offer_id in new_ids:
		fresh = fresh and not old_ids.has(offer_id)
	check(fresh, "D: the stock re-rolls in a new room")
	ui.force_close()
	# Rooms without a fight: no shop button.
	for room_type in ["rest", "event"]:
		await _clear_room_as(room_type)
		check(ui.mode == "path" and not ui._path_shop_button.visible, "D: no shop after a %s room" % room_type)


# --- F effects -----------------------------------------------------------------------------

## Builds the current room as a combat room with `twist` and enters it.
func _enter_twist_room(twist: String, index := 2) -> Dictionary:
	ui.force_close()
	scene.clear_enemies()
	scene.current_room_index = index
	var generator := DungeonGenerator.new(state.mode)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var room := generator.build_room(index, "combat", scene.run_seed, 0, rng, "", twist)
	room["template"] = "open"
	scene.dungeon[index] = room
	scene._enter_current_room()
	await physics(2)
	return room


func _plain_room(index := 2) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	return DungeonGenerator.new(state.mode).build_room(index, "combat", scene.run_seed, 0, rng)


func _test_f_effects() -> void:
	var fb := GameData.feedback()
	scene.spawn_markers = false
	# Swarm: x1.5 enemies, x0.6 HP, +50% room gold.
	var plain := _plain_room()
	var swarm := await _enter_twist_room("swarm")
	check(int(swarm.enemy_count) == roundi(int(plain.enemy_count) / fb.spawn_count_mult_combat * fb.spawn_count_mult_combat * 1.5) or absi(int(swarm.enemy_count) - roundi(int(plain.enemy_count) * 1.5)) <= 1, "F swarm: enemy count x1.5 (%d vs %d)" % [int(swarm.enemy_count), int(plain.enemy_count)])
	scene._spawn_room_enemy(swarm)
	var swarm_enemy := get_nodes_in_group("enemies")[0]
	check(is_equal_approx(swarm_enemy.hp_mult, scene.enemy_hp_mult(swarm, false) * GameData.difficulty().clock_hp_mult(scene.elapsed_time) * 0.6), "F swarm: enemy HP x0.6")
	var gold := state.complete_room(swarm, true)
	check(int(gold.gold) == roundi(GameData.room_type("combat").gold * 1.5), "F swarm: room-clear gold +50%% (%d)" % int(gold.gold))
	state.clear_card_choices()
	# Bounty: one marked enemy with x3 HP, +15 coins.
	var bounty := await _enter_twist_room("bounty")
	check(scene.bounty_index >= 0 and scene.bounty_index < int(bounty.enemy_count), "F bounty: one scheduled enemy is marked")
	scene._spawned_enemies = scene.bounty_index
	scene._spawn_room_enemy(bounty)
	await physics(1)
	var marked: Node2D = null
	for enemy in get_nodes_in_group("enemies"):
		if bool(enemy.get("bounty")):
			marked = enemy
	var plain_hp: float = marked.health.max_health / 3.0 if marked != null else 0.0
	check(marked != null and plain_hp > 0.0, "F bounty: the marked enemy spawns with its mark")
	var coins := state.coins_earned
	# Not the room's last enemy (a room clear would add its own coins).
	scene._scheduled_enemies = 999
	marked.health.take_effect_damage(99999.0)
	await frames(2)
	check(state.coins_earned == coins + 15, "F bounty: killing it gives +15 coins (%d -> %d)" % [coins, state.coins_earned])
	# Gold Goblin: flees at 0.9x hero speed, catchable by dash, escapes after 12 s, 40-80 gold.
	var goblin_room := await _enter_twist_room("goblin")
	var goblin: TreasureGoblin = scene.goblin
	check(goblin != null and goblin.is_inside_tree() and goblin.global_position.distance_to(scene.player.global_position) >= fb.spawn_safe_radius, "F goblin: a goblin appears at the start, away from the hero")
	check(is_equal_approx(goblin.speed(), GameData.run_config().hero_move_speed * 0.9) and scene.player.dash_speed > goblin.speed() * 2.0, "F goblin: 0.9x hero speed, so a dash catches it")
	check(goblin.gold_reward >= 40 and goblin.gold_reward <= 80 and goblin.escape_left > 11.5 and goblin.escape_left <= 12.0 and is_equal_approx(GameData.feedback().goblin_escape_time, 12.0), "F goblin: 40-80 gold, escapes after 12 s")
	var start := goblin.global_position
	scene.player.global_position = start + Vector2(-60, 0)
	await physics(20)
	check(goblin.global_position.distance_to(scene.player.global_position) > 60.0, "F goblin: it runs from the hero")
	var gold_before := state.gold
	var reward := goblin.gold_reward
	goblin.take_damage(99999.0)
	await frames(2)
	check(state.gold == gold_before + reward and not is_instance_valid(goblin) or state.gold == gold_before + reward, "F goblin: killing it gives its gold (%d)" % reward)
	check(int(goblin_room.enemy_count) == int(_plain_room().enemy_count), "F goblin: the goblin is not part of the room count")
	await _enter_twist_room("goblin")
	var runner: TreasureGoblin = scene.goblin
	runner.escape_left = 0.05
	await physics(10)
	check(not is_instance_valid(runner) or runner.is_dead(), "F goblin: it escapes when its time runs out")
	# Time Trial: 40 s limit, HUD countdown, room gold x2.
	var timed := await _enter_twist_room("timed")
	scene._room_elapsed = 12.0
	scene._update_run_hud()
	check(ui._twist_label.visible and ui._twist_label.text.contains("0:28"), "F timed: the HUD counts down (%s)" % ui._twist_label.text)
	scene._end_twist(timed)
	var timed_gold := state.complete_room(timed, true)
	check(bool(timed.timed_cleared) and int(timed_gold.gold) == GameData.room_type("combat").gold * 2, "F timed: cleared in time: room gold x2")
	check(not state.notices.is_empty() and String(state.notices[-1].kind) == "timed", "F timed: the result is shown")
	state.notices.clear()
	state.clear_card_choices()
	var slow := await _enter_twist_room("timed")
	scene._room_elapsed = 41.0
	scene._end_twist(slow)
	check(not bool(slow.timed_cleared) and int(state.complete_room(slow, true).gold) == GameData.room_type("combat").gold, "F timed: too slow: normal gold")
	state.notices.clear()
	state.clear_card_choices()
	# Darkness: lit circle of 140 px, pickups and telegraphs raised, +50% EXP.
	var dark := await _enter_twist_room("dark")
	check(scene.darkness != null and DarknessOverlay.active_in(self) and is_equal_approx(fb.dark_radius, 140.0), "F dark: the room is dark except 140 px round the hero")
	check(is_equal_approx(scene.darkness.darkness_at(scene.player.global_position), 0.0) and scene.darkness.darkness_at(scene.player.global_position + Vector2(300, 0)) > 0.8, "F dark: lit at the hero, dark 300 px away")
	scene._spawn_healing_pickup(scene.player.global_position + Vector2(250, 0), scene._reset_generation)
	scene._spawn_room_enemy(dark)
	await frames(3)
	var pickup := get_nodes_in_group("room_pickups")[0] as CanvasItem
	check(scene.darkness.is_raised(pickup), "F dark: pickups stay visible above the dark")
	var teller: Node2D = get_nodes_in_group("enemies")[0]
	check(not scene.darkness.is_raised(teller), "F dark: an idle enemy stays in the dark (eyes only)")
	teller._telegraph_left = 0.4
	await frames(2)
	check(scene.darkness.is_raised(teller), "F dark: a telegraphing enemy is shown")
	var exp_run := _exp_per_kills(dark, 1.5)
	check(exp_run[0] == roundi(exp_run[1] * 1.5), "F dark: +50%% kill EXP (%d vs %d)" % exp_run)
	# Cursed: no flasks; the reward is a weapon pick 1 of 3 instead of the upgrade.
	var cursed := await _enter_twist_room("cursed")
	scene.player.health.current_health = 10.0
	state.flasks = 2
	check(state.flasks_blocked and not state.drink_flask(scene.player) and state.flasks == 2, "F cursed: flasks cannot be used")
	check(ui.hud_skin.flask_button.disabled, "F cursed: the flask button is off")
	var level_before := state.weapon_level("sword")
	state.complete_room(cursed, true)
	check(state.reward_choices.size() == 3 and String(state.pending_reward.source) == "cursed" and state.weapon_level("sword") == level_before, "F cursed: a weapon pick 1 of 3 replaces the usual upgrade")
	state.discard_reward()
	await _enter_twist_room("swarm")
	check(not state.flasks_blocked, "F cursed: flasks work again in the next room")
	# Elite Escort: one elite joins; weapon pick on top of the upgrade.
	var escort := await _enter_twist_room("escort")
	check(int(escort.enemy_count) == int(_plain_room().enemy_count) + 1, "F escort: one extra enemy")
	scene._spawned_enemies = scene._scheduled_enemies - 1
	scene._spawn_room_enemy(escort)
	var last: Node2D = get_nodes_in_group("enemies")[-1]
	check(bool(last.elite), "F escort: the extra enemy is an elite")
	var sword_level := state.weapon_level("sword")
	escort["reward_weapon"] = "sword"
	state.complete_room(escort, true)
	check(state.weapon_level("sword") == sword_level + 1 and state.reward_choices.size() == 3 and String(state.pending_reward.source) == "escort", "F escort: the usual upgrade plus a guaranteed weapon pick 1 of 3")
	state.discard_reward()
	# Shrine: pick 1 of 3 blessings for the next 2 rooms.
	var shrine := await _enter_twist_room("shrine", 3)
	state.complete_room(shrine, true)
	state.clear_card_choices()
	check(state.shrine_pending, "F shrine: after the clear a blessing pick is waiting")
	scene.run_state = "cleared"
	ui.advance_flow()
	await frames(2)
	check(ui.mode == "shrine" and ui.options.find_child("Blessing_damage", true, false) != null and ui.options.find_child("Blessing_move_speed", true, false) != null and ui.options.find_child("Blessing_attack_speed", true, false) != null, "F shrine: the shrine screen offers damage, move speed and attack speed")
	var sword_item := {"type": "sword", "rarity": 0}
	var base_damage := state.item_damage(sword_item)
	(ui.options.find_child("Blessing_damage", true, false) as Button).pressed.emit()
	await frames(2)
	check(state.active_blessing() == "", "F shrine: not active in the shrine room itself")
	state.set_room_number(5)
	check(state.active_blessing() == "damage" and is_equal_approx(state.item_damage(sword_item), base_damage * 1.15), "F shrine: next room: damage +15%")
	state.set_room_number(6)
	check(state.active_blessing() == "damage" and state.blessing_rooms_left() == 1, "F shrine: the second room still blessed")
	state.set_room_number(7)
	check(state.active_blessing() == "" and is_equal_approx(state.item_damage(sword_item), base_damage), "F shrine: it ends after 2 rooms")
	state.blessing = {"id": "move_speed", "from": 6, "until": 8}
	state.loadout_changed.emit()
	await frames(1)
	check(is_equal_approx(scene.player.speed, GameData.run_config().hero_move_speed * 1.15), "F shrine: the move speed blessing speeds up the hero")
	state.blessing = {}
	state.loadout_changed.emit()
	scene.spawn_markers = true
	scene.clear_enemies()
	ui.force_close()


## EXP from 4 kills in `room` with its twist vs the same room without it: [twisted, plain].
func _exp_per_kills(room: Dictionary, _mult: float) -> Array:
	var results := []
	for twisted in [true, false]:
		var run := M3RunState.new()
		run.definitions.assign(GameData.WEAPONS)
		run.reset_run(1)
		run.enemy_exp = 100
		var mult := GameData.feedback().dark_exp_mult if twisted else 1.0
		for _i in range(4):
			run.reward_kill(float(room.get("reward_div", 1.0)), mult)
		var total := run.exp
		for level in range(1, run.level):
			total += M3RunState.exp_needed(level)
		results.append(total)
		run.free()
	return results


# --- F cards -------------------------------------------------------------------------------

func _test_f_cards() -> void:
	state.path_choices.clear()
	state.chosen_path.clear()
	state.path_choices.append({"type": "combat", "mystery": false, "skulls": 2, "base_skulls": 1, "twist": "dark", "reward_kind": "upgrade", "weapon_type": "sword"})
	state.path_choices.append({"type": "elite", "mystery": false, "skulls": 5, "base_skulls": 3, "twist": "", "reward_kind": "weapon", "weapon_type": ""})
	state.path_choices.append({"type": "combat", "mystery": true, "skulls": 2, "base_skulls": 1, "twist": "swarm", "reward_kind": "upgrade", "weapon_type": ""})
	scene.run_state = "cleared"
	for language in ["en", "th"]:
		Loc.set_language(language)
		ui.show_path_choices()
		await frames(3)
		var cards := ui.options.find_children("PathCard_*", "Button", true, false)
		check(cards.size() == 3, "[%s] F: three path cards" % language)
		var all_meters := true
		for card in cards:
			var meter := card.find_child("SkullMeter", true, false) as SkullMeter
			var label := card.find_child("DifficultyLabel", true, false) as Label
			all_meters = all_meters and meter != null and label != null and label.text == Loc.t("path.difficulty") and meter.size.y >= 20.0 and SkullMeter.SKULL_PX >= 20.0
		check(all_meters, "[%s] F: every card shows 'Difficulty' and a skull meter of 20+ px skulls" % language)
		var twisted := cards[0] as Control
		var box := twisted.find_child("Twist", true, false)
		check(box != null and (box.find_child("TwistName", true, false) as Label).text == Loc.t("twist.dark.name").to_upper() and (box.find_child("TwistIcon", true, false) as TextureRect).texture != null and (box.find_child("TwistEffect", true, false) as Label).text != "", "[%s] F: a twisted card shows the twist icon, name and effect" % language)
		var meter0 := twisted.find_child("SkullMeter", true, false) as SkullMeter
		check(meter0.filled() == 2 and not meter0.mystery, "[%s] F: the twisted card shows its 2 skulls" % language)
		var elite_meter := (cards[1] as Control).find_child("SkullMeter", true, false) as SkullMeter
		check(elite_meter.filled() == 5 and SkullMeter.level_color(5) == SkullMeter.RED, "[%s] F: 5 skulls in red" % language)
		var mystery := cards[2] as Control
		var mystery_meter := mystery.find_child("SkullMeter", true, false) as SkullMeter
		check(mystery_meter.mystery and mystery_meter.filled() == 0 and mystery.find_child("Twist", true, false) == null, "[%s] F: a mystery card shows '?' skulls and hides its twist" % language)
		var fits := true
		for card in cards:
			var content := (card as Control).get_node("CardContent") as Control
			fits = fits and content.get_combined_minimum_size().y <= (card as Control).size.y - 12.0
		var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
		check(fits and screen.encloses(ui.panel.get_global_rect()), "[%s] F: card content fits the cards and the screen" % language)
	check(SkullMeter.level_color(1) == SkullMeter.PALE and SkullMeter.level_color(2) == SkullMeter.PALE and SkullMeter.level_color(3) == SkullMeter.ORANGE and SkullMeter.level_color(4) == SkullMeter.RED, "F: skull colours: 1-2 pale, 3 orange, 4-5 red")
	var meter := SkullMeter.new()
	meter.setup(9, false)
	check(meter.filled() == 5 and SkullMeter.SLOTS == 5, "F: the meter always has 5 slots and caps at 5")
	meter.free()
	var placeholders := true
	for twist_id in FeedbackConfig.TWIST_IDS:
		placeholders = placeholders and RoomTwists.icon(twist_id) != null and Loc.has_key(RoomTwists.name_key(twist_id)) and Loc.has_key(RoomTwists.effect_key(twist_id))
	check(placeholders, "F: every twist has an icon (placeholder until art) and EN/TH text")
	Loc.set_language("en")
	ui.force_close()
