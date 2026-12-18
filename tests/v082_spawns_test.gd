extends SceneTree
## v0.8.2 enemy count x4 and density: count and alive-at-once per room type and mode, the
## alive cap (40, Endless +1 per tier up to 50), room EXP and gold within +-10% of 0.8.1,
## item drops unchanged by the enemy count, the flow field (every reachable cell leads to the
## player, rebuilds on a move, no stuck enemy in 500 seeded rooms), live enemies reaching the
## player, soft separation and pooling.

const TEST_SAVE := "user://v082_spawns_test_progress.cfg"

var failures: Array[String] = []
var checks := 0
var scene: Node2D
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


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	Tuning.load_from(Tuning.CSV_PATH)
	_test_room_counts()
	_test_rewards()
	_test_item_drops()
	_test_flow_field()
	await _test_live_room()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


## Builds the same room with the multipliers at 1 (0.8.1) and at their defaults.
func _rooms(mode_id: String, room_type: String, index: int) -> Array:
	var d := GameData.difficulty()
	var generator := DungeonGenerator.new(GameData.mode(mode_id))
	var fb := GameData.feedback()
	var saved := [d.spawn_count_mult, d.spawn_alive_mult, d.spawn_alive_cap, d.spawn_endless_cap_max, fb.spawn_count_mult_combat, fb.spawn_alive_mult_combat]
	d.spawn_count_mult = 1.0
	d.spawn_alive_mult = 1.0
	fb.spawn_count_mult_combat = 1.0
	fb.spawn_alive_mult_combat = 1.0
	d.spawn_alive_cap = 1000
	d.spawn_endless_cap_max = 1000
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var old := generator.build_room(index, room_type, 5, 0, rng)
	d.spawn_count_mult = saved[0]
	d.spawn_alive_mult = saved[1]
	d.spawn_alive_cap = saved[2]
	d.spawn_endless_cap_max = saved[3]
	fb.spawn_count_mult_combat = saved[4]
	fb.spawn_alive_mult_combat = saved[5]
	rng.seed = 11
	var new := generator.build_room(index, room_type, 5, 0, rng)
	return [old, new]


func _test_room_counts() -> void:
	var d := GameData.difficulty()
	check(is_equal_approx(d.spawn_count_mult, 4.0) and is_equal_approx(d.spawn_alive_mult, 4.0) and d.spawn_alive_cap == 40 and is_equal_approx(d.spawn_reward_div, 4.0), "defaults: count x4, alive x4, cap 40, reward / 4")
	var count_ok := true
	var alive_ok := true
	var details: Array[String] = []
	for mode_id in ["normal", "hardcore", "endless"]:
		for room_type in ["combat", "challenge", "elite", "treasure"]:
			for index in [0, 4, 9]:
				var pair := _rooms(mode_id, room_type, index)
				var old: Dictionary = pair[0]
				var new: Dictionary = pair[1]
				# v0.8.2b (C1): combat, challenge and treasure rooms x2.5; elite rooms keep x4.
				var mult := d.spawn_count_mult if room_type == "elite" else GameData.feedback().spawn_count_mult_combat
				var alive_mult := d.spawn_alive_mult if room_type == "elite" else GameData.feedback().spawn_alive_mult_combat
				count_ok = count_ok and int(new.enemy_count) == maxi(1, roundi(int(old.enemy_count) * mult))
				var cap := d.alive_cap(int(new.tier))
				var expected_alive := mini(int(new.enemy_count), cap) if room_type == "elite" else mini(maxi(1, roundi(int(old.max_active) * alive_mult)), cap)
				alive_ok = alive_ok and int(new.max_active) == expected_alive and int(new.max_active) <= 40 + int(new.tier)
				if index == 9 and room_type == "combat":
					details.append("%s %d->%d alive %d->%d" % [mode_id, old.enemy_count, new.enemy_count, old.max_active, new.max_active])
	check(count_ok, "combat/challenge/treasure rooms have x2.5 the enemies, elite rooms x4, in all modes")
	check(alive_ok, "alive at once is the old ramp x2.5 (2->4 becomes 5->10; elite: all), capped at 40 %s" % str(details))
	var first := _rooms("normal", "combat", 0)
	var highest := 0
	for index in range(12):
		highest = maxi(highest, int(_rooms("normal", "combat", index)[1].max_active))
	check(int(first[1].max_active) == 5 and highest == 10, "Normal alive ramp: 5 in room 1 up to 10 (was 2 up to 4; x2.5 in v0.8.2b)")
	check(is_equal_approx(float(first[0].spawn_interval), float(first[1].spawn_interval)), "the spawn interval is unchanged")
	var boss := _rooms("normal", "mini_boss", 5)
	check(int(boss[1].enemy_count) == 1 and int(boss[1].max_active) == 1, "boss rooms keep one boss")
	check(d.alive_cap(0) == 40 and d.alive_cap(3) == 43 and d.alive_cap(10) == 50 and d.alive_cap(30) == 50, "Endless alive cap: 40 + 1 per tier, max 50")
	var shop := _rooms("normal", "shop", 3)
	check(int(shop[1].enemy_count) == 0, "rooms without a fight stay empty")


func _test_rewards() -> void:
	var run := M3RunState.new()
	run.reset_run(3)
	var old_exp := 0
	var old_gold := 0
	var ok := true
	var worst := 0.0
	for enemies_081 in [3, 5, 8, 12]:
		run.reset_run(3)
		var exp_before := run.exp + _total_exp(run)
		var gold_before := run.gold
		for _kill in range(enemies_081 * 4):
			run.reward_kill()
		var exp_gained := _total_exp(run) + run.exp - exp_before
		var gold_gained := run.gold - gold_before
		old_exp = enemies_081 * run.enemy_exp
		old_gold = enemies_081 * run.enemy_gold
		var exp_error := absf(exp_gained - old_exp) / float(old_exp)
		var gold_error := absf(gold_gained - old_gold) / float(old_gold)
		worst = maxf(worst, maxf(exp_error, gold_error))
		ok = ok and exp_error <= 0.10 and gold_error <= 0.10
	check(ok, "4x enemies give the same room EXP and gold as 0.8.1 within 10%% (worst %.1f%%)" % (worst * 100.0))
	run.free()


func _total_exp(run: M3RunState) -> int:
	var total := 0
	for level in range(1, run.level):
		total += M3RunState.exp_needed(level)
	return total


func _test_item_drops() -> void:
	var run := M3RunState.new()
	run.reset_run(9)
	for room_type in ["combat", "elite"]:
		var counts := []
		for enemy_count in [3, 12, 40]:
			run.reset_run(9)
			run.complete_room({"type": room_type, "enemy_count": enemy_count}, true)
			counts.append(run.reward_choices.size() if not run.pending_reward.is_empty() else 0)
		check(counts[0] == counts[1] and counts[1] == counts[2], "%s room item drops do not change with the enemy count %s" % [room_type, str(counts)])
	run.free()


func _test_flow_field() -> void:
	var layouts := ["open", "pillars", "ring", "cross", "corners", "l_shape", "plus", "circle", "pit"]
	var all_ok := true
	var rebuild_ok := true
	var stuck := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var rooms := 0
	for layout_id in layouts:
		var definition := GameData.layout(layout_id)
		if definition == null:
			continue
		var layout := RoomLayout.from_definition(definition, 0)
		var field := FlowField.new()
		field.layout = layout
		var walkable: Array[Vector2i] = []
		for y in range(RoomLayout.ROWS):
			for x in range(RoomLayout.COLUMNS):
				if layout.is_walkable(Vector2i(x, y)):
					walkable.append(Vector2i(x, y))
		var target := walkable[walkable.size() / 2]
		field.build(target)
		# Every reachable cell points one step closer to the player.
		for cell in walkable:
			var value := field.distance[cell.y * RoomLayout.COLUMNS + cell.x]
			if value <= 0:
				continue
			var next: Vector2i = cell + field.next_step[cell.y * RoomLayout.COLUMNS + cell.x]
			all_ok = all_ok and field.distance[next.y * RoomLayout.COLUMNS + next.x] == value - 1
		var builds := field.builds
		# v0.8.3b: a rebuild may spread over a few frames (time budget); call until it is swapped in.
		for _frame in range(20):
			field.update(RoomLayout.cell_center(walkable[0]))
			if field.target_cell == walkable[0]:
				break
		rebuild_ok = rebuild_ok and field.builds == builds + 1 and field.target_cell == walkable[0]
		# 500 seeded rooms over the layouts: an enemy at a random spawn reaches the player.
		for _room in range(56):
			rooms += 1
			var player_cell := walkable[rng.randi_range(0, walkable.size() - 1)]
			var start := walkable[rng.randi_range(0, walkable.size() - 1)]
			field.build(player_cell)
			var cell := start
			var steps := 0
			while field.distance[cell.y * RoomLayout.COLUMNS + cell.x] > 0 and steps < 400:
				cell += field.next_step[cell.y * RoomLayout.COLUMNS + cell.x]
				steps += 1
			if field.distance[start.y * RoomLayout.COLUMNS + start.x] != FlowField.UNREACHED and cell != player_cell:
				stuck += 1
	check(all_ok, "flow field: every reachable cell points one step closer to the player (9 layouts)")
	check(rebuild_ok, "flow field: it rebuilds when the player moves to another cell")
	check(rooms >= 500 and stuck == 0, "flow field: no enemy gets stuck in %d seeded rooms (stuck %d)" % [rooms, stuck])


func _test_live_room() -> void:
	paused = false
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	state = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	scene.arena.apply_room("pillars", "stone_ruins", 0)
	await physics(2)
	scene.player.position = Vector2(480, 270)
	scene.player.set_physics_process(false)
	scene.player.health.max_health = 1e9
	scene.player.health.reset_health()
	# Movement only: no kill EXP, so a level-up freeze never stops the enemies mid-test.
	scene.progression.enemy_exp = 0
	scene.run_state = "combat"
	var room: Dictionary = scene.get_current_room()
	room["enemy_count"] = 60
	room["max_active"] = 40
	room["spawn_interval"] = 0.0
	scene._scheduled_enemies = 60
	scene._spawned_enemies = 0
	var enemies: Array = []
	for _i in range(40):
		scene._spawn_room_enemy(room)
	await physics(2)
	for node in get_nodes_in_group("enemies"):
		enemies.append(node)
		node.position = Vector2(120 + (enemies.size() * 97) % 720, 80 + (enemies.size() * 53) % 380)
	var start_distance := 0.0
	for enemy in enemies:
		start_distance += enemy.global_position.distance_to(scene.player.global_position)
	await physics(180)
	var end_distance := 0.0
	var close := 0
	for enemy in enemies:
		var gap: float = enemy.global_position.distance_to(scene.player.global_position)
		end_distance += gap
		if gap < 160.0:
			close += 1
	check(end_distance < start_distance * 0.6 and close >= 30, "40 live enemies close in on the player around pillars (%d within 160 px)" % close)
	check(scene.director.flow.builds > 0, "live enemies steer with the shared flow field")
	var overlapping := 0
	for a in range(enemies.size()):
		for b in range(a + 1, enemies.size()):
			if enemies[a].global_position.distance_to(enemies[b].global_position) < 4.0:
				overlapping += 1
	check(overlapping <= 4, "soft separation keeps enemies apart (%d pairs on top of each other)" % overlapping)
	check(scene._living_enemies <= 40 or get_nodes_in_group("enemies").size() <= 40, "no more than 40 enemies alive")
	# Pooling: killed enemies come back from the pool.
	var reused_before := NodePool.reused
	for enemy in enemies.slice(0, 10):
		enemy.take_damage(1e9)
	await create_timer(0.8).timeout
	check(NodePool.size("enemy") >= 10, "dead enemies wait in the pool (%d)" % NodePool.size("enemy"))
	for _i in range(5):
		scene._spawn_room_enemy(room)
	await physics(2)
	check(NodePool.reused >= reused_before + 5, "new spawns reuse pooled enemies")
	var reused_ok := true
	for node in get_nodes_in_group("enemies"):
		if not node.is_dead() and (node.health.current_health <= 0.0 or node.collision_shape.disabled):
			reused_ok = false
	check(reused_ok, "reused enemies come back with full health and collisions on")
	scene.queue_free()
	await frames(2)
	check(NodePool.size("enemy") == 0, "the pool is freed with the run scene")
