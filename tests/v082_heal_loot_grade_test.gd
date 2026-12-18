extends SceneTree
## v0.8.2 limited healing (no kill heal, flasks, rest and shop refills, regen unchanged),
## scarcer items (normal rooms give none, pick 1 of 3, shop x1.5) and room grades (score math
## with boundary cases, S / A rewards, no-hit boss reward, run grade, best grade per mode,
## grade stamp after ROOM CLEAR, grades on the results screen).

const TEST_SAVE := "user://v082_heal_loot_grade_test_progress.cfg"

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
	_test_grade_math()
	_test_loot_rules()
	await _new_scene()
	await _test_healing()
	await _new_scene()
	await _test_room_grade_flow()
	await _new_scene()
	await _test_choice_screens()
	await _test_records()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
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


# --- grades -----------------------------------------------------------------------------------

func _test_grade_math() -> void:
	var par := 60.0
	check(is_equal_approx(M3RunState.grade_score(0, 0.0, 30.0, par), 120.0), "no hits, no HP lost, under par: 100 + 20")
	check(is_equal_approx(M3RunState.grade_score(1, 0.05, 60.0, par), 105.0), "1 hit and 5% HP lost at par: 100 - 10 - 5 + 20")
	check(is_equal_approx(M3RunState.grade_score(0, 0.0, 90.0, par), 110.0), "1.5x par: half the speed bonus")
	check(is_equal_approx(M3RunState.grade_score(0, 0.0, 120.0, par), 100.0) and is_equal_approx(M3RunState.grade_score(0, 0.0, 300.0, par), 100.0), "2x par or slower: no speed bonus")
	check(is_equal_approx(M3RunState.grade_score(20, 1.0, 300.0, par), 0.0), "the score never goes below 0")
	var boundaries := [[95.0, "S"], [94.99, "A"], [80.0, "A"], [79.99, "B"], [60.0, "B"], [59.99, "C"], [40.0, "C"], [39.99, "D"], [0.0, "D"]]
	var ok := true
	for case in boundaries:
		ok = ok and M3RunState.grade_letter(case[0]) == case[1]
	check(ok, "letters: S >= 95, A >= 80, B >= 60, C >= 40, else D (boundaries)")
	var run := M3RunState.new()
	run.definitions.assign(GameData.WEAPONS)
	run.reset_run(4)
	run.gold = 0
	var a := run.record_grade(2, "combat", 85.0, 20, false)
	check(a.grade == "A" and run.gold == 20 and run.pending_reward.is_empty(), "grade A: the room gold again (x2 in total)")
	var s := run.record_grade(3, "combat", 99.0, 20, false)
	check(s.grade == "S" and run.reward_choices.size() == 3 and String(run.pending_reward.source) == "grade_s", "grade S: a weapon pick 1 of 3")
	run.discard_reward()
	run.record_grade(4, "mini_boss", 70.0, 60, true)
	var epic := true
	for choice in run.reward_choices:
		epic = epic and int(choice.rarity) >= 3
	check(run.reward_choices.size() == 3 and epic and String(run.pending_reward.source) == "no_hit_boss", "boss killed with no hits: an extra pick 1 of 3, Epic or higher")
	run.discard_reward()
	run.record_grade(5, "combat", 99.0, 20, false)
	run.record_grade(6, "elite", 99.0, 45, true)
	check(run.reward_queue.size() == 2 and run.reward_choices.size() == 3, "further picks wait in a queue (S, then S + no-hit boss)")
	run.discard_reward()
	check(run.reward_choices.size() == 3 and run.reward_queue.size() == 1, "the queued pick comes next")
	run.discard_reward()
	run.room_grades.clear()
	for letter_score in [99.0, 85.0, 85.0, 65.0]:
		run.record_grade(1, "combat", letter_score, 0, false)
	check(run.run_grade() == "A", "run grade = average of the room grades (S A A B -> A)")
	run.free()


# --- loot ---------------------------------------------------------------------------------------

func _test_loot_rules() -> void:
	var run := M3RunState.new()
	run.definitions.assign(GameData.WEAPONS)
	run.reset_run(8)
	run.complete_room({"type": "combat"}, true)
	check(run.pending_reward.is_empty() and run.reward_choices.is_empty(), "normal combat rooms give no weapon or item")
	run.complete_room({"type": "elite"}, true)
	var types := {}
	for choice in run.reward_choices:
		types[choice.type] = true
	check(run.reward_choices.size() == 3 and types.size() == 3 and run.pending_reward == run.reward_choices[0], "elite rooms: pick 1 of 3 different weapons")
	check(run.choose_reward(2) and run.pending_reward.type == run.reward_choices[2].type, "choosing a card selects that weapon")
	run.discard_reward()
	run.complete_room({"type": "mini_boss"}, true)
	var boss_ok := run.reward_choices.size() == 3
	for choice in run.reward_choices:
		boss_ok = boss_ok and int(choice.rarity) >= GameData.run_config().boss_weapon_min_rarity
	check(boss_ok, "bosses: pick 1 of 3 at Epic or higher")
	run.discard_reward()
	run.treasure_choices.clear()
	check(run.roll_treasure_choices().size() == 3, "treasure: pick 1 of 3")
	# v0.8.2b: the flask is on sale only while the hero holds fewer than 2.
	run.flasks = 1
	run.open_shop()
	var priced := true
	var has_flask := false
	for offer in run.shop_offers:
		match String(offer.kind):
			"passive":
				priced = priced and int(offer.price) == roundi(GameData.run_config().shop_passive_price * 1.5)
			"upgrade":
				priced = priced and int(offer.price) == roundi(GameData.run_config().shop_card_price * 1.5)
			"special":
				priced = priced and int(offer.price) == roundi(GameData.run_config().shop_charm_price * 1.5)
			"weapon":
				priced = priced and int(offer.price) == roundi(run.definition(String(offer.type)).gold_price * 1.5)
			"flask":
				has_flask = int(offer.price) == 60
			"heal":
				priced = false
	check(priced, "shop prices are x1.5 (weapons, cards, passives, charm)")
	check(has_flask and run.shop_offers.filter(func(offer) -> bool: return offer.kind == "flask").size() == 1, "the shop sells 1 flask for 60 gold (no heal offer)")
	run.free()


# --- healing --------------------------------------------------------------------------------------

func _test_healing() -> void:
	var d := GameData.difficulty()
	check(is_zero_approx(state.healing_drop_chance), "no heal drops from kills")
	scene.run_state = "combat"
	for index in range(30):
		var enemy := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate() as Node2D
		enemy.position = Vector2(300 + index * 10, 300)
		scene.add_child(enemy)
		enemy.defeated.connect(scene._on_enemy_defeated)
		enemy.take_damage(1e9)
	await frames(3)
	check(get_nodes_in_group("room_pickups").is_empty(), "30 kills drop no healing")
	# The kills levelled up (world freeze): resume before using a flask.
	if scene.is_frozen():
		scene._end_level_freeze(scene._freeze_token)
	scene.level_freeze.reset()
	paused = false
	scene.run_state = "combat"
	await frames(2)
	check(state.flasks == d.heal_flask_count and d.heal_flask_count == 2, "a run starts with 2 flasks")
	var player: CharacterBody2D = scene.player
	player.health.current_health = player.health.max_health
	check(not state.drink_flask(player) and state.flasks == 2, "a flask is not used at full HP")
	player.health.current_health = player.health.max_health * 0.3
	var before: float = player.health.current_health
	scene._on_flask_pressed()
	check(state.flasks == 1 and is_equal_approx(player.health.current_health - before, player.health.max_health * 0.35), "a flask heals 35% of max HP")
	check(ui.hud_skin.flask_count.text.contains("1"), "the flask button shows the flasks left")
	player.health.current_health = 10.0
	scene._on_flask_pressed()
	player.health.current_health = 10.0
	check(not state.drink_flask(player) and state.flasks == 0 and ui.hud_skin.flask_button.disabled, "no flasks left: nothing happens, the button is disabled")
	state.complete_room({"type": "rest"}, true)
	check(state.flasks == 1, "the rest room gives +1 flask")
	state.complete_room({"type": "rest"}, true)
	state.complete_room({"type": "rest"}, true)
	check(state.flasks == d.heal_flask_max, "flasks cap at 2")
	state.flasks = 1
	state.gold = 500
	state.open_shop()
	var flask_offer: Dictionary = state.shop_offers.filter(func(offer) -> bool: return offer.kind == "flask")[0]
	check(state.buy_offer(int(flask_offer.id), player) and state.flasks == 2 and state.gold == 440, "buying a flask: +1 flask for 60 gold")
	# Regen is unchanged (hero trait + passive per tick).
	var regen_before: float = player.regen_fraction()
	state.passive_levels["regen"] = 1
	check(is_equal_approx(player.regen_fraction(), regen_before + GameData.run_config().passive_regen), "regen passive: unchanged (+1% per pick per tick)")
	state.passive_levels.erase("regen")
	ui.hud_skin.flask_button.disabled = false
	check(ui.hud_skin.flask_button.global_position.distance_to((ui.get_node("DashButton") as Control).global_position) < 120.0, "the flask button sits next to DASH")


# --- grade flow in the game ---------------------------------------------------------------------------

func _test_room_grade_flow() -> void:
	scene.challenge_condition = ""
	scene.run_state = "combat"
	scene._room_elapsed = 10.0
	scene.room_hits = 0
	scene.debug_defeat_room_enemies(false)
	var deadline := Time.get_ticks_msec() + 4000
	while ui.moment_log.find("flow") < 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not scene.last_grade.is_empty() and state.room_grades.size() == 1, "a cleared combat room gets a grade")
	check(ui.moment_log.find("grade") > ui.moment_log.find("banner") and ui.moment_log.find("grade") < ui.moment_log.find("flow"), "the grade stamps in after the ROOM CLEAR banner %s" % str(ui.moment_log))
	check(scene.last_grade.grade == "S", "a fast clear with no hits is grade S")
	check(ui.mode == "reward" or not state.reward_choices.is_empty(), "grade S offers its weapon pick in the post-clear flow")
	ui.force_close()


func _test_choice_screens() -> void:
	scene.run_state = "cleared"
	state.complete_room({"type": "elite"}, true)
	ui.show_weapon_reward()
	await wait(0.6)
	var cards := ui._card_nodes()
	check(cards.size() == 3 and ui.mode == "reward", "the reward screen shows 3 weapon cards")
	var gems := 0
	for card in cards:
		if card.find_child("RarityGem", true, false) != null:
			gems += 1
	check(gems == 3, "each weapon card shows its rarity gem")
	var chosen_type := String(state.reward_choices[1].type)
	var slots_before := state.slots.size()
	(cards[1] as Button).pressed.emit()
	await frames(3)
	check(state.slots.size() == slots_before + 1 and String(state.slots[-1].type) == chosen_type, "picking the 2nd card adds that weapon")
	# Results: room grades and the run grade.
	state.room_grades.clear()
	state.record_grade(1, "combat", 99.0, 0, false)
	state.record_grade(2, "combat", 85.0, 0, false)
	ui.force_close()
	scene._finish_run(true)
	await wait(0.5)
	check(ui._result_stats.get_parsed_text().contains("S A") and ui._result_stats.get_parsed_text().contains("Run grade"), "the results show each room's grade and the run grade")


func _test_records() -> void:
	var stats := MetaProgress.mode_stats("normal")
	check(String(stats.get("best_grade", "")) != "", "the best run grade is saved per mode (%s)" % String(stats.get("best_grade", "")))
	var result: Dictionary = MetaProgress.top_results("normal")[0] if not MetaProgress.top_results("normal").is_empty() else {}
	check(String(result.get("grade", "")) != "" and (result.get("grades", []) as Array).size() >= 1, "local records keep the run grade and room grades")
