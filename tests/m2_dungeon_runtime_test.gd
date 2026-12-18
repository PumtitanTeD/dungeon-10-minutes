extends SceneTree

var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		_failures.append(message)


func _frames(count: int) -> void:
	for _frame in range(count):
		await physics_frame


func _run() -> void:
	var generator := DungeonGenerator.new()
	var first := generator.generate(24680)
	var repeated := generator.generate(24680)
	var other := generator.generate(97531)
	_check(first == repeated, "same seed reproduces the same dungeon")
	_check(first != other, "varied seed changes room data")
	# v0.7: 12 rooms; room 1 Combat, room 6 Mini Boss, room 12 Final Boss, path-card slots between.
	_check(first.size() == 12, "normal dungeon has 12 rooms")
	var path_slots := 0
	for room in first:
		path_slots += 1 if bool(room.get("path_slot", false)) else 0
	_check(path_slots == 9, "dungeon has 9 path-card rooms")
	var valid_order: bool = first[0].type == DungeonGenerator.ROOM_COMBAT
	valid_order = valid_order and first[5].type == DungeonGenerator.ROOM_MINI_BOSS
	valid_order = valid_order and first[-1].type == DungeonGenerator.ROOM_FINAL_BOSS
	_check(valid_order, "fixed order: Combat first, Mini Boss at room 6, Final Boss last")
	_check(DungeonGenerator.RESERVED_ROOM_TYPES.size() == 4, "future room types are reserved as data only")

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var boss_scene := load("res://scenes/enemies/boss_enemy.tscn") as PackedScene
	_check(main_scene != null and boss_scene != null, "M2 scenes import")
	if main_scene == null or boss_scene == null:
		quit(1)
		return
	var scene := main_scene.instantiate()
	scene.character_select_enabled = false
	root.add_child(scene)
	await _frames(2)
	var player: CharacterBody2D = scene.get_node("Player")
	var portal: ExitPortal = scene.get_node("ExitPortal")
	var panel: Control = scene.get_node("UI/Overlay/DeathPanel")
	player.basic_sword.enabled = false
	_check(scene.run_state in ["spawning", "combat"], "entering a room starts its encounter")
	_check(not portal.unlocked, "exit locks when the room starts")
	_check(scene._spawned_enemies < scene._scheduled_enemies, "regular enemies spawn progressively")

	var scheduled: int = scene._scheduled_enemies
	scene._living_enemies = 0
	scene._check_room_clear()
	_check(scene.run_state != "cleared", "room cannot clear before every scheduled spawn")
	var spawn_points_valid := true
	# v0.7 Phase B: spawn points come from every layout grid and variant.
	for definition: RoomLayoutDefinition in GameData.LAYOUTS:
		for variant in range(definition.variants.size()):
			var layout := RoomLayout.from_definition(definition, variant)
			for point in layout.spawn_points():
				spawn_points_valid = spawn_points_valid and point.x >= 96.0 and point.x <= 864.0
				spawn_points_valid = spawn_points_valid and point.y >= 66.0 and point.y <= 474.0
				spawn_points_valid = spawn_points_valid and point.distance_to(layout.player_spawn()) >= 120.0
	_check(spawn_points_valid and scheduled >= 3, "spawn positions are in bounds and away from player")

	player.health.post_hit_invincibility = 0.0
	player.take_damage(17.0)
	var preserved_hp: float = player.health.current_health
	scene.debug_defeat_room_enemies()
	# v0.7: the exit opens only after a path card is picked.
	_check(scene.run_state == "cleared" and not portal.unlocked, "clearing the room waits for a path card before opening the exit")
	scene.m3_interface._select_path(0)
	_check(portal.unlocked, "picking a path card unlocks the exit")
	var old_room: int = scene.current_room_index
	await _frames(1)
	player.position = portal.position
	await _frames(3)
	_check(scene.current_room_index == old_room + 1, "physics overlap advances through the exit")
	scene.debug_enter_exit()
	# v0.8.1: the physical exit fades to black (0.25 s) before the next room is built.
	var fade_deadline := Time.get_ticks_msec() + 2000
	while scene.run_state == "transition" and Time.get_ticks_msec() < fade_deadline:
		await _frames(1)
	_check(scene.current_room_index == old_room + 1, "physical exit advances once and rejects duplicate transition")
	_check(is_equal_approx(player.health.current_health, preserved_hp), "player HP persists between rooms")
	_check(ActorFeet.ground(player).is_equal_approx(scene.arena.player_spawn()), "room transition uses the layout's player spawn")

	# Validate distinct boss setup and the final boss phase threshold.
	scene.current_room_index = 5
	scene._enter_current_room()
	await process_frame
	await _frames(5)
	# v0.8.2b: every spawn (bosses too) shows a 0.5 s ground marker first.
	await create_timer(GameData.feedback().spawn_marker_time + 0.2, true, false, true).timeout
	var mini: BossEnemy = null
	for candidate in get_nodes_in_group("bosses"):
		if candidate is BossEnemy and candidate.boss_kind == "mini" and not candidate.is_queued_for_deletion():
			mini = candidate
			break
	_check(mini != null and mini.boss_kind == "mini" and is_equal_approx(mini.health.max_health, GameData.boss_skills().value(mini.boss_id + ".hp") * mini.hp_mult), "mini boss has distinct tuning (boss.<id>.hp, v0.8.3)")
	scene.debug_defeat_room_enemies()
	scene.m3_interface.force_close()
	scene.current_room_index = scene.dungeon.size() - 1
	scene._enter_current_room()
	await process_frame
	await _frames(5)
	await create_timer(GameData.feedback().spawn_marker_time + 0.2, true, false, true).timeout
	var final_boss: BossEnemy = null
	for candidate in get_nodes_in_group("bosses"):
		if candidate is BossEnemy and candidate.boss_kind == "final" and not candidate.is_queued_for_deletion():
			final_boss = candidate
			break
	_check(final_boss != null and final_boss.boss_kind == "final" and is_equal_approx(final_boss.health.max_health, GameData.boss_skills().value(final_boss.boss_id + ".hp") * final_boss.hp_mult), "final boss has distinct tuning (boss.<id>.hp, v0.8.3)")
	if final_boss != null:
		final_boss.health.post_hit_invincibility = 0.0
		final_boss.take_damage(final_boss.health.max_health * 0.45)
		_check(final_boss.phase == 2, "final boss enters phase two at its HP threshold")
		# v0.8.3: four skills in phase 2, never the same one twice in a row.
		final_boss.last_skill = final_boss.pick_skill()
		var second_pick := final_boss.pick_skill()
		_check(final_boss.usable_skills().size() == 4 and second_pick != final_boss.last_skill, "phase-two boss picks between its skills without repeating")
	scene.debug_defeat_room_enemies()
	_check(scene.run_state == "victory" and panel.visible, "final boss defeat triggers Victory results")

	var victorious_runs := 0
	for seed in range(1001, 1011):
		scene.start_new_run(seed)
		var expected_rooms: int = scene.dungeon.size()
		for room_index in range(expected_rooms):
			scene.debug_defeat_room_enemies()
			if room_index < expected_rooms - 1:
				scene.debug_enter_exit()
				await _frames(1)
		if scene.run_state == "victory" and scene.current_room_index == expected_rooms - 1:
			victorious_runs += 1
	_check(victorious_runs == 10, "10 seeded complete runs finish without softlock")

	scene.start_new_run(3333)
	scene.kills = 4
	scene.elapsed_time = 12.0
	player.health.post_hit_invincibility = 0.0
	player.take_damage(500.0)
	_check(scene.run_state == "defeat" and panel.visible, "player death triggers Defeat results")
	var defeated_seed: int = scene.run_seed
	scene.reset_combat()
	await _frames(1)
	_check(scene.run_state in ["spawning", "combat"] and not panel.visible, "retry starts a playable new run")
	_check(scene.run_seed != defeated_seed and scene.current_room_index == 0, "new run uses a fresh seed and resets room progress")
	_check(scene.kills == 0 and scene.elapsed_time < 1.0 and player.health.current_health == player.health.max_health, "new run resets run stats and player health")

	scene.set_combat_enabled(false)
	scene.queue_free()
	await process_frame
	print("RESULT: ", _checks - _failures.size(), " passed, ", _failures.size(), " failed")
	quit(0 if _failures.is_empty() else 1)
