extends SceneTree
## v0.7 Phase B: room layout grids, pits, A* pathfinding, boss charges, discard confirm,
## test-save isolation.

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var _real_save_before := {}


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func physics_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _run() -> void:
	_real_save_before = _file_info(MetaProgress.DEFAULT_PATH)
	_test_layout_rules()
	_test_collision_rects()
	_test_layout_choice()
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	scene.selected_character = "warrior"
	scene.start_new_run(9100)
	await _test_room_entry()
	await _test_pits()
	await _test_pathing()
	await _test_repath_throttle()
	await _test_boss_charge()
	await _test_discard_confirm()
	await _test_save_isolation()
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MetaProgress.TEST_PATH))
	check(not FileAccess.file_exists(MetaProgress.TEST_PATH), "test save is cleaned up after the suite")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


# --- Layout data ---------------------------------------------------------------------

func _covered(layout: RoomLayout, cell: Vector2i) -> bool:
	for x0 in range(cell.x - 2, cell.x + 1):
		for y0 in range(cell.y - 2, cell.y + 1):
			var all_open := true
			for y in range(y0, y0 + 3):
				for x in range(x0, x0 + 3):
					all_open = all_open and layout.is_walkable(Vector2i(x, y))
			if all_open:
				return true
	return false


func _test_layout_rules() -> void:
	var ids := GameData.layout_ids()
	for required in ["open", "cross", "corners", "circle", "l_shape", "plus", "pillars", "pit", "ring"]:
		check(ids.has(required), "layout %s exists as data" % required)
	for definition: RoomLayoutDefinition in GameData.LAYOUTS:
		for variant in range(definition.variants.size()):
			var name := "%s/%d" % [definition.id, variant]
			var grid := definition.grid(variant)
			var shape_ok := grid.size() == RoomLayout.ROWS
			for row in grid:
				shape_ok = shape_ok and row.length() == RoomLayout.COLUMNS
			var layout := RoomLayout.from_definition(definition, variant)
			var p_cells := layout.find_cells("P")
			var e_cells := layout.find_cells("E")
			check(shape_ok and p_cells.size() == 1 and e_cells.size() == 1, "%s is 25x14 with one P and one E" % name)
			# Flood fill from P; pits count as blocked.
			var seen := {p_cells[0]: true}
			var queue: Array[Vector2i] = [p_cells[0]]
			while not queue.is_empty():
				var cell: Vector2i = queue.pop_back()
				for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next: Vector2i = cell + step
					if not seen.has(next) and layout.is_walkable(next):
						seen[next] = true
						queue.append(next)
			var walkable := 0
			var narrow := 0
			for row in range(RoomLayout.ROWS):
				for column in range(RoomLayout.COLUMNS):
					var cell := Vector2i(column, row)
					if layout.is_walkable(cell):
						walkable += 1
						if not _covered(layout, cell):
							narrow += 1
			check(seen.size() == walkable and seen.has(e_cells[0]), "%s: every floor cell and E reachable from P" % name)
			check(narrow == 0, "%s: no corridor narrower than 3 cells" % name)
			var far := 0
			for point in layout.spawn_points():
				if point.distance_to(layout.player_spawn()) >= 160.0:
					far += 1
			check(far >= 4, "%s: at least 4 enemy spawns 160 px from P (%d)" % [name, far])
	var pit_layout := RoomLayout.from_definition(GameData.layout("pit"), 0)
	check(not pit_layout.find_cells("o").is_empty(), "pit layout has pit cells")
	check(GameData.layout("open").variants.size() == 3 and GameData.layout("cross").variants.size() == 3 and GameData.layout("corners").variants.size() == 3, "open, cross and corners keep their 3 visual variants")


func _test_collision_rects() -> void:
	var all_match := true
	var merged := true
	for definition: RoomLayoutDefinition in GameData.LAYOUTS:
		for variant in range(definition.variants.size()):
			var layout := RoomLayout.from_definition(definition, variant)
			for marker in ["#", "o"]:
				var covered := {}
				var overlap := false
				var rects := layout.merged_rects(marker)
				for rect in rects:
					for y in range(rect.position.y, rect.end.y):
						for x in range(rect.position.x, rect.end.x):
							overlap = overlap or covered.has(Vector2i(x, y))
							covered[Vector2i(x, y)] = true
				var expected := layout.find_cells(marker)
				var same := covered.size() == expected.size() and not overlap
				for cell in expected:
					same = same and covered.has(cell)
				all_match = all_match and same
				merged = merged and (expected.is_empty() or rects.size() < expected.size() or expected.size() == 1)
	check(all_match, "merged collision rectangles cover exactly the wall and pit cells, no overlap")
	check(merged, "cells are merged into fewer rectangles than cells")


func _test_layout_choice() -> void:
	var generator := DungeonGenerator.new()
	var config := GameData.run_config()
	var rules_ok := true
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for room_type in DungeonGenerator.PATH_ROOM_TYPES + DungeonGenerator.BOSS_ROOM_TYPES:
		var allowed := generator.allowed_layouts(room_type)
		for _i in range(60):
			var room := generator.build_room(3, room_type, 42, 0, rng, "")
			# v0.8.4: boss rooms use their theme's arena (docs/v083-map-spec.md D).
			var expected_ok := String(room.template) == GameData.arena_id(String(room.theme)) if room_type in DungeonGenerator.BOSS_ROOM_TYPES else allowed.has(String(room.template))
			rules_ok = rules_ok and expected_ok
	check(rules_ok, "every room type only uses its allowed layouts (bosses: their theme arena)")
	check(generator.allowed_layouts("mini_boss") == generator.allowed_layouts("final_boss") and ",".join(generator.allowed_layouts("final_boss")) == "open,circle,pillars", "bosses use open, circle or pillars")
	check(",".join(generator.allowed_layouts("shop")) == "open,circle" and ",".join(generator.allowed_layouts("rest")) == "open,circle" and ",".join(generator.allowed_layouts("event")) == "open,circle", "Shop, Rest and Event use open or circle")
	# v0.8.4: 9 + 6 new layouts (each new one favours two themes).
	check(generator.allowed_layouts("combat").size() == 15 and generator.allowed_layouts("elite").size() == 15, "Combat/Elite/Challenge/Treasure may use any layout")
	check(config.layout_rules.has("mini_boss"), "layout rules live in run_config data")
	var no_repeat := true
	var used := {}
	for seed_value in range(200):
		var rooms := generator.generate(seed_value)
		for index in range(1, rooms.size()):
			no_repeat = no_repeat and rooms[index].template != rooms[index - 1].template
		for room in rooms:
			used[room.template] = true
	check(no_repeat, "no layout repeats in two rooms in a row (generated route)")
	check(used.size() == 15 + GameData.ARENAS.size(), "all 15 layouts and 4 boss arenas appear across seeds (%d)" % used.size())


# --- Scene checks --------------------------------------------------------------------------

func _enter_layout(layout_id: String, variant := 0) -> void:
	scene.m3_interface.force_close()
	scene.clear_enemies()
	scene.clear_effects()
	scene.dungeon[scene.current_room_index]["template"] = layout_id
	scene.dungeon[scene.current_room_index]["visual_variant"] = variant
	scene.dungeon[scene.current_room_index]["enemy_count"] = 0
	scene._enter_current_room()
	scene.player.health.post_hit_invincibility = 0.0
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false
	await physics_frames(3)


func spawn_enemy(position: Vector2, speed := 180.0) -> Node2D:
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.visual_type = "stone_golem"
	enemy.move_speed = speed
	enemy.attack_damage = 0.0
	enemy.detection_range = 3000.0
	enemy.position = position
	scene.add_child(enemy)
	return enemy


func _test_room_entry() -> void:
	await _enter_layout("l_shape")
	var layout: RoomLayout = scene.arena.layout
	check(scene.arena.template_id == "l_shape" and (scene.player.position + scene.player.foot_offset).is_equal_approx(layout.player_spawn()), "entering a room places the player on P")
	check(scene.exit_portal.position.is_equal_approx(layout.exit_position()), "the exit portal sits on E")
	check(scene.arena.get_node("InsetCollisions").get_child_count() == layout.merged_rects("#").size(), "arena builds one body per merged wall rectangle")


func _test_pits() -> void:
	await _enter_layout("pit")
	var layout: RoomLayout = scene.arena.layout
	var pit_left := RoomLayout.ORIGIN.x + 9 * RoomLayout.CELL
	var row_y := RoomLayout.cell_center(Vector2i(1, 6)).y
	check(scene.arena.get_node("PitCollisions").get_child_count() == layout.merged_rects("o").size() and scene.arena.get_node("PitCollisions").get_child(0).collision_layer == RoomLayout.PIT_LAYER, "pits are on their own collision layer")
	# Player walking into the pit stops at its edge.
	scene.player.global_position = Vector2(pit_left - 60.0, row_y)
	await physics_frames(2)
	for _i in range(40):
		scene.player.move_and_collide(Vector2(6, 0))
	check(scene.player.global_position.x < pit_left, "pit blocks the player (x %.0f < %.0f)" % [scene.player.global_position.x, pit_left])
	# Enemies stop at the pit too.
	var walker := spawn_enemy(Vector2(pit_left - 60.0, RoomLayout.cell_center(Vector2i(1, 12)).y))
	await physics_frames(2)
	for _i in range(40):
		walker.move_and_collide(Vector2(6, 0))
	check(walker.global_position.x < pit_left, "pit blocks enemies")
	walker.queue_free()
	# Projectiles: arrow and spell rays ignore the pit layer.
	var ray := PhysicsRayQueryParameters2D.create(Vector2(pit_left - 40.0, row_y), Vector2(pit_left + 7 * 32 + 40.0, row_y), 5)
	ray.exclude = [scene.player.get_rid()]
	check(scene.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "arrow ray (walls + hurtboxes) passes over the pit")
	scene.player.global_position = Vector2(pit_left - 40.0, row_y)
	var target := spawn_enemy(Vector2(pit_left + 7 * 32 + 60.0, row_y), 0.0)
	target.health.max_health = 500.0
	target.health.reset_health()
	await physics_frames(3)
	var bow := BowWeapon.new()
	scene.player.add_child(bow)
	bow.damage = 10.0
	bow.attack_range = 400.0
	bow.enabled = false
	bow.attack(Vector2.RIGHT)
	await create_timer(0.8).timeout
	check(target.health.current_health < 500.0, "a real arrow flies over the pit and hits the enemy on the far side")
	bow.queue_free()
	target.queue_free()


func _test_pathing() -> void:
	await _enter_layout("ring")
	var player_pos: Vector2 = scene.arena.player_spawn()
	scene.player.global_position = player_pos
	# Enemy on the far side of the solid centre block: no line of sight at the start.
	var enemy := spawn_enemy(RoomLayout.cell_center(Vector2i(20, 6)))
	await physics_frames(2)
	check(not enemy.navigator.has_line_of_sight(enemy, scene.player), "the ring's centre block hides the player")
	var reached := false
	var elapsed := 0.0
	while elapsed < 9.0:
		await physics_frame
		elapsed += 1.0 / Engine.physics_ticks_per_second
		if enemy.global_position.distance_to(scene.player.global_position) <= enemy.attack_range + 12.0:
			reached = true
			break
	check(reached, "enemy behind a wall reaches the player round the wall (%.1f s)" % elapsed)
	# v0.8.2: enemies in a run steer by the one shared flow field (EnemyDirector), not per-enemy A*.
	check(scene.director.flow.builds > 0 and enemy.navigator.repath_count == 0, "the enemy used the shared flow field (no per-enemy A*)")
	var path: PackedVector2Array = scene.arena.find_path(RoomLayout.cell_center(Vector2i(20, 6)), player_pos)
	var path_clear := path.size() > 2
	for point in path:
		path_clear = path_clear and scene.arena.layout.is_walkable(RoomLayout.world_to_cell(point))
	check(path_clear, "A* path only uses walkable cells")
	var pit_path: PackedVector2Array = RoomLayout.from_definition(GameData.layout("pit"), 0).find_path(RoomLayout.cell_center(Vector2i(4, 1)), RoomLayout.cell_center(Vector2i(20, 1)))
	var uses_bridge := false
	for point in pit_path:
		var cell := RoomLayout.world_to_cell(point)
		uses_bridge = uses_bridge or (cell.x >= 9 and cell.x <= 15 and ((cell.y >= 3 and cell.y <= 5) or (cell.y >= 8 and cell.y <= 10)))
	check(pit_path.size() > 0 and uses_bridge, "A* treats pits as solid and crosses on a bridge")
	enemy.queue_free()


func _test_repath_throttle() -> void:
	await _enter_layout("ring")
	scene.player.global_position = scene.arena.player_spawn()
	var enemies: Array[Node2D] = []
	for index in range(10):
		# Directly behind the solid centre block, so every enemy is out of sight.
		var cell := Vector2i(18 + index % 4, 5 + index / 4)
		enemies.append(spawn_enemy(RoomLayout.cell_center(cell), 0.0))
	await physics_frames(2)
	EnemyNavigator.reset_counters()
	var counts_before: Array[int] = []
	for enemy in enemies:
		counts_before.append(enemy.navigator.repath_count)
	var builds_before: int = scene.director.flow.builds
	await create_timer(1.0).timeout
	var builds := int(scene.director.flow.builds) - builds_before
	var max_single := 0
	var blocked := 0
	for index in range(enemies.size()):
		max_single = maxi(max_single, enemies[index].navigator.repath_count - counts_before[index])
		if not enemies[index].navigator.has_line_of_sight(enemies[index], scene.player):
			blocked += 1
	check(blocked >= 8, "8+ enemies are out of sight and pathing (%d)" % blocked)
	# v0.8.3b: the field is rebuilt only when the player changes cell; the player stands still here.
	check(max_single == 0 and scene.director.flow.builds > 0 and builds == 0, "one shared flow field serves all enemies and is not rebuilt while the player stands still (%d builds in 1 s, per-enemy A* %d)" % [builds, max_single])
	check(EnemyNavigator.max_repaths_in_frame <= 2, "repaths are spread across frames (max %d in one frame)" % EnemyNavigator.max_repaths_in_frame)
	for enemy in enemies:
		enemy.queue_free()


func _spawn_boss(position: Vector2) -> Node2D:
	var boss: Node2D = scene.boss_scene.instantiate()
	boss.boss_kind = "mini"
	boss.theme_id = "stone_ruins"
	boss.position = position
	scene.add_child(boss)
	return boss


func _furthest_x(body: Node2D, seconds: float) -> float:
	var furthest := body.global_position.x
	var elapsed := 0.0
	while elapsed < seconds:
		await physics_frame
		elapsed += 1.0 / Engine.physics_ticks_per_second
		furthest = maxf(furthest, body.global_position.x)
	return furthest


func _test_boss_charge() -> void:
	await _enter_layout("ring")
	scene.player.global_position = scene.arena.player_spawn()
	var block_left := RoomLayout.ORIGIN.x + 8 * RoomLayout.CELL
	var boss := _spawn_boss(Vector2(block_left - 70.0, RoomLayout.cell_center(Vector2i(0, 6)).y))
	await physics_frames(2)
	boss._telegraph_timer = 0.0
	boss._attack_timer = 99.0
	boss._charge_direction = Vector2.RIGHT
	boss._charge_remaining = 235.0
	var start_x: float = boss.global_position.x
	var furthest := await _furthest_x(boss, 0.8)
	check(furthest > start_x + 10.0 and furthest < block_left and boss._charge_remaining == 0.0, "boss charge moves forward and stops at a wall (furthest x %.0f < %.0f)" % [furthest, block_left])
	boss.queue_free()
	await _enter_layout("pit")
	scene.player.global_position = scene.arena.player_spawn()
	var pit_left := RoomLayout.ORIGIN.x + 9 * RoomLayout.CELL
	var pit_boss := _spawn_boss(Vector2(pit_left - 70.0, RoomLayout.cell_center(Vector2i(0, 1)).y))
	await physics_frames(2)
	pit_boss._telegraph_timer = 0.0
	pit_boss._attack_timer = 99.0
	pit_boss._charge_direction = Vector2.RIGHT
	pit_boss._charge_remaining = 235.0
	var pit_start: float = pit_boss.global_position.x
	var pit_furthest := await _furthest_x(pit_boss, 0.8)
	check(pit_furthest > pit_start + 10.0 and pit_furthest < pit_left, "boss charge moves forward and stops at a pit (furthest x %.0f < %.0f)" % [pit_furthest, pit_left])
	pit_boss.queue_free()


func _test_discard_confirm() -> void:
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	await _enter_layout("open")
	while state.slots.size() < state.MAX_SLOTS:
		state.add_weapon("sword", 0)
	scene.run_state = "cleared"
	state.pending_reward = {"type": "bow", "rarity": 3, "source": "elite"}
	ui.show_weapon_reward()
	ui._take_reward()
	check(ui.mode == "replace", "full inventory opens the replace dialog")
	ui.close_modal()
	check(ui.mode == "confirm_discard" and ui.title_label.text == "DISCARD WEAPON?" and ui.info_label.text.begins_with("Discard this weapon?") and not state.pending_reward.is_empty(), "closing it asks Discard this weapon?")
	check(ui.options.find_child("DiscardYes", true, false) != null and ui.options.find_child("DiscardBack", true, false) != null and not ui.close_button.visible, "confirm offers Yes and Back only")
	(ui.options.find_child("DiscardBack", true, false) as Button).pressed.emit()
	check(ui.mode == "replace" and not state.pending_reward.is_empty(), "Back returns to the replace dialog")
	ui.close_modal()
	(ui.options.find_child("DiscardYes", true, false) as Button).pressed.emit()
	check(state.pending_reward.is_empty() and ui.mode != "replace" and ui.mode != "confirm_discard" and state.slots.size() == state.MAX_SLOTS, "Yes discards the weapon and continues")
	ui.force_close()


func _file_info(path: String) -> Dictionary:
	var absolute := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(path):
		return {"exists": false}
	return {"exists": true, "modified": FileAccess.get_modified_time(absolute), "hash": FileAccess.get_md5(path)}


func _test_save_isolation() -> void:
	check(MetaProgress.is_test_run() and MetaProgress.save_path == MetaProgress.TEST_PATH, "tests use user://test_progress.cfg automatically")
	scene.m3_interface.force_close()
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.debug_defeat_room_enemies()
	await process_frame
	scene._finish_run(false)
	check(FileAccess.file_exists(MetaProgress.TEST_PATH), "a finished run writes the test save")
	check(str(_file_info(MetaProgress.DEFAULT_PATH)) == str(_real_save_before), "the real dev save is untouched by tests")
