extends SceneTree
## v0.8.3b performance and APK size:
## - runtime frame sets match the approved source art: same animations, frame counts, speeds and
##   loops; same canvas size and feet line (lowest opaque row) after downscale + crop;
## - nothing the game loads points into the folders the export excludes;
## - cold start: the background warm-up loads every actor without long main-thread frames, the
##   run start waits behind the black hold until room 1 is ready, and afterwards no first spawn of
##   any enemy or boss takes a frame over 25 ms (desktop).

const SPAWN_FRAME_LIMIT_MS := 25.0
const EXCLUDED := ["assets/pixel/m57/*/frames/*", "assets/pixel/m58/*/frames/*", "assets/pixel/m57/*_sprite_frames.tres", "assets/pixel/m58/*_sprite_frames.tres", "references/*"]

var failures: Array[String] = []
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# Cold start first, before anything else has touched the frame sets.
	await _cold_start()
	await _flow_field()
	_export_paths()
	_feet_lines()
	print("RESULT: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(1 if not failures.is_empty() else 0)


func _excluded(path: String) -> bool:
	var local := path.trim_prefix("res://")
	for pattern in EXCLUDED:
		if local.matchn(pattern):
			return true
	return false


func _export_paths() -> void:
	var ok := true
	for actor in PixelAnimator.PRODUCTION_FRAMES:
		var path: String = PixelAnimator.PRODUCTION_FRAMES[actor]
		ok = ok and not _excluded(path)
		for dependency in ResourceLoader.get_dependencies(path):
			ok = ok and not _excluded(dependency.get_slice("::", 2) if dependency.contains("::") else dependency)
	_check(ok, "runtime frame sets never load from export-excluded folders")
	var heroes_ok := true
	for hero_id in ["vine_warden", "astral_blinker"]:
		var hero := GameData.hero(hero_id)
		heroes_ok = heroes_ok and hero.uses_dedicated_art() and not _excluded(hero.art_path)
	_check(heroes_ok, "hero art_path points at exported runtime frames")
	var frames := load(PixelAnimator.PRODUCTION_FRAMES["warrior"]) as SpriteFrames
	var portrait := PixelAnimator.frame_region(frames, "idle_down", 0, Rect2(128, 24, 256, 244))
	_check((portrait.get_size() - Vector2(256, 244) * PixelAnimator.frames_scale(frames)).abs().max_axis_index() >= 0 and (portrait.get_size() - Vector2(256, 244) * PixelAnimator.frames_scale(frames)).length() <= 1.5, "UI portrait crop follows the runtime frame scale")


## One frame on its full canvas (atlas region placed at its margin offset).
func _frame_image(texture: Texture2D, images: Dictionary) -> Image:
	if not (texture is AtlasTexture):
		var plain := texture.get_image()
		plain.convert(Image.FORMAT_RGBA8)
		return plain
	var atlas := texture as AtlasTexture
	var key := atlas.atlas.resource_path
	if not images.has(key):
		images.clear()
		var sheet := atlas.atlas.get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		images[key] = sheet
	var canvas := Image.create_empty(texture.get_width(), texture.get_height(), false, Image.FORMAT_RGBA8)
	canvas.blit_rect(images[key], Rect2i(atlas.region), Vector2i(atlas.margin.position))
	return canvas


## Lowest row (+1) with a pixel at alpha >= 50%, or -1 when the frame is empty.
func _bottom(image: Image) -> int:
	var used := image.get_used_rect()
	if not used.has_area():
		return -1
	var data := image.get_data()
	var width := image.get_width()
	for y in range(used.end.y - 1, used.position.y - 1, -1):
		var row := y * width * 4
		for x in range(used.position.x, used.end.x):
			if data[row + x * 4 + 3] >= 128:
				return y + 1
	return -1


## Runtime frames must match the approved frame resampled to the same canvas: same canvas size
## (pivot), same feet line within one runtime pixel (= at most 0.5 px at 960x540). This catches
## any crop, packing or margin error. The raw difference to the full-size art is printed too
## (thin 1-2 px details such as dust fade below 50% alpha when downscaled).
func _feet_lines() -> void:
	var worst_screen := 0.0
	var worst_actor := ""
	var worst_raw := 0.0
	var structure_ok := true
	var feet_ok := true
	var size_ok := true
	for actor in PixelAnimator.SOURCE_FRAMES:
		var runtime_path: String = PixelAnimator.PRODUCTION_FRAMES[actor]
		var source_path: String = PixelAnimator.SOURCE_FRAMES[actor]
		if runtime_path == source_path:
			continue
		var source := load(source_path) as SpriteFrames
		var runtime := load(runtime_path) as SpriteFrames
		var factor := PixelAnimator.frames_scale(runtime)
		var on_screen := _art_scale(actor) / factor
		structure_ok = structure_ok and runtime.get_animation_names() == source.get_animation_names()
		var source_images := {}
		var runtime_images := {}
		for animation in source.get_animation_names():
			var count := source.get_frame_count(animation)
			structure_ok = structure_ok and runtime.get_frame_count(animation) == count and is_equal_approx(runtime.get_animation_speed(animation), source.get_animation_speed(animation)) and runtime.get_animation_loop(animation) == source.get_animation_loop(animation)
			for index in range(mini(count, runtime.get_frame_count(animation))):
				var original := _frame_image(source.get_frame_texture(animation, index), source_images)
				var converted := _frame_image(runtime.get_frame_texture(animation, index), runtime_images)
				size_ok = size_ok and absf(converted.get_width() / factor - original.get_width()) <= 1.0 / factor + 0.01 and absf(converted.get_height() / factor - original.get_height()) <= 1.0 / factor + 0.01
				var raw_bottom := _bottom(original)
				if factor < 1.0:
					original.resize(converted.get_width(), converted.get_height(), Image.INTERPOLATE_LANCZOS)
				var expected := _bottom(original)
				var actual := _bottom(converted)
				if expected < 0 or actual < 0:
					feet_ok = feet_ok and expected < 0 and actual < 0
					continue
				var screen := absf(actual - expected) * on_screen
				if screen > worst_screen:
					worst_screen = screen
					worst_actor = "%s %s/%d" % [actor, animation, index]
				if raw_bottom >= 0:
					worst_raw = maxf(worst_raw, absf(actual / factor - raw_bottom) * _art_scale(actor))
				feet_ok = feet_ok and absf(actual - expected) <= 1
	print("V083B_FEET worst=%.2f px at 960x540 (%s); vs full-size art worst=%.2f px" % [worst_screen, worst_actor, worst_raw])
	_check(structure_ok, "runtime frame sets keep every animation, frame count, speed and loop")
	_check(size_ok, "runtime frames keep the source canvas size (pivot unchanged)")
	_check(feet_ok, "every animation keeps its feet line after crop and packing (within 1 runtime px)")


## v0.8.3b flow field: 40 enemies, the player crossing the room. Rebuilds happen only on a cell
## change, and no frame spends more than 4 ms in pathfinding (desktop). Before v0.8.3b a rebuild
## ran every 0.25 s and took 5.6 ms median / 25 ms max on desktop.
func _flow_field() -> void:
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	main.auto_spawn = false
	root.add_child(main)
	await process_frame
	main.start_new_run(83002)
	main.arena.apply_room("open", "stone_ruins", 0)
	await physics_frame
	main.player.basic_sword.enabled = false
	main.player.gameplay_enabled = false
	var layout: RoomLayout = main.arena.layout
	var cells: Array[Vector2i] = []
	for y in range(RoomLayout.ROWS):
		for x in range(RoomLayout.COLUMNS):
			if layout.is_walkable(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	var normal_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	var types: Array = RoomTheme.NORMAL_ENEMIES["stone_ruins"]
	for index in range(40):
		var enemy := normal_scene.instantiate()
		enemy.visual_type = types[index % types.size()]
		enemy.position = RoomLayout.cell_center(cells[(index * 7) % cells.size()])
		main.add_child(enemy)
	await physics_frame
	var flow: FlowField = main.director.flow
	# Standing still: no rebuilds.
	var builds_before := flow.builds
	for frame in range(30):
		await physics_frame
	_check(flow.builds == builds_before, "flow field: no rebuild while the player stays in one cell")
	# Crossing the room: a new cell every other physics frame.
	flow.max_update_usec = 0
	var worst := 0
	var builds_start := flow.builds
	var path: Array[Vector2i] = []
	for x in range(1, RoomLayout.COLUMNS - 1):
		path.append(Vector2i(x, 2 + (x % 3)))
	for step in range(path.size() * 2):
		var cell: Vector2i = path[(step / 2) % path.size()]
		if layout.is_walkable(cell):
			main.player.global_position = ActorFeet.place(main.player, RoomLayout.cell_center(cell))
		await physics_frame
		worst = maxi(worst, flow.last_update_usec)
	var rebuilds := flow.builds - builds_start
	print("V083B_FLOW enemies=40 rebuilds=%d worst_update_ms=%.2f max_update_ms=%.2f" % [rebuilds, worst / 1000.0, flow.max_update_usec / 1000.0])
	_check(rebuilds > 10, "flow field: rebuilds follow the player's cell changes")
	_check(flow.max_update_usec <= 4000, "flow field: no frame over 4 ms in pathfinding with 40 enemies (worst %.2f ms)" % (flow.max_update_usec / 1000.0))
	# Budget: a forced tiny budget spreads one rebuild over several frames, and the old field
	# stays in use until the new one is swapped in.
	var old_distance := flow.distance
	flow.invalidate()
	flow._start_job(RoomLayout.world_to_cell(main.player.global_position))
	flow._step_job(0)
	var spread := flow._job_active and flow.distance == old_distance
	var calls := 1
	while flow._job_active and calls < 400:
		flow._step_job(0)
		calls += 1
	_check(spread and calls > 1 and not flow._job_active and flow.target_cell == RoomLayout.world_to_cell(main.player.global_position), "flow field: a rebuild can spread over frames and swaps in when finished (%d steps)" % calls)
	main.queue_free()
	await process_frame


func _art_scale(actor: String) -> float:
	var bosses: Dictionary = BossEnemy.PRODUCTION_SCALES
	if bosses.has(actor):
		return float(bosses[actor])
	var enemies: Dictionary = (load("res://scripts/melee_enemy.gd") as Script).get_script_constant_map()["PRODUCTION_SCALES"]
	return float(enemies.get(actor, 0.3))


func _cold_start() -> void:
	RunWarmup.wait_enabled = true
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	var start := Time.get_ticks_usec()
	root.add_child(main) # main._ready starts the background load
	_check(RunWarmup.started_msec >= 0, "the main scene starts the background warm-up")
	# Start a run in the same frame: room 1 is not loaded yet, so the run waits behind the black hold.
	var held: bool = main.select_character("warrior")
	main.auto_spawn = false
	# On desktop the background threads often finish room 1 while the main scene is still being
	# built; then the room starts at once. The hold itself is tested below (hold_loading).
	_check(held and main.run_state in ["transition", "spawning"], "run start enters room 1 or waits behind the black hold")
	var worst_frame := 0.0
	var last := Time.get_ticks_usec()
	while main.run_state == "transition" and Time.get_ticks_usec() - start < 60000000:
		await process_frame
		var now := Time.get_ticks_usec()
		worst_frame = maxf(worst_frame, (now - last) / 1000.0)
		last = now
	var room_ready_ms := (Time.get_ticks_usec() - start) / 1000.0
	_check(main.run_state == "spawning", "room 1 is entered once its frames are loaded")
	var all_effects: Array[String] = []
	for key in RunWarmup.BOSS_FX_THEMES.keys() + ["astral_blinker"]:
		all_effects.append_array(RunWarmup.effect_paths(String(key)))
	var all_needs := {"actors": RunWarmup.all_actors(), "effects": all_effects}
	while not RunWarmup.is_ready(all_needs) and Time.get_ticks_usec() - start < 120000000:
		await process_frame
		var now := Time.get_ticks_usec()
		worst_frame = maxf(worst_frame, (now - last) / 1000.0)
		last = now
	var all_ready_ms := (Time.get_ticks_usec() - start) / 1000.0
	_check(RunWarmup.is_ready(all_needs), "every actor and effect finishes loading in the background")
	print("V083B_COLD room1_ready_ms=%.0f all_actors_ms=%.0f hold_ms=%d worst_loading_frame_ms=%.1f" % [room_ready_ms, all_ready_ms, main.m3_interface.last_hold_msec, worst_frame])
	_check(worst_frame <= 100.0, "background loading keeps main-thread frames short (worst %.1f ms)" % worst_frame)
	# First spawn of every enemy type and boss: one frame each.
	main.clear_enemies()
	main.player.basic_sword.enabled = false
	var normal_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	var boss_scene := load("res://scenes/enemies/boss_enemy.tscn") as PackedScene
	var worst_spawn := 0.0
	var probe := FrameProbe.new()
	probe.attach(main)
	# Flow field work is measured on its own (_flow_field), so it is paused here.
	main.director.set_physics_process(false)
	var worst_name := ""
	for theme in RoomTheme.IDS:
		var spawns: Array = []
		for actor in RoomTheme.NORMAL_ENEMIES[String(theme)]:
			spawns.append(["normal", String(actor)])
		spawns.append(["mini", String(theme)])
		spawns.append(["final", String(theme)])
		for spawn in spawns:
			await process_frame
			var t0 := Time.get_ticks_usec()
			var enemy: Node2D
			if spawn[0] == "normal":
				# Same as the game: a pooled enemy when the pool has one (pre-filled at hero select).
				enemy = NodePool.take("enemy") as Node2D
				if enemy == null:
					enemy = normal_scene.instantiate()
				enemy.visual_type = spawn[1]
			else:
				enemy = boss_scene.instantiate()
				enemy.boss_kind = spawn[0]
				enemy.theme_id = spawn[1]
			enemy.position = main.player.position + Vector2(260, 0)
			main.add_child(enemy)
			var setup := (Time.get_ticks_usec() - t0) / 1000.0
			probe.reset()
			await physics_frame
			await process_frame
			await process_frame
			# Work in the spawn frame: the spawn itself plus the engine's process and physics work of
			# the next frame, timed by probes that run first and last (wall time in headless also
			# counts OS sleep jitter of about 15 ms, which is not work).
			var next_frame := probe.work_ms()
			var ms := setup + next_frame
			var label := "%s %s" % spawn
			print("V083B_SPAWN_ONE %s %.1f ms (spawn %.1f + frame work %.1f)" % [label, ms, setup, next_frame])
			if ms > worst_spawn:
				worst_spawn = ms
				worst_name = label
			enemy.queue_free()
	print("V083B_SPAWN worst_first_spawn_frame_ms=%.1f (%s)" % [worst_spawn, worst_name])
	_check(worst_spawn <= SPAWN_FRAME_LIMIT_MS, "no first-spawn frame over 25 ms (worst %.1f ms, %s)" % [worst_spawn, worst_name])
	# The black hold: waits for loading, shows the indicator only after 0.5 s, then continues.
	var ui = main.m3_interface
	var hold_start := Time.get_ticks_msec()
	var done := [false]
	ui.hold_loading(func() -> bool: return Time.get_ticks_msec() - hold_start >= 800, func() -> void: done[0] = true)
	await create_timer(0.25).timeout
	var label: Label = ui.find_child("LoadingLabel", true, false)
	var early_hidden := label == null or not label.visible
	await create_timer(0.35).timeout
	label = ui.find_child("LoadingLabel", true, false)
	var later_shown := label != null and label.visible and label.text != "hud.loading"
	await create_timer(0.4).timeout
	_check(early_hidden and later_shown and done[0] and not label.visible and ui.last_hold_msec >= 700, "loading hold: indicator only after 0.5 s, then the room continues")
	main.queue_free()
	await process_frame
	RunWarmup.wait_enabled = DisplayServer.get_name() != "headless"


## Times one frame's process and physics work with nodes that run first and last.
class FrameProbe:
	var first_process := Probe.new()
	var last_process := Probe.new()
	var spans: Dictionary = {}

	func attach(parent: Node) -> void:
		first_process.process_priority = -1000000
		first_process.process_physics_priority = -1000000
		last_process.process_priority = 1000000
		last_process.process_physics_priority = 1000000
		first_process.process_mode = Node.PROCESS_MODE_ALWAYS
		last_process.process_mode = Node.PROCESS_MODE_ALWAYS
		parent.get_tree().root.add_child(first_process)
		parent.get_tree().root.add_child(last_process)

	func reset() -> void:
		first_process.stamps.clear()
		last_process.stamps.clear()

	## Process and physics work of the first full frame after reset().
	func work_ms() -> float:
		var total := 0.0
		for kind in ["process", "physics"]:
			if first_process.stamps.has(kind) and last_process.stamps.has(kind):
				total += maxf(0.0, (last_process.stamps[kind] - first_process.stamps[kind]) / 1000.0)
		return total


class Probe extends Node:
	var stamps: Dictionary = {}

	func _process(_delta: float) -> void:
		if not stamps.has("process"):
			stamps["process"] = Time.get_ticks_usec()

	func _physics_process(_delta: float) -> void:
		if not stamps.has("physics"):
			stamps["physics"] = Time.get_ticks_usec()
