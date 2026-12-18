extends SceneTree
## v0.8.4 Living Dungeons (docs/v083-map-spec.md, section E, owner changes 2026-11-28):
## - every layout plus the decoration pass keeps reachability and the 3-cell corridor rule
##   (500 seeded rooms); nothing on P / E / s; no hazard within map.safe_cells of P; no
##   projectile blocker on rows 5-7; Rest / Shop / Event and arenas get no hazards;
## - each gimmick: crumbling floor fall and restore, darts hit enemies, teleport cooldown,
##   conveyor push, barrel chain, grass stealth, mushroom once, steam vent telegraph, mana pool,
##   rune statue, crystal turret, spore pod; hazard kills count as player kills;
## - breakable drop rate (gold only, no heal) and breakables block shots until broken;
## - Lighting toggle (lights on / off, light cap, saved setting), ambient follows Combat effects
##   and Reduce motion;
## - boss arenas: every skill casts, Ultimate safe spots work, no safe zone or safe tile overlaps
##   the centrepiece, the centrepiece blocks movement; entry sequence (torches, then banner);
## - map systems stay under 4 ms per frame with 40 enemies and 10 lights (desktop);
## - path cards of gimmick-heavy layouts show the hazard hint; spawn.flow_interval is removed.

const TEST_SAVE := "user://v084_map_test_progress.cfg"
const NEW_LAYOUTS := ["bridge", "gauntlet", "garden", "forge_floor", "ring_pillars", "split_hall"]
const THEMES := ["stone_ruins", "arcane_ruins", "forged_remnants", "rootbound"]
const ROOM_TYPES := ["combat", "elite", "challenge", "treasure", "rest", "shop", "event", "mini_boss", "final_boss"]
const BOSSES := {
	"stone_ruins": ["stone_guardian", "temple_colossus"],
	"arcane_ruins": ["arcane_bishop", "astral_nexus"],
	"forged_remnants": ["steam_juggernaut", "forge_lord"],
	"rootbound": ["grove_warden", "elder_treant"],
}

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var player: CharacterBody2D
var _safe_points: Array = []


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


func wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	Tuning.load_from(Tuning.CSV_PATH)
	_test_data()
	_test_decoration_500()
	await _new_scene()
	await _test_room_build()
	await _new_scene()
	await _test_crumbling_floor()
	await _new_scene()
	await _test_darts()
	await _new_scene()
	await _test_rune_statue()
	await _new_scene()
	await _test_teleport()
	await _new_scene()
	await _test_mana_pool()
	await _new_scene()
	await _test_turret()
	await _new_scene()
	await _test_conveyor()
	await _new_scene()
	await _test_steam_vent()
	await _new_scene()
	await _test_barrel_chain()
	await _new_scene()
	await _test_grass()
	await _new_scene()
	await _test_mushroom_and_spores()
	await _new_scene()
	await _test_breakables()
	await _new_scene()
	await _test_lighting()
	await _new_scene()
	await _test_arena_entry()
	Engine.time_scale = 3.0
	for theme in THEMES:
		await _new_scene()
		await _test_arena_space(theme)
	Engine.time_scale = 1.0
	await _new_scene()
	await _test_performance()
	await _new_scene()
	await _test_path_hint()
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	Engine.time_scale = Engine.time_scale
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	scene.clear_effects()
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	player = scene.player
	player.position = Vector2(130, 270)
	player.set_physics_process(false)
	player.health.max_health = 1000.0
	player.health.reset_health()
	player.health.post_hit_invincibility = 0.0
	player.basic_sword.enabled = false
	for weapon in player.weapon_rig.equipped_weapons():
		weapon.enabled = false
	scene.run_state = "combat"


## Builds a room with exactly the given interactables (plan entries) on an "open" layout.
func _room(theme: String, gimmicks: Array, destructibles := [], template := "open") -> MapRuntime:
	scene.arena.apply_room(template, theme, 0)
	var plan: Dictionary = scene.arena.plan.duplicate(true)
	plan.gimmicks = gimmicks
	plan.destructibles = destructibles
	plan.blocked = {}
	var runtime: MapRuntime = scene.arena.map_runtime
	runtime.build(scene.arena.layout, theme, "combat", plan)
	return runtime


func _enemy(at: Vector2, still := true) -> Node2D:
	var enemy := (scene.enemy_scene as PackedScene).instantiate()
	enemy.visual_type = "stone_golem"
	enemy.position = at
	scene._living_enemies += 1
	# _appear_enemy puts the enemy's feet on `at` (v0.8.5b).
	scene._appear_enemy(enemy)
	if still:
		enemy.set_physics_process(false)
	return enemy


func _boss(theme: String, kind: String, at: Vector2) -> BossEnemy:
	var boss := scene.boss_scene.instantiate() as BossEnemy
	boss.boss_kind = kind
	boss.theme_id = theme
	boss.position = at
	scene.add_child(boss)
	boss._attack_timer = 9999.0
	boss.health.post_hit_invincibility = 0.0
	return boss


func _hp(unit: Node) -> float:
	return float(unit.health.current_health)


## Damage the hero really takes from `amount` (hero traits reduce it, e.g. Warrior -10%).
func _taken(amount: float) -> float:
	return amount * (1.0 - player.damage_reduction())


# --- data ------------------------------------------------------------------------------------

func _test_data() -> void:
	for layout_id in NEW_LAYOUTS:
		var definition := GameData.layout(layout_id)
		check(definition.id == layout_id and definition.themes.size() == 2, "layout %s exists and favours 2 themes (%s)" % [layout_id, ",".join(definition.themes)])
	var per_theme := {}
	for layout_id in NEW_LAYOUTS:
		for theme in GameData.layout(layout_id).themes:
			per_theme[theme] = int(per_theme.get(theme, 0)) + 1
	check(per_theme.size() == 4 and per_theme.values().min() >= 2, "every theme has at least 2 favoured new layouts %s" % str(per_theme))
	check(GameData.layout("gauntlet").hazard and GameData.layout("garden").hazard and GameData.layout("forge_floor").hazard and not GameData.layout("open").hazard, "gimmick-heavy layouts are tagged for the hazard hint")
	check(GameData.ARENAS.size() == 4 and not GameData.layout_ids().has("arena_stone"), "4 boss arenas exist and are not in the random layout pool")
	for theme in THEMES:
		var layout := RoomLayout.from_definition(GameData.layout(GameData.arena_id(theme)))
		var cells := layout.find_cells("C")
		var centred := not cells.is_empty()
		var bottom := 0
		for cell in cells:
			centred = centred and absi(cell.x - 12) <= 1
			bottom = maxi(bottom, cell.y + 1)
		# Owner 0.8.4 review: drawn at about 75% and fully below the top HUD (bars end near y 110).
		var scale_value := GameData.map_config().value("arena_centre_scale")
		var art_top := RoomLayout.ORIGIN.y + bottom * RoomLayout.CELL + 6.0 - 256.0 * scale_value
		check(centred and is_equal_approx(scale_value, 0.75) and art_top >= 112.0, "%s arena: centrepiece centred, 75%% scale, art top at y %.0f (below the HUD)" % [theme, art_top])
	var generator := DungeonGenerator.new()
	var arenas_ok := true
	var themed_ok := true
	for seed_value in range(60):
		for room in generator.generate(seed_value):
			if String(room.type) in DungeonGenerator.BOSS_ROOM_TYPES:
				arenas_ok = arenas_ok and String(room.template) == GameData.arena_id(String(room.theme))
			else:
				themed_ok = themed_ok and GameData.layout(String(room.template)).allows_theme(String(room.theme))
	check(arenas_ok, "Mini and Final boss rooms use their theme's arena")
	check(themed_ok, "new layouts only appear in their favoured themes")
	check(not Tuning.has_key("spawn.flow_interval") and Tuning.has_key("map.crumble_delay") and Tuning.has_key("map.lights_cap"), "spawn.flow_interval is removed; map.* values are in the tuning config")
	# Map art: every listed file exists and the known frame counts match the files.
	var art_ok := true
	var missing: Array[String] = []
	for theme in THEMES:
		for path in MapKit.theme_paths(theme):
			if not ResourceLoader.exists(path):
				art_ok = false
				missing.append(path)
		for anim_path in MapKit.INTERACTABLE_ANIMS[MapKit.short(theme)]:
			var count := int(MapKit.INTERACTABLE_ANIMS[MapKit.short(theme)][anim_path])
			if ResourceLoader.exists(MapKit.PIXEL + "interactables/%s/%s/%02d.png" % [MapKit.short(theme), anim_path, count]):
				art_ok = false
				missing.append("extra frame in " + anim_path)
	check(art_ok, "all map art files exist and frame counts match (%s)" % ", ".join(missing.slice(0, 4)))
	# Warm-up: room 1's map art goes to the front of the queue (owner 0.8.4 review).
	var was_waiting := RunWarmup.wait_enabled
	RunWarmup.wait_enabled = true
	RunWarmup._map_queue.clear()
	RunWarmup._map_themes = RunWarmup.theme_list()
	RunWarmup._queue_map(MapKit.theme_paths("stone_ruins"))
	var needs := RunWarmup.needs_for_room({"theme": "forged_remnants", "type": "combat"}, "warrior")
	var forged_paths := MapKit.theme_paths("forged_remnants")
	var first_ok := RunWarmup._map_queue.size() >= forged_paths.size() and not RunWarmup._map_themes.has("forged_remnants")
	for index in range(forged_paths.size()):
		first_ok = first_ok and forged_paths.has(RunWarmup._map_queue[index])
	check(first_ok and needs.get("map", []).size() == forged_paths.size(), "the warm-up loads room 1's map art first")
	RunWarmup._map_queue.clear()
	RunWarmup._map_themes.clear()
	RunWarmup.wait_enabled = was_waiting
	var csv := FileAccess.get_file_as_string(Tuning.CSV_PATH)
	check(not csv.contains("spawn.flow_interval") and csv.contains("map.conveyor_speed,60"), "tuning.csv has no flow_interval row and has the map rows")


# --- decoration pass (500 seeded rooms) ---------------------------------------------------------

func _covered(layout: RoomLayout, cell: Vector2i) -> bool:
	for y0 in range(cell.y - 2, cell.y + 1):
		for x0 in range(cell.x - 2, cell.x + 1):
			var all_open := true
			for y in range(y0, y0 + 3):
				for x in range(x0, x0 + 3):
					all_open = all_open and layout.is_walkable(Vector2i(x, y))
			if all_open:
				return true
	return false


func _test_decoration_500() -> void:
	var ids: Array[String] = GameData.layout_ids()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8404
	var reach_ok := true
	var corridor_ok := true
	var reserved_ok := true
	var safe_ok := true
	var lane_ok := true
	var quiet_ok := true
	var counts_ok := true
	var torches_ok := true
	var fight_rooms := 0
	var destructible_total := 0
	var min_destructibles := 99
	var gimmick_kinds := {}
	var safe_cells := GameData.map_config().int_value("safe_cells")
	var map := GameData.map_config()
	var first_bad := ""
	for index in range(500):
		var room_type: String = ROOM_TYPES[index % ROOM_TYPES.size()]
		var theme: String = THEMES[rng.randi_range(0, 3)]
		var layout_id := GameData.arena_id(theme) if room_type in DungeonGenerator.BOSS_ROOM_TYPES else ids[rng.randi_range(0, ids.size() - 1)]
		var definition := GameData.layout(layout_id)
		var layout := RoomLayout.from_definition(definition, rng.randi_range(0, definition.variants.size() - 1))
		var seed_value := rng.randi()
		var plan := RoomDecorator.decorate(layout, theme, room_type, seed_value)
		for cell in plan.blocked:
			layout.set_blocked(cell, true)
		var p: Vector2i = layout.find_cells("P")[0]
		# Reachability: every open cell from P.
		var seen := {p: true}
		var queue: Array[Vector2i] = [p]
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
		var room_reach := seen.size() == walkable and seen.has(layout.find_cells("E")[0])
		reach_ok = reach_ok and room_reach
		corridor_ok = corridor_ok and narrow == 0
		if (not room_reach or narrow > 0) and first_bad == "":
			first_bad = "%s/%s/%s seed %d (narrow %d)" % [layout_id, theme, room_type, seed_value, narrow]
		var hazards: Array = []
		for entry in plan.gimmicks:
			hazards.append(entry.cell)
			gimmick_kinds[String(entry.kind)] = true
		for entry in plan.destructibles:
			hazards.append(entry.cell)
		var markers: Array[Vector2i] = layout.find_cells("P")
		markers.append_array(layout.find_cells("E"))
		markers.append_array(layout.find_cells("s"))
		for cell in hazards + plan.blocked.keys():
			reserved_ok = reserved_ok and not markers.has(cell)
		for cell in hazards:
			safe_ok = safe_ok and (absi(cell.x - p.x) > safe_cells or absi(cell.y - p.y) > safe_cells)
		for entry in plan.destructibles:
			lane_ok = lane_ok and entry.cell.y not in RoomDecorator.LANE_ROWS
		for entry in plan.gimmicks:
			if String(entry.kind) in RoomDecorator.SOLID_GIMMICKS:
				lane_ok = lane_ok and entry.cell.y not in RoomDecorator.LANE_ROWS
		if room_type not in RoomDecorator.FIGHT_ROOMS or layout_id.begins_with("arena_"):
			quiet_ok = quiet_ok and plan.gimmicks.is_empty() and plan.destructibles.is_empty()
		else:
			fight_rooms += 1
			var count: int = plan.destructibles.size()
			destructible_total += count
			min_destructibles = mini(min_destructibles, count)
			counts_ok = counts_ok and count <= map.int_value("destructible_max")
		torches_ok = torches_ok and plan.torches.size() == map.int_value("torches")
		# Same seed, same plan.
		if index < 3:
			var again := RoomDecorator.decorate(RoomLayout.from_definition(definition, layout.variant), theme, room_type, seed_value)
			check(again.floor == plan.floor and str(again.gimmicks) == str(plan.gimmicks) and str(again.destructibles) == str(plan.destructibles), "decoration is fixed by the room seed (%s)" % layout_id)
	check(reach_ok, "500 seeded rooms: every floor cell and E stay reachable from P after decoration (%s)" % first_bad)
	check(corridor_ok, "500 seeded rooms: no corridor narrower than 3 cells after decoration (%s)" % first_bad)
	check(reserved_ok, "nothing is placed on a P, E or s cell")
	check(safe_ok, "no hazard or breakable within %d cells of P" % safe_cells)
	check(lane_ok, "breakables and solid gimmicks stay off rows 5-7 (the P->E lane)")
	check(quiet_ok, "Rest, Shop, Event rooms and boss arenas get decor and lights only")
	var average := float(destructible_total) / maxf(1.0, fight_rooms)
	check(counts_ok and min_destructibles >= map.int_value("destructible_min") and average >= 2.0, "fight rooms get %d-%d breakables (min %d, average %.1f over %d rooms)" % [map.int_value("destructible_min"), map.int_value("destructible_max"), min_destructibles, average, fight_rooms])
	check(gimmick_kinds.size() == 12, "all 12 theme gimmicks are placed somewhere (%s)" % ",".join(gimmick_kinds.keys()))
	check(torches_ok, "every room gets map.torches wall torches")


# --- room build in the game scene ---------------------------------------------------------------

func _test_room_build() -> void:
	var arena: Node2D = scene.arena
	for theme in THEMES:
		arena.apply_room("bridge", theme, 0, "combat", 77)
		await physics(2)
		var runtime: MapRuntime = arena.map_runtime
		var breakables := get_nodes_in_group("map_breakables").size()
		check(runtime.items().size() > 0 and breakables >= 2, "%s combat room builds its interactables (%d items, %d breakables)" % [theme, runtime.items().size(), breakables])
		var floor_layer := arena.get_node("FloorLayer") as RoomVisualLayer
		var walls := arena.get_node("WallsLayer") as RoomVisualLayer
		check(floor_layer.plan.get("floor", PackedInt32Array()).size() == RoomLayout.COLUMNS * RoomLayout.ROWS and MapKit.floor_tile(theme, 3)[0] != null, "%s floor uses the M1 variants" % theme)
		check(MapKit.wall(theme, "wall_top_fill") != null and walls.has_face(Vector2i(5, -1)) and walls.wall_pieces(Vector2i(-1, -1)).has("wall_top_corner_in_SE"), "%s walls: face under the top wall, inner corner at the room corner" % theme)
	# Wall auto-pick from the 8 neighbours (pillars layout: lone 2x2 blocks become pillar_2x2).
	arena.apply_room("pillars", "stone_ruins", 0)
	var wall_layer := arena.get_node("WallsLayer") as RoomVisualLayer
	check(wall_layer.pillar_cells().size() == 4, "lone 2x2 wall blocks draw pillar_2x2 (%d)" % wall_layer.pillar_cells().size())
	var single := wall_layer.wall_pieces(Vector2i(12, 6))
	check(single.has("wall_top_corner_out_NE") and single.has("wall_top_corner_out_SW"), "a lone wall cell gets outer corners on every side %s" % str(single))
	# 9-piece pits and liquid.
	arena.apply_room("pit", "stone_ruins", 0)
	var floor_layer2 := arena.get_node("FloorLayer") as RoomVisualLayer
	check(floor_layer2.pit_rect_at(Vector2i(9, 0)) == Rect2(0, 0, 32, 32) and floor_layer2.pit_rect_at(Vector2i(12, 1)) == Rect2(32, 32, 32, 32) and floor_layer2.pit_rect_at(Vector2i(15, 2)) == Rect2(64, 64, 32, 32), "pits use the 9-piece set (corner, centre, edge)")
	arena.apply_room("forge_floor", "forged_remnants", 0)
	var liquid_layer := arena.get_node("FloorLayer") as RoomVisualLayer
	check(liquid_layer.liquid_rect_at(Vector2i(11, 6)) == Rect2(0, 0, 32, 32) and MapKit.liquid_set("forged_remnants", 3) != null, "liquid uses the 9-piece set with 4 frames")
	var query := PhysicsPointQueryParameters2D.new()
	query.position = RoomLayout.cell_center(Vector2i(12, 6))
	query.collision_mask = RoomLayout.PIT_LAYER
	await physics(2)
	check(not scene.get_world_2d().direct_space_state.intersect_point(query).is_empty(), "liquid stops bodies (pit layer)")
	query.collision_mask = 1
	check(scene.get_world_2d().direct_space_state.intersect_point(query).is_empty(), "liquid lets shots pass (no wall layer)")
	# Exit gate art: each theme uses its own gate (owner 0.8.4 review: Forged showed the Root gate).
	check(not MapKit.exit_gate("rootbound").is_empty() and not MapKit.torch("arcane_ruins").is_empty(), "M3 exit gates and torches load")
	for order in [THEMES, [THEMES[3], THEMES[2], THEMES[1], THEMES[0]]]:
		for theme in order:
			arena.apply_room("open", theme, 0, "combat", 5)
			var gate: Texture2D = MapKit.exit_gate(scene.exit_portal.theme_id)[0]
			check(scene.exit_portal.theme_id == theme and gate.resource_path.contains("/exit_gate/%s/" % MapKit.short(theme)), "%s room shows the %s exit gate" % [theme, MapKit.short(theme)])
	# Through a real room change too.
	scene.start_new_run(5601)
	await frames(1)
	for index in range(4):
		scene.current_room_index = index
		scene._enter_current_room()
		var room_theme := String(scene.dungeon[index].theme)
		check(scene.exit_portal.theme_id == room_theme and scene.arena.theme_id == room_theme, "room %d (%s): exit gate matches the room theme" % [index + 1, room_theme])


# --- gimmicks ------------------------------------------------------------------------------------

func _test_crumbling_floor() -> void:
	var cell := Vector2i(12, 3)
	var runtime := _room("stone_ruins", [{"kind": "crumbling_floor", "cell": cell}])
	var floor_gimmick := runtime.items_of("crumbling_floor")[0] as MapFloorGimmick
	var kills_before: int = scene.kills
	var enemy := _enemy(RoomLayout.cell_center(cell))
	await physics(3)
	check(floor_gimmick.state == "cracking", "crumbling floor cracks when an enemy steps on it")
	await wait(GameData.map_config().value("crumble_delay") + 0.15)
	check(floor_gimmick.state == "pit" and scene.arena.layout.blocked.has(cell), "it falls after map.crumble_delay and becomes a pit (blocked cell)")
	await wait(0.6)
	check(not is_instance_valid(enemy) or enemy.is_dead() or not enemy.is_inside_tree() or not enemy.is_in_group("enemies") or scene.kills > kills_before, "the enemy on it falls and dies")
	check(scene.kills == kills_before + 1, "a hazard kill counts as a player kill (%d -> %d)" % [kills_before, scene.kills])
	# Boss immune.
	floor_gimmick._restore()
	var boss := _boss("stone_ruins", "mini", RoomLayout.cell_center(cell))
	boss.set_physics_process(false)
	await physics(2)
	floor_gimmick.state = "cracking"
	floor_gimmick.state_left = 0.01
	await physics(3)
	check(not boss.is_dead() and _hp(boss) == boss.health.max_health, "bosses are immune to the fall")
	boss.queue_free()
	await physics(2)
	# Hero: damaged and moved to safe floor.
	floor_gimmick._restore()
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(cell))
	floor_gimmick.state = "cracking"
	floor_gimmick.state_left = 0.01
	await physics(3)
	check(is_equal_approx(_hp(player), 1000.0 - _taken(GameData.map_config().value("crumble_player_damage"))) and RoomLayout.world_to_cell(ActorFeet.ground(player)) != cell, "a hero still on it takes map.crumble_player_damage and lands on safe floor")
	floor_gimmick.state_left = 0.01
	await physics(3)
	check(floor_gimmick.state == "idle" and not scene.arena.layout.blocked.has(cell), "after map.crumble_pit_time the floor restores")


func _test_darts() -> void:
	var cell := Vector2i(12, 3)
	var runtime := _room("stone_ruins", [{"kind": "dart_plate", "cell": cell}])
	var plate := runtime.items_of("dart_plate")[0] as MapFloorGimmick
	var enemy := _enemy(RoomLayout.cell_center(Vector2i(12, 9)))
	var hp_before := _hp(enemy)
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(cell))
	await physics(3)
	check(plate.state == "telegraph" and plate.dart_from != plate.dart_to, "stepping on a dart plate starts the line telegraph")
	var vertical := is_equal_approx(plate.dart_from.x, plate.dart_to.x)
	check(vertical, "darts come from the nearest wall along the row or column (here the column)")
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(4, 9)))
	await wait(GameData.map_config().value("dart_telegraph") + 0.8)
	check(is_instance_valid(enemy) and _hp(enemy) <= hp_before - GameData.map_config().value("dart_damage") + 0.01, "darts hit enemies in their line (%.0f -> %.0f)" % [hp_before, _hp(enemy) if is_instance_valid(enemy) else -1.0])
	check(plate.cooldown_left > 0.0 or plate.state == "idle", "the plate rests after firing")


func _test_rune_statue() -> void:
	var runtime := _room("stone_ruins", [{"kind": "rune_statue", "cell": Vector2i(12, 3), "size": Vector2i(2, 1)}])
	var statue := runtime.items_of("rune_statue")[0] as MapBreakable
	player.global_position = statue.global_position + Vector2(0, 60)
	for _i in range(GameData.map_config().int_value("rune_hits") - 1):
		statue.take_damage(5.0)
	check(not statue.broken, "the rune statue takes map.rune_hits hits")
	statue.take_damage(5.0)
	check(statue.broken and is_equal_approx(player.map_damage_mult(), 1.0 + GameData.map_config().value("rune_bonus")), "breaking it gives the hero +%d%% damage" % roundi(GameData.map_config().value("rune_bonus") * 100.0))
	check(not scene.arena.layout.blocked.has(Vector2i(12, 3)), "a broken statue frees its cells")


func _test_teleport() -> void:
	var a := Vector2i(10, 3)
	var b := Vector2i(18, 10)
	var runtime := _room("arcane_ruins", [{"kind": "teleport_pad", "cell": a, "pair": 1}, {"kind": "teleport_pad", "cell": b, "pair": 0}])
	var pads := runtime.items_of("teleport_pad")
	check(pads.size() == 2 and pads[0].pair == pads[1], "teleport pads are paired")
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(a))
	await physics(3)
	check(ActorFeet.ground(player).distance_to(RoomLayout.cell_center(b)) < 1.0, "the hero steps on one pad and appears on the other")
	await physics(5)
	check(ActorFeet.ground(player).distance_to(RoomLayout.cell_center(b)) < 1.0, "the cooldown stops an instant teleport back")
	await wait(GameData.map_config().value("teleport_cooldown") + 0.2)
	await physics(3)
	check(ActorFeet.ground(player).distance_to(RoomLayout.cell_center(a)) < 1.0, "after map.teleport_cooldown the pad works again")
	var enemy := _enemy(RoomLayout.cell_center(b), true)
	await wait(GameData.map_config().value("teleport_cooldown") + 0.2)
	check(ActorFeet.ground(enemy).distance_to(RoomLayout.cell_center(b)) < 1.0, "enemies do not use teleport pads")


func _test_mana_pool() -> void:
	_room("arcane_ruins", [{"kind": "mana_pool", "cell": Vector2i(10, 3), "size": Vector2i(3, 2)}])
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(11, 4)))
	await physics(3)
	check(is_equal_approx(player.map_attack_speed_mult(), 1.0 + GameData.map_config().value("mana_attack_speed")), "standing in a mana pool gives +%d%% attack speed" % roundi(GameData.map_config().value("mana_attack_speed") * 100.0))
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(4, 10)))
	await physics(3)
	check(is_equal_approx(player.map_attack_speed_mult(), 1.0), "leaving the pool ends the bonus")


func _test_turret() -> void:
	var runtime := _room("arcane_ruins", [{"kind": "crystal_turret", "cell": Vector2i(12, 3), "size": Vector2i.ONE}])
	var turret := runtime.items_of("crystal_turret")[0] as MapBreakable
	player.global_position = Vector2(130, 470)
	var enemy := _enemy(turret.global_position + Vector2(0, 90))
	var hp_before := _hp(enemy)
	turret.fire_left = 0.01
	await wait(2.0)
	check(is_instance_valid(enemy) and _hp(enemy) < hp_before, "the crystal turret fires at the nearest unit, enemies included (%.0f -> %.0f)" % [hp_before, _hp(enemy) if is_instance_valid(enemy) else -1.0])
	for _i in range(GameData.map_config().int_value("turret_hits")):
		turret.take_damage(1.0)
	check(turret.broken, "it breaks after map.turret_hits hits")


func _test_conveyor() -> void:
	var cells := []
	for x in range(8, 14):
		cells.append({"kind": "conveyor", "cell": Vector2i(x, 3), "dir": Vector2i.RIGHT})
	_room("forged_remnants", cells)
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(9, 3)))
	var start := player.global_position
	await wait(0.5)
	var moved := player.global_position.x - start.x
	check(moved > GameData.map_config().value("conveyor_speed") * 0.35 and absf(player.global_position.y - start.y) < 2.0, "a conveyor pushes the hero along its direction (%.0f px in 0.5 s)" % moved)
	var enemy := _enemy(RoomLayout.cell_center(Vector2i(9, 3)))
	var enemy_start := enemy.global_position
	await wait(0.4)
	check(enemy.global_position.x > enemy_start.x + 10.0, "conveyors push enemies too")


func _test_steam_vent() -> void:
	var runtime := _room("forged_remnants", [{"kind": "steam_vent", "cell": Vector2i(12, 3)}])
	var vent := runtime.items_of("steam_vent")[0] as MapFloorGimmick
	player.global_position = ActorFeet.place(player, vent.global_position)
	vent.state = "off"
	vent.state_left = 0.01
	await physics(3)
	check(vent.state == "warning", "a steam vent shows its warning before the burst")
	check(_hp(player) == 1000.0, "the warning does no damage")
	await wait(GameData.map_config().value("vent_telegraph") + 0.15)
	check(vent.state == "burst" and is_equal_approx(_hp(player), 1000.0 - _taken(GameData.map_config().value("vent_damage"))), "the burst hits the hero once for map.vent_damage (took %.0f)" % (1000.0 - _hp(player)))


func _test_barrel_chain() -> void:
	var runtime := _room("forged_remnants", [
		{"kind": "explosive_barrel", "cell": Vector2i(10, 3), "size": Vector2i.ONE},
		{"kind": "explosive_barrel", "cell": Vector2i(12, 3), "size": Vector2i.ONE},
	])
	var barrels := runtime.items_of("explosive_barrel")
	var enemy := _enemy(RoomLayout.cell_center(Vector2i(13, 4)))
	var hp_before := _hp(enemy)
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(9, 4)))
	barrels[0].take_damage(1.0)
	check(barrels[0].lit and not barrels[0].broken, "a shot lights the barrel (fuse)")
	await wait(GameData.map_config().value("barrel_fuse") + 0.1)
	check(barrels[0].broken and (barrels[1].lit or barrels[1].broken), "the blast lights the next barrel (chain)")
	await wait(GameData.map_config().value("barrel_fuse") + 0.2)
	check(barrels[1].broken, "the chained barrel explodes")
	check(_hp(player) <= 1000.0 - _taken(GameData.map_config().value("barrel_player_damage")) + 0.01, "the hero in the blast takes map.barrel_player_damage per blast (took %.0f)" % (1000.0 - _hp(player)))
	check(not is_instance_valid(enemy) or _hp(enemy) <= hp_before - GameData.map_config().value("barrel_enemy_damage"), "enemies in the blast take map.barrel_enemy_damage")


func _test_grass() -> void:
	var patch := []
	for x in range(10, 13):
		for y in range(3, 5):
			patch.append({"kind": "tall_grass", "cell": Vector2i(x, y), "variant": 1})
	_room("rootbound", patch)
	var enemy := _enemy(RoomLayout.cell_center(Vector2i(18, 9)), false)
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(11, 3)))
	await physics(3)
	check(player.map_hidden and is_equal_approx(player.pixel_animator.modulate.a, GameData.map_config().value("grass_alpha")), "a hero in tall grass is hidden and semi-transparent")
	check(not player.is_hidden_from_enemies(), "enemies keep track for map.grass_lose_time first")
	await wait(GameData.map_config().value("grass_lose_time") + 0.2)
	check(player.is_hidden_from_enemies() and enemy.is_wandering(), "after map.grass_lose_time enemies lose track and wander")
	player._on_weapon_attacked(Vector2.RIGHT)
	check(not player.is_hidden_from_enemies(), "attacking reveals the hero")
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(4, 10)))
	await physics(3)
	check(not player.map_hidden and is_equal_approx(player.pixel_animator.modulate.a, 1.0), "leaving the grass shows the hero again")


func _test_mushroom_and_spores() -> void:
	var runtime := _room("rootbound", [
		{"kind": "healing_mushroom", "cell": Vector2i(12, 3)},
		{"kind": "spore_pod", "cell": Vector2i(16, 9), "size": Vector2i.ONE},
	])
	player.health.current_health = 900.0
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(12, 3)))
	await physics(3)
	var healed := _hp(player)
	check(is_equal_approx(healed, 900.0 + GameData.map_config().value("mushroom_heal")), "a healing mushroom heals map.mushroom_heal HP")
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(4, 10)))
	await physics(2)
	player.global_position = ActorFeet.place(player, RoomLayout.cell_center(Vector2i(12, 3)))
	await physics(3)
	check(is_equal_approx(_hp(player), healed), "it heals only once")
	var pod := runtime.items_of("spore_pod")[0] as MapBreakable
	var enemy := _enemy(pod.global_position + Vector2(40, 0))
	player.global_position = ActorFeet.place(player, pod.global_position + Vector2(0, 24))
	await physics(3)
	check(pod.broken and player.is_slowed() and enemy.is_slowed(), "touching a spore pod bursts it and slows everyone near")


func _test_breakables() -> void:
	var runtime := _room("stone_ruins", [], [{"kind": "urn", "cell": Vector2i(12, 3)}])
	await physics(2)
	var urn := runtime.items_of("urn")[0] as MapBreakable
	var space := scene.get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(urn.global_position + Vector2(-80, 0), urn.global_position + Vector2(80, 0), 1)
	check(not space.intersect_ray(ray).is_empty(), "a breakable blocks shots (wall layer) until broken")
	var pickups_before := get_nodes_in_group("room_pickups").size()
	urn.take_damage(1.0)
	await physics(2)
	check(urn.broken and space.intersect_ray(ray).is_empty(), "one weapon hit breaks it and it stops blocking")
	check(get_nodes_in_group("room_pickups").size() == pickups_before, "breaking drops no heal pickup")
	# Drop rate: map.gold_chance of map.gold_min..max gold.
	var map := GameData.map_config()
	runtime.rng.seed = 404
	var drops := 0
	var amounts_ok := true
	var gold_before: int = scene.progression.gold
	var total := 0
	for _i in range(4000):
		var gold := runtime.roll_gold(Vector2(480, 270))
		if gold > 0:
			drops += 1
			total += gold
			amounts_ok = amounts_ok and gold >= map.int_value("gold_min") and gold <= map.int_value("gold_max")
	var rate := drops / 4000.0
	check(absf(rate - map.value("gold_chance")) < 0.03, "breakables drop gold %.1f%% of the time (map.gold_chance %.0f%%)" % [rate * 100.0, map.value("gold_chance") * 100.0])
	check(amounts_ok and scene.progression.gold == gold_before + total, "gold is map.gold_min..max and goes to the run's Gold")


# --- lighting ------------------------------------------------------------------------------------

func _test_lighting() -> void:
	var arena: Node2D = scene.arena
	var lighting: MapLighting = arena.map_lighting
	M55UiKit.set_lighting(true)
	arena.apply_room("forge_floor", "forged_remnants", 0, "combat", 99)
	await frames(2)
	var cap := GameData.map_config().int_value("lights_cap")
	check(lighting.lights_on() > 1 and lighting.lights.size() <= cap and lighting.hero_light != null, "lighting on: lights on torches and sources plus a hero light, at most %d (%d)" % [cap, lighting.lights.size()])
	var dark := MapLighting.room_brightness("forged_remnants", true)
	check(lighting.modulate_node != null and lighting.modulate_node.color.v <= dark + 0.05, "lighting on: the CanvasModulate darkens the room (v %.2f)" % lighting.modulate_node.color.v)
	M55UiKit.set_lighting(false)
	await frames(2)
	check(lighting.lights.is_empty() and lighting.modulate_node.color.v > dark + 0.05, "lighting off: no lights and a flat, lighter modulate")
	var config := ConfigFile.new()
	config.load(M55UiKit.settings_file())
	check(config.get_value("visuals", "lighting", true) == false, "the Lighting setting is saved")
	M55UiKit.set_lighting(true)
	await frames(2)
	check(lighting.lights_on() > 1, "turning Lighting back on restores the lights")
	# Ambient follows Combat effects / Reduce motion.
	PixelVFX.effects_enabled = false
	await frames(2)
	check(not lighting.particles_moving() and (lighting._fog == null or not lighting._fog.visible), "Combat effects off hides particles and fog")
	PixelVFX.effects_enabled = true
	UiAnim.reduce_motion = true
	await frames(2)
	var fog_at: Vector2 = lighting._fog.region_rect.position if lighting._fog != null else Vector2.ZERO
	await frames(5)
	check(not lighting.particles_moving() and (lighting._fog == null or lighting._fog.region_rect.position == fog_at), "Reduce motion stops particles and fog drift")
	UiAnim.reduce_motion = false
	# Settings panel has the toggle.
	var box := VBoxContainer.new()
	root.add_child(box)
	M55UiKit.build_settings(box)
	check(box.find_child("LightingToggle", true, false) != null, "Settings shows a Lighting toggle")
	box.queue_free()


# --- boss arenas ---------------------------------------------------------------------------------

func _test_arena_entry() -> void:
	scene.start_new_run(5601)
	await frames(2)
	var index := -1
	for room_index in range(scene.dungeon.size()):
		if String(scene.dungeon[room_index].type) == "mini_boss":
			index = room_index
			break
	scene.current_room_index = index
	scene._enter_current_room()
	await physics(1)
	var torches := scene.arena.map_runtime.get_node_or_null("Torches") as MapTorches
	check(scene.arena.template_id.begins_with("arena_") and torches != null and torches.arena, "the Mini Boss room is its theme's arena")
	check(scene.camera.zoom.x > 1.0, "entering: a short camera zoom-out pulse starts")
	var lit_early := torches.lit_count()
	await wait(GameData.map_config().value("arena_torch_step") * 1.5)
	var lit_mid := torches.lit_count()
	check(lit_early < torches.cells.size() and lit_mid > lit_early and lit_mid < torches.cells.size(), "the torches light up one after another (%d, %d of %d)" % [lit_early, lit_mid, torches.cells.size()])
	scene._pending_boss_banner = ""
	scene._arena_intro_running = true
	scene._pending_boss_banner = "stone_guardian"
	await wait(GameData.map_config().value("arena_torch_step") * torches.cells.size() + 0.3)
	check(torches.lit_count() == torches.cells.size() and not scene._arena_intro_running and scene._pending_boss_banner == "", "then the boss banner shows")
	check(scene.camera.zoom.is_equal_approx(Vector2.ONE), "the zoom pulse ends at 1.0")


## Boss skills in the arena: everything casts, Ultimate safe spots keep a hero safe, and no
## safe zone or safe tile overlaps the centrepiece.
func _test_arena_space(theme: String) -> void:
	scene.arena.apply_room(GameData.arena_id(theme), theme, 0)
	await physics(2)
	var block := RoomLayout.cell_rect_to_world(scene.arena.layout.merged_rects("C")[0])
	var space := scene.get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = block.get_center()
	query.collision_mask = 1
	check(not space.intersect_point(query).is_empty(), "%s arena: the centrepiece blocks movement and shots" % theme)
	player.health.max_health = 1e6
	player.health.reset_health()
	var safe_shapes: Array = []
	var hazard_count := [0]
	var on_added := func(node: Node) -> void:
		if node is BossHazard:
			hazard_count[0] += 1
			safe_shapes.append(node)
	node_added.connect(on_added)
	_safe_points.clear()
	var cast_ok := true
	for kind in ["mini", "final"]:
		scene.clear_effects()
		player.global_position = Vector2(480, 380)
		var boss := _boss(theme, kind, Vector2(480, 250))
		boss.ultimate_wave.connect(_on_safe_points)
		await physics(1)
		if kind == "final":
			boss.health.current_health = boss.health.max_health * 0.25
			boss.health.health_changed.emit(boss.health.current_health, boss.health.max_health)
		var skills: Array = boss.usable_skills().duplicate()
		if kind == "final":
			skills.append(BossSkillConfig.ultimate_for(boss.boss_id))
		for skill in skills:
			var waited := 0.0
			while is_instance_valid(boss) and boss.state == "casting" and waited < 20.0:
				await physics_frame
				waited += 1.0 / Engine.physics_ticks_per_second
			if boss.state == "stunned":
				await wait(2.0)
			await boss.cast(skill)
			boss._attack_timer = 9999.0
			boss.ult_timer = 9999.0
			cast_ok = cast_ok and is_instance_valid(boss)
		await wait(1.5)
		if is_instance_valid(boss):
			boss.queue_free()
		await physics(2)
	node_disconnect(on_added)
	var shapes_ok := true
	var shapes_checked := 0
	for hazard in safe_shapes:
		if not is_instance_valid(hazard):
			continue
		for shape in hazard.safe:
			shapes_checked += 1
			var inner := block.grow(-1.0)
			var box := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
			shapes_ok = shapes_ok and Geometry2D.intersect_polygons(shape, box).is_empty()
	var safe_points := _safe_points.duplicate()
	var points_ok := not safe_points.is_empty()
	for point in safe_points:
		points_ok = points_ok and not block.grow(8.0).has_point(point) and scene.arena.layout.is_walkable(RoomLayout.world_to_cell(point))
	check(cast_ok and hazard_count[0] > 0, "%s arena: every Mini and Final skill (and the Ultimate) casts (%d telegraphs)" % [theme, hazard_count[0]])
	check(points_ok, "%s arena: every Ultimate safe spot is on open floor away from the centrepiece (%d spots)" % [theme, safe_points.size()])
	check(shapes_ok, "%s arena: no gold safe zone or safe tile overlaps the centrepiece (%d checked while alive)" % [theme, shapes_checked])
	# A hero moved onto each safe spot takes no damage (Ultimate in the arena).
	scene.clear_effects()
	await physics(2)
	player.health.max_health = 1000.0
	player.health.reset_health()
	var final := _boss(theme, "final", Vector2(480, 270))
	await physics(1)
	final.health.current_health = final.health.max_health * 0.25
	final.health.health_changed.emit(final.health.current_health, final.health.max_health)
	final._attack_timer = 9999.0
	final.ult_timer = 9999.0
	final.kit.rng.seed = 8404
	player.global_position = final.global_position + Vector2(0, 60)
	final.ultimate_wave.connect(func(_index: int, points: Array):
		if not points.is_empty():
			player.global_position = points[0])
	await final.cast(BossSkillConfig.ultimate_for(final.boss_id))
	final._attack_timer = 9999.0
	final.ult_timer = 9999.0
	await wait(2.5)
	check(player.health.current_health == 1000.0, "%s arena: a hero on the Ultimate safe spots takes no damage (took %.0f)" % [theme, 1000.0 - player.health.current_health])
	final.queue_free()
	await physics(2)


func _on_safe_points(_index: int, points: Array) -> void:
	for point in points:
		_safe_points.append(point)


func node_disconnect(callable: Callable) -> void:
	if node_added.is_connected(callable):
		node_added.disconnect(callable)


# --- performance --------------------------------------------------------------------------------

## Map systems (all gimmick ticks + lighting) stay under 4 ms per frame with 40 enemies and the
## full light cap, in a gimmick-heavy room (desktop, headless).
func _test_performance() -> void:
	M55UiKit.set_lighting(true)
	var arena: Node2D = scene.arena
	arena.apply_room("forge_floor", "forged_remnants", 0, "combat", 4040)
	await physics(2)
	var runtime: MapRuntime = arena.map_runtime
	var lighting: MapLighting = arena.map_lighting
	# Fill up to the light cap with extra sources (10 lights).
	var sources: Array = arena.light_sources()
	while sources.size() < 12:
		sources.append({"pos": Vector2(200 + sources.size() * 50, 300), "kind": "torch"})
	lighting.build("forged_remnants", sources, 1)
	var enemies := 0
	for index in range(40):
		var at := Vector2(300 + (index % 10) * 50, 120 + (index / 10) * 80)
		if not arena.layout.is_walkable(RoomLayout.world_to_cell(at)):
			at = Vector2(150 + index * 15, 440)
		var enemy := _enemy(at, false)
		enemies += int(enemy.is_inside_tree())
	player.set_physics_process(true)
	await physics(10)
	# Three 4-second windows. Headless desktop runs show OS scheduling spikes of 5-20 ms even in
	# trivial code (measured 0.8.4 review), so a window counts when its worst frame is <= 4 ms and
	# at least 2 of 3 must pass. Every window is printed.
	var good_windows := 0
	var worsts: Array[String] = []
	for window in range(3):
		runtime.max_tick_usec = 0
		lighting.max_process_usec = 0
		var worst := 0
		for _i in range(240):
			await physics_frame
			worst = maxi(worst, runtime.last_tick_usec + lighting.last_process_usec)
		good_windows += int(worst <= 4000)
		worsts.append("%.2f" % (worst / 1000.0))
		print("V084_PERF window=%d enemies=%d lights=%d items=%d worst_map_frame_ms=%.2f tick_max_ms=%.2f lighting_max_ms=%.2f" % [window, enemies, lighting.lights.size(), runtime.items().size(), worst / 1000.0, runtime.max_tick_usec / 1000.0, lighting.max_process_usec / 1000.0])
	check(enemies == 40 and lighting.lights.size() == GameData.map_config().int_value("lights_cap"), "perf setup: 40 enemies and %d lights" % lighting.lights.size())
	check(good_windows >= 2, "map systems: no frame over 4 ms with 40 enemies and 10 lights in at least 2 of 3 windows (worst per window %s ms)" % ", ".join(worsts))
	var start := Time.get_ticks_usec()
	arena.apply_room("garden", "rootbound", 0, "combat", 4041)
	var build_ms := (Time.get_ticks_usec() - start) / 1000.0
	print("V084_PERF room_build_ms=%.1f" % build_ms)
	check(build_ms < 100.0, "a room with its decoration pass builds in under 100 ms (%.1f ms)" % build_ms)
	player.set_physics_process(false)


# --- path card hint --------------------------------------------------------------------------------

func _test_path_hint() -> void:
	scene.start_new_run(321)
	await frames(2)
	var found_hazard := false
	var matches := true
	for seed_value in range(40):
		scene.run_seed = 1000 + seed_value
		scene.progression.make_path_choices(scene.current_room_index + 1)
		scene.mark_path_hazards(scene.current_room_index + 1)
		for choice in scene.progression.path_choices:
			found_hazard = found_hazard or bool(choice.get("hazard", false))
			matches = matches and bool(choice.get("hazard", false)) == GameData.layout(String(choice.get("layout", "open"))).hazard
	check(found_hazard and matches, "path cards carry the hazard hint for gimmick-heavy layouts")
	# The predicted layout is the one the room really gets.
	var predicted_ok := true
	for seed_value in range(10):
		scene.start_new_run(2000 + seed_value)
		await frames(1)
		scene.progression.make_path_choices(scene.current_room_index + 1)
		scene.mark_path_hazards(scene.current_room_index + 1)
		var choice: Dictionary = scene.progression.path_choices[0]
		var predicted := String(choice.layout)
		scene.progression.choose_path(0)
		scene._apply_chosen_path(scene.current_room_index + 1)
		predicted_ok = predicted_ok and String(scene.dungeon[scene.current_room_index + 1].template) == predicted
	check(predicted_ok, "the hinted layout is the layout the next room really uses")
	var ui: M3Interface = scene.m3_interface
	scene.progression.path_choices.clear()
	scene.progression.path_choices.append({"type": "combat", "hazard": true, "skulls": 1})
	var card: Control = ui._path_card(scene.progression.path_choices[0], 0)
	root.add_child(card)
	check(card.find_child("HazardHint", true, false) != null, "a hazard card shows the small hint")
	card.queue_free()
