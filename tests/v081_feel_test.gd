extends SceneTree
## v0.8.1 big moments: the level-up freeze (stops enemies, projectiles, spawns and the clock,
## then resumes), the 2 s freeze cooldown, the room-clear order and slow-motion timing, the EXP
## curve, Reduce motion, and that animations never change a game result (same seed, same
## choices, animations on and off -> same outcome).

const TEST_SAVE := "user://v081_feel_test_progress.cfg"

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


func physics(count: int) -> void:
	for _i in range(count):
		await physics_frame


## Real seconds (ignores slow motion).
func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	Loc.set_language("en")
	MetaProgress.mark_intro_seen()
	M55UiKit.set_effects(true)
	M55UiKit.set_reduce_motion(false)
	Tuning.load_from(Tuning.CSV_PATH)
	_test_exp_curve()
	_test_freeze_rules()
	_test_ring_size_rule()
	await _new_scene()
	await _test_freeze_in_game()
	await _test_room_clear(false)
	await _test_room_clear(true)
	await _test_reduce_motion()
	await _test_same_outcome()
	await _test_release_hud()
	M55UiKit.set_reduce_motion(false)
	Engine.time_scale = 1.0
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames()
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


func _make_enemy(at: Vector2) -> Node2D:
	var enemy := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate() as Node2D
	enemy.position = at
	scene.add_child(enemy)
	enemy.defeated.connect(scene._on_enemy_defeated)
	return enemy


# --- EXP ------------------------------------------------------------------------------

func _test_exp_curve() -> void:
	var config := GameData.run_config()
	check(config.exp_base == 20 and is_equal_approx(config.exp_growth, 1.25), "EXP base (Lv1->2 = 20, as before) and growth 1.25 are data values")
	var expected := [20, 25, 31, 39, 49, 61, 76, 95, 119, 149]
	var values: Array = []
	for level in range(1, 11):
		values.append(M3RunState.exp_needed(level))
	check(values == expected, "EXP curve: each level needs 25%% more, rounded (%s)" % str(values))
	check(M3RunState.exp_needed(5) == 49, "Lv5 -> Lv6 needs 49 EXP")
	check(M3RunState.exp_needed(10) == 149, "Lv10 -> Lv11 needs 149 EXP")
	var rounded_chain := true
	for level in range(1, 30):
		rounded_chain = rounded_chain and M3RunState.exp_needed(level + 1) == roundi(M3RunState.exp_needed(level) * 1.25)
	check(rounded_chain, "need(L+1) = round(need(L) x 1.25) for 30 levels")
	check(M3RunState.exp_needed(3, 10, 2.0) == 40, "base and growth are parameters (10, x2 -> 40 at Lv3)")
	var run_state := M3RunState.new()
	run_state.reset_run(5)
	run_state.award_exp(20 + 25 + 31 + 39)
	check(run_state.level == 5 and run_state.exp == 0 and run_state.exp_threshold() == 49, "awarding 115 EXP from Lv1 reaches exactly Lv5")
	run_state.free()


# --- freeze rules (no scene) ---------------------------------------------------------------

func _test_freeze_rules() -> void:
	var freeze := LevelUpFreeze.new()
	check(freeze.request(1) and freeze.active and is_equal_approx(freeze.remaining, 1.2), "a level-up starts a 1.2 s freeze")
	check(not freeze.tick_freeze(1.0) and freeze.active, "still frozen after 1.0 s")
	check(freeze.tick_freeze(0.25) and not freeze.active, "the freeze ends after 1.2 s")
	check(not freeze.request(1) and freeze.queued_levels == 1, "a level-up within 2 s of the last freeze does not freeze; it is queued for the badge")
	freeze.tick_game(1.5)
	check(not freeze.request(1) and freeze.queued_levels == 2, "still no freeze 1.5 s after the last one")
	freeze.tick_game(0.6)
	check(freeze.request(3) and freeze.shown_levels == 3 and freeze.queued_levels == 0, "after 2 s a new freeze is allowed and shows LEVEL UP x3")
	freeze.end_freeze()
	freeze.tick_game(5.0)
	check(freeze.request(1, true) and is_equal_approx(freeze.remaining, 0.4), "Reduce motion: the freeze is 0.4 s")


# --- freeze in the game -------------------------------------------------------------------

func _test_freeze_in_game() -> void:
	scene.run_state = "combat"
	var walker := _make_enemy(Vector2(420, 300))
	walker.move_speed = 120.0
	var victim := _make_enemy(Vector2(400, 420))
	await frames(3)
	var arrow := ArrowProjectile.new()
	scene.add_child(arrow)
	arrow.global_position = Vector2(200, 430)
	arrow.launch(scene.player.basic_sword, Vector2.UP, 4000.0, 40.0)
	var arrow_start := arrow.global_position
	await physics(4)
	check(is_instance_valid(arrow) and arrow.global_position != arrow_start, "a test arrow flies before the freeze")
	state.exp = state.exp_threshold() - 1
	var clock_before: float = scene.elapsed_time
	victim.take_damage(9999.0)
	await frames(2)
	var walker_at := walker.global_position
	var arrow_at := arrow.global_position if is_instance_valid(arrow) else Vector2.INF
	var spawn_timer: float = scene._spawn_timer
	var clock_frozen: float = scene.elapsed_time
	check(scene.is_frozen() and paused, "a level-up kill in combat freezes the world")
	var pop := ui.find_child("LevelUpPop", true, false) as Control
	check(pop != null and pop.visible and (pop.find_child("LevelPopText", true, false) as Label).text == "LEVEL UP!", "LEVEL UP! pops in above the hero")
	# v0.8.2b (B3): the hero keeps moving and aiming during the freeze; weapons stay silent.
	check(not ui.is_input_locked() and scene.player.freeze_invulnerable and scene.player.weapons_silent(), "touch input stays live during the freeze (weapons silent, no damage)")
	check(player_glows(), "the hero glows during the freeze")
	await wait(0.5)
	check(walker.global_position == walker_at, "enemies do not move during the freeze")
	check(not is_instance_valid(arrow) or arrow.global_position == arrow_at, "projectiles do not move during the freeze")
	check(is_equal_approx(scene.elapsed_time, clock_frozen) and is_equal_approx(clock_frozen, clock_before) and is_equal_approx(scene._spawn_timer, spawn_timer), "the run clock and spawn timer stop during the freeze")
	check(not ui.panel.visible and ui.mode == "", "no pick screen opens (cards wait for the room clear)")
	await wait(0.85)
	check(not scene.is_frozen() and not paused and not ui.is_input_locked(), "the game resumes after 1.2 s")
	await wait(0.2)
	check(scene.elapsed_time > clock_frozen, "the run clock runs again")
	check(walker.global_position != walker_at, "enemies move again")
	# A second level-up within 2 s: no freeze, the badge counts.
	var second := _make_enemy(Vector2(500, 200))
	await frames(2)
	state.exp = state.exp_threshold() - 1
	second.take_damage(9999.0)
	await frames(2)
	check(not scene.is_frozen() and not paused and ui._level_badge.visible and state.pending_levels == 2, "a level-up within 2 s does not freeze again; the badge shows the count")
	check((ui._level_badge.find_child("LevelUpText", true, false) as Label).text.contains("2"), "the badge shows LEVEL UP x2")
	# After the cooldown, several levels at once: one freeze with LEVEL UP xN.
	await wait(2.1)
	var big := _make_enemy(Vector2(520, 220))
	await frames(2)
	state.exp = 0
	# v0.8.2: kill EXP is divided by spawn.reward_div, so this kill carries that much more.
	state.enemy_exp = roundi((state.exp_threshold() + M3RunState.exp_needed(state.level + 1) + 1) * GameData.difficulty().spawn_reward_div)
	big.take_damage(9999.0)
	await frames(2)
	state.enemy_exp = GameData.run_config().enemy_exp
	check(scene.is_frozen() and (pop.find_child("LevelPopText", true, false) as Label).text == "LEVEL UP! ×2", "two levels at once: one freeze that shows LEVEL UP ×2")
	scene._end_level_freeze(scene._freeze_token)
	check(not paused, "ending the freeze unpauses")
	for node in [walker]:
		if is_instance_valid(node):
			node.queue_free()
	await frames()


func player_glows() -> bool:
	return scene.player.modulate != Color.WHITE or ui._glow_tween != null


# --- room clear -----------------------------------------------------------------------------

func _test_room_clear(boss: bool) -> void:
	await _new_scene()
	scene.challenge_condition = ""
	if boss:
		scene.get_current_room()["type"] = DungeonGenerator.ROOM_MINI_BOSS
	var leftover := Sprite2D.new()
	leftover.add_to_group("room_effects")
	scene.add_child(leftover)
	var label := "boss" if boss else "room"
	var started := Time.get_ticks_msec()
	scene.debug_defeat_room_enemies(false)
	await frames(2)
	check(is_equal_approx(Engine.time_scale, 0.3), "%s clear: slow motion at 30%% speed" % label)
	var ring := scene.find_child("RoomClearWave", true, false) as AnimatedSprite2D
	check(ring != null, "%s clear: the clear ring plays" % label)
	if ring != null:
		_check_ring(ring, label)
		# Runs alongside the rest of the clear sequence (not awaited) so its timing is unchanged.
		_watch_ring(ring, label)
	check(not ui._clear_banner.visible, "%s clear: the banner waits for the slow motion" % label)
	await wait(0.45)
	check(not is_instance_valid(leftover) or leftover.modulate.a < 0.1 or leftover.is_queued_for_deletion(), "%s clear: leftover projectiles and effects dissolve" % label)
	var deadline := Time.get_ticks_msec() + 3000
	while ui.moment_log.find("flow") < 0 and Time.get_ticks_msec() < deadline:
		await process_frame
	# v0.8.2: the room grade stamps in after the banner, before the choices.
	var expected: Array[String] = ["slowmo", "wave", "dissolve", "banner", "grade", "flow"]
	check(ui.moment_log == expected, "%s clear order: slow motion, ring, dissolve, banner, grade, then the choices (%s)" % [label, str(ui.moment_log)])
	var slow_ms: int = int(ui.moment_times.get("banner", 0)) - int(ui.moment_times.get("slowmo", 0))
	var banner_ms: int = int(ui.moment_times.get("flow", 0)) - int(ui.moment_times.get("banner", 0))
	var slow_expected := 1000 if boss else 500
	check(absi(slow_ms - slow_expected) <= 120, "%s clear: slow motion lasts %d ms (got %d)" % [label, slow_expected, slow_ms])
	check(absi(banner_ms - 1500) <= 150, "%s clear: the banner holds 1.5 s (got %d ms)" % [label, banner_ms])
	check(is_equal_approx(Engine.time_scale, 1.0), "%s clear: normal speed after the slow motion" % label)
	check(ui.mode != "" or not state.path_choices.is_empty(), "%s clear: the post-clear sequence starts" % label)
	var banner_text := (ui._clear_banner.find_child("RoomClearText", true, false) as Label).text
	check(banner_text == ("BOSS DEFEATED" if boss else "ROOM CLEAR"), "%s clear: the banner text is drawn on the art (%s)" % [label, banner_text])
	print("  %s clear took %d ms" % [label, Time.get_ticks_msec() - started])


# --- Reduce motion ----------------------------------------------------------------------------

func _test_reduce_motion() -> void:
	M55UiKit.set_reduce_motion(true)
	var settings := ConfigFile.new()
	settings.load(M55UiKit.settings_file())
	check(bool(settings.get_value("visuals", "reduce_motion", false)), "Reduce motion is saved in the settings file")
	UiAnim.reduce_motion = false
	M55UiKit.read_settings()
	check(UiAnim.reduce_motion, "Reduce motion is read back from the settings file")
	await _new_scene()
	# Freeze still happens, but shorter.
	scene.run_state = "combat"
	var victim := _make_enemy(Vector2(400, 420))
	await frames(2)
	state.exp = state.exp_threshold() - 1
	victim.take_damage(9999.0)
	await frames(2)
	check(scene.is_frozen() and is_equal_approx(scene.level_freeze.remaining, 0.4), "Reduce motion: the freeze still happens, 0.4 s")
	await wait(0.55)
	check(not scene.is_frozen() and not paused, "Reduce motion: the game resumes after 0.4 s")
	# No slow motion, ring, shake or slide; the banner fades in at once.
	scene.debug_defeat_room_enemies(false)
	await frames(5)
	check(is_equal_approx(Engine.time_scale, 1.0) and scene.find_child("RoomClearWave", true, false) == null, "Reduce motion: no slow motion and no ring")
	check(ui._clear_banner.visible and ui.moment_log.find("slowmo") < 0, "Reduce motion: the banner shows at once")
	check(CombatFeel.shake(scene.camera) == null, "Reduce motion: no screen shake")
	var arrived := [false]
	var flying := UiAnim.fly_icon(ui._fx_layer, UiIcons.texture("coin"), Vector2.ZERO, Vector2(100, 100), func() -> void: arrived[0] = true)
	check(flying == null and arrived[0], "Reduce motion: no flying icons")
	check(UiAnim.float_text(ui._fx_layer, Vector2(100, 100), "+5", Color.WHITE) == null, "Reduce motion: no floating +N")
	# Panels and cards only fade; the tap lock stays.
	var deadline := Time.get_ticks_msec() + 3000
	while ui.mode == "" and Time.get_ticks_msec() < deadline:
		await process_frame
	await frames(1)
	check(is_equal_approx(ui.panel.scale.x, 1.0), "Reduce motion: panels do not scale")
	check(ui.is_input_locked(), "Reduce motion: the tap lock after a screen opens stays")
	var cards: Array = ui._card_nodes()
	var positions: Array = []
	for card in cards:
		positions.append(card.position)
	await wait(0.2)
	var still := true
	for index in range(cards.size()):
		still = still and cards[index].position == positions[index]
	check(still and not cards.is_empty() and is_equal_approx((cards[0] as Control).modulate.a, 1.0), "Reduce motion: cards fade in without sliding")
	M55UiKit.set_reduce_motion(false)


# --- animations never change results -----------------------------------------------------------

func _test_same_outcome() -> void:
	var with_motion := await _simulate(83017, false)
	var without_motion := await _simulate(83017, true)
	print("  outcome (animations on):  ", with_motion)
	print("  outcome (animations off): ", without_motion)
	check(not with_motion.is_empty() and with_motion == without_motion, "same seed and choices give the same outcome with animations on and off")
	check(int(with_motion.get("room", 0)) >= 5, "the simulated runs went through several rooms")


## Plays rooms with the real UI handlers (pick animations, freezes, fades included).
func _simulate(seed_value: int, reduce: bool) -> Dictionary:
	M55UiKit.set_reduce_motion(reduce)
	await _new_scene()
	scene.start_new_run(seed_value)
	await frames(2)
	for _room in range(6):
		if scene.run_state not in ["spawning", "combat", "cleared"]:
			break
		if scene.run_state in ["spawning", "combat"]:
			# Four kills worth of EXP and Gold (freezes play in the animated run).
			for _kill in range(4):
				var dummy := Node2D.new()
				scene.add_child(dummy)
				scene._on_enemy_defeated(dummy)
				dummy.queue_free()
			scene.debug_defeat_room_enemies(true)
		elif ui.banner_active:
			ui._end_room_clear_banner()
		var guard := 0
		while scene.run_state == "cleared" and state.chosen_path.is_empty() and guard < 40:
			guard += 1
			if not _resolve_screen():
				ui.advance_flow()
				if ui.mode == "" and state.chosen_path.is_empty():
					break
			await frames(1)
		if state.chosen_path.is_empty():
			break
		scene._on_exit_entered()
		var deadline := Time.get_ticks_msec() + 2000
		while scene.run_state == "transition" and Time.get_ticks_msec() < deadline:
			await process_frame
		while scene.is_frozen():
			await process_frame
	var outcome := {
		"room": scene.current_room_index,
		"gold": state.gold,
		"level": state.level,
		"exp": state.exp,
		"coins": state.coins_earned,
		"kills": scene.kills,
		"passives": state.passive_levels.duplicate(),
		"weapon_levels": state.weapon_levels.duplicate(),
		"slots": state.slots.map(func(item: Dictionary) -> String: return "%s/%d" % [item.type, item.rarity]),
		"state": scene.run_state,
	}
	scene._stop_moments()
	return outcome


func _resolve_screen() -> bool:
	match ui.mode:
		"level":
			ui._select_passive(state.choices[0])
		"cards":
			ui._select_card(0)
		"path":
			ui._select_path(0)
		"reward":
			ui._take_reward()
		"replace":
			ui._replace(0)
		"confirm_discard":
			ui._discard_reward(ui._replacement)
		"rest":
			ui._rest_heal()
		"event":
			var leave := {"blood_altar": "leave", "gambler": "leave", "lost_pack": "gold"}
			ui._resolve_event(String(leave.get(state.event_id, "leave")))
		"message":
			ui.advance_flow()
		"shop", "treasure":
			ui.close_modal()
		"treasure_pick":
			ui._pick_treasure(0)
		"notice":
			ui._close_notice()
		"shrine":
			ui._pick_blessing("damage", 0)
		_:
			return false
	return true


# --- clear ring bounds (owner review of 0.8.1) ------------------------------------------------

func _test_ring_size_rule() -> void:
	var room := Rect2(80, 50, 800, 440)
	check(is_equal_approx(M3Interface.clear_wave_final_scale(room.get_center(), room, 3.0), 220.0 / 128.0), "ring: from the room centre it stops at the nearest wall (220 px)")
	check(is_equal_approx(M3Interface.clear_wave_final_scale(Vector2(1000, 1000), Rect2(0, 0, 2000, 2000), 3.0), 3.0), "ring: the scale is capped at 3x in a big room")
	check(is_equal_approx(M3Interface.clear_wave_final_scale(Vector2(85, 60), room, 3.0), 0.75), "ring: next to a wall it keeps a small visible size")
	check(is_equal_approx(GameData.run_config().room_clear_wave_max_scale, 3.0) and Tuning.has_key("fx.room_clear.wave_max_scale"), "ring: the 3x cap is a tuning value")


func _check_ring(ring: AnimatedSprite2D, label: String) -> void:
	var box := ring.get_parent() as Control
	var room: Rect2 = preload("res://scripts/arena.gd").INNER_BOUNDS
	check(box != null and box.clip_contents and Rect2(box.global_position, box.size).is_equal_approx(room), "%s clear: the ring is clipped to the room floor %s" % [label, room])
	var final_scale := float(ring.get_meta("final_scale", 99.0))
	check(final_scale <= 3.0 + 0.001, "%s clear: the ring scale is capped at 3x (%.2f)" % [label, final_scale])
	var hud_layer := scene.get_node("UI") as CanvasLayer
	check(ring.get_canvas_layer_node() == null and hud_layer.layer > 0, "%s clear: the ring draws in the world, below the HUD and joysticks (UI layer %d)" % [label, hud_layer.layer])


func _watch_ring(ring: AnimatedSprite2D, label: String) -> void:
	var final_scale := float(ring.get_meta("final_scale", 99.0))
	var max_scale := 0.0
	var faded_at_full := true
	var deadline := Time.get_ticks_msec() + 2500
	while is_instance_valid(ring) and Time.get_ticks_msec() < deadline:
		max_scale = maxf(max_scale, ring.scale.x)
		if ring.scale.x >= final_scale - 0.01 and ring.modulate.a > 0.05:
			faded_at_full = false
		await process_frame
	check(max_scale <= 3.0 + 0.001 and max_scale <= final_scale + 0.001, "%s clear: the ring never grows past its cap (max %.2f)" % [label, max_scale])
	check(faded_at_full, "%s clear: the ring has faded out before its edge reaches the wall" % label)


# --- enemy counter is debug only (owner review of 0.8.1) --------------------------------------

func _test_release_hud() -> void:
	await _new_scene()
	scene.run_state = "combat"
	scene.show_debug_hud = true
	scene._update_enemy_label()
	check(scene.enemy_label.text.begins_with("Enemies:"), "debug builds show the enemy counter")
	scene.show_debug_hud = false
	scene._update_enemy_label()
	check(scene.enemy_label.text == "", "release builds hide the enemy counter")
	scene.challenge_condition = "no_hit"
	scene._update_enemy_label()
	check(scene.enemy_label.text == "NO HIT!", "release builds still show the challenge rule (%s)" % scene.enemy_label.text)
	scene.challenge_condition = ""
	scene.run_state = "cleared"
	scene._update_enemy_label()
	check(scene.enemy_label.text.begins_with("ROOM CLEAR"), "release builds still show the room clear prompt")
	scene.show_debug_hud = OS.is_debug_build()
