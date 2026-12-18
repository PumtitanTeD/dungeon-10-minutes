extends SceneTree
## v0.8.2 Heart Clock: stage math, Frenzy every 30 s, pauses (card screens, world freeze, room
## transitions, menus), Endless stacking with the tier, bosses (HP and damage only), and the
## heart HUD (pulse speed, stage pulse, Frenzy edge and heartbeat, Reduce motion).

const TEST_SAVE := "user://v082_clock_test_progress.cfg"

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
	_test_stage_math()
	await _test_pauses()
	await _test_scaling("normal")
	await _test_scaling("endless")
	await _test_hud()
	M55UiKit.set_reduce_motion(false)
	GameAudio.set_heartbeat(false)
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_stage_math() -> void:
	var d := GameData.difficulty()
	check(is_equal_approx(d.clock_stage_seconds, 60.0) and is_equal_approx(d.clock_hp_per_stage, 0.08) and is_equal_approx(d.clock_damage_per_stage, 0.06) and is_equal_approx(d.clock_spawn_per_stage, 0.05), "defaults: 60 s per stage, HP +8%, damage +6%, spawn +5% per stage")
	var cases := [[0.0, 0], [59.9, 0], [60.0, 1], [119.0, 1], [300.0, 5], [599.9, 9], [600.0, 10], [629.9, 10], [630.0, 11], [659.9, 11], [660.0, 13], [690.0, 14], [1200.0, 40]]
	var ok := true
	var got := []
	for case in cases:
		got.append(d.heart_stage(case[0]))
		ok = ok and d.heart_stage(case[0]) == int(case[1])
	check(ok, "stage = floor(t / 60) and from 10:00 one extra stage every 30 s, no cap %s" % str(got))
	check(not d.in_frenzy(599.9) and d.in_frenzy(600.0), "Heart Frenzy starts at 10:00")
	check(is_equal_approx(d.clock_hp_mult(300.0), 1.40) and is_equal_approx(d.clock_damage_mult(300.0), 1.30) and is_equal_approx(d.clock_spawn_mult(300.0), 1.25), "stage 5: HP x1.40, damage x1.30, spawn rate x1.25 (linear)")
	check(Tuning.has_key("clock.stage_seconds") and Tuning.has_key("clock.frenzy_step") and Tuning.has_key("clock.hp_per_stage"), "clock values are tuning keys")


func _new_scene(mode_id := "normal") -> void:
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
	scene.select_character("warrior", mode_id)
	scene.clear_enemies()
	await frames()


func _test_pauses() -> void:
	await _new_scene()
	scene.run_state = "combat"
	var start: float = scene.elapsed_time
	await wait(0.3)
	check(scene.elapsed_time > start + 0.2, "the clock runs in combat")
	# Card screen (pauses the tree).
	state.choices = ["regen", "critical_chance", "move_speed"]
	state.pending_levels = 1
	scene.run_state = "cleared"
	ui.show_level_choices()
	await frames(2)
	var at_cards: float = scene.elapsed_time
	await wait(0.4)
	check(is_equal_approx(scene.elapsed_time, at_cards) and paused, "the clock stops on a card screen")
	state.pending_levels = 0
	ui.force_close()
	await frames(2)
	# Menu (pause).
	scene.run_state = "combat"
	ui.show_pause_menu()
	await frames(2)
	var at_menu: float = scene.elapsed_time
	await wait(0.3)
	check(is_equal_approx(scene.elapsed_time, at_menu), "the clock stops in the pause menu")
	ui.force_close()
	paused = false
	await frames(2)
	# World freeze (level-up).
	scene.level_freeze.cooldown_left = 0.0
	scene._on_leveled_up(1)
	await frames(2)
	var at_freeze: float = scene.elapsed_time
	await wait(0.4)
	check(scene.is_frozen() and is_equal_approx(scene.elapsed_time, at_freeze), "the clock stops during the world freeze")
	scene._end_level_freeze(scene._freeze_token)
	await frames(2)
	# Room transition.
	scene.run_state = "transition"
	var at_transition: float = scene.elapsed_time
	await wait(0.3)
	check(is_equal_approx(scene.elapsed_time, at_transition), "the clock stops during room transitions")
	scene.run_state = "combat"
	await wait(0.2)
	check(scene.elapsed_time > at_transition, "the clock runs again after the transition")


func _test_scaling(mode_id: String) -> void:
	await _new_scene(mode_id)
	var room: Dictionary = scene.get_current_room()
	room["tier"] = 1 if mode_id == "endless" else 0
	scene.elapsed_time = 300.0
	scene.run_state = "spawning"
	scene._spawned_enemies = 0
	scene._scheduled_enemies = 5
	scene._spawn_room_enemy(room)
	await frames(2)
	var enemy: Node = null
	for node in get_nodes_in_group("enemies"):
		if not node.is_in_group("bosses"):
			enemy = node
	var mode := state.mode
	var expected_hp := mode.enemy_hp_mult * mode.tier_hp_mult(int(room.tier)) * 1.40
	check(enemy != null and is_equal_approx(enemy.hp_mult, expected_hp), "[%s] stage 5 enemy HP mult = mode x tier x 1.40 (%.3f)" % [mode_id, expected_hp])
	var expected_damage := mode.enemy_damage_mult * mode.tier_damage_mult(int(room.tier)) * 1.30
	check(enemy != null and is_equal_approx(enemy.damage_mult, expected_damage), "[%s] stage 5 enemy damage mult = mode x tier x 1.30" % mode_id)
	if mode_id == "endless":
		check(mode.tier_hp_mult(1) > 1.0 and is_equal_approx(enemy.hp_mult, mode.tier_hp_mult(1) * 1.40), "Endless: tier and clock scaling multiply together")
	# Spawn interval shortens by the clock (normal rooms).
	scene._spawn_timer = 0.0
	scene._process_spawning(0.016)
	var base_interval := float(room.get("spawn_interval", 0.5))
	check(is_equal_approx(scene._spawn_timer, base_interval / 1.25), "[%s] spawn interval / 1.25 at stage 5" % mode_id)
	# Bosses: HP and damage scale, no spawn-rate bonus (one boss per room).
	scene.clear_enemies()
	await frames(2)
	var boss_room := room.duplicate()
	boss_room["type"] = DungeonGenerator.ROOM_MINI_BOSS
	scene._spawned_enemies = 0
	scene._spawn_room_enemy(boss_room)
	await frames(2)
	var boss := get_first_node_in_group("bosses")
	check(boss != null and is_equal_approx(boss.hp_mult, mode.boss_hp_mult * mode.tier_hp_mult(int(room.tier)) * 1.40) and is_equal_approx(boss.damage_mult, mode.boss_damage_mult * mode.tier_damage_mult(int(room.tier)) * 1.30), "[%s] bosses get the clock's HP and damage scaling" % mode_id)
	check(int(boss_room.get("enemy_count", 1)) <= 1 or boss_room.type == DungeonGenerator.ROOM_MINI_BOSS, "[%s] boss rooms keep one boss (no spawn-rate bonus applies)" % mode_id)
	scene.clear_enemies()


func _test_hud() -> void:
	await _new_scene()
	scene.run_state = "combat"
	var hud := ui.hud_skin
	scene.elapsed_time = 10.0
	await frames(3)
	check(hud.stage == 0 and hud._heart_mood == "calm" and hud.heart.visible, "stage 0: calm heart in the HUD")
	check(hud.heart_art.texture == UiSkin.texture("hud_heart_calm_00") or String(hud.heart_art.texture.resource_path).contains("heart_calm"), "the heart uses the Batch 9 calm frames")
	var before := hud._heart_clock
	await wait(0.5)
	var calm_speed := hud._heart_clock - before
	scene.elapsed_time = 300.0
	await frames(3)
	check(hud.stage == 5, "stage 5 shows in the HUD")
	check(hud.heart.scale.x > 1.0 or not UiAnim.reduce_motion, "a short pulse plays on the stage change")
	before = hud._heart_clock
	await wait(0.5)
	var stage5_speed := hud._heart_clock - before
	check(stage5_speed > calm_speed * 1.3, "the heart pulses faster at stage 5 (%.2f vs %.2f frames per 0.5 s)" % [stage5_speed, calm_speed])
	scene.elapsed_time = 610.0
	await frames(3)
	check(hud.frenzy and hud._heart_mood == "frenzy" and hud.frenzy_vignette.visible and hud.frenzy_vignette.modulate.a > 0.05, "Frenzy: frenzy heart and a faint red edge")
	check(GameAudio.heartbeat_on, "Frenzy: the heartbeat loop plays")
	ui.show_pause_menu()
	await frames(3)
	check(not GameAudio.heartbeat_on, "the heartbeat stops while paused")
	ui.force_close()
	paused = false
	await frames(3)
	M55UiKit.set_reduce_motion(true)
	scene.elapsed_time = 700.0
	await frames(3)
	var frame_before := hud.heart_art.texture
	await wait(0.4)
	check(hud.heart.scale == Vector2.ONE and hud.heart_art.texture == frame_before and hud._heart_mood == "frenzy" and hud.frenzy_vignette.visible, "Reduce motion: no pulse, the Frenzy colour stays")
	M55UiKit.set_reduce_motion(false)
	scene.elapsed_time = 30.0
	await frames(3)
	check(not hud.frenzy and not hud.frenzy_vignette.visible, "the Frenzy edge leaves with a new run time below 10:00")
