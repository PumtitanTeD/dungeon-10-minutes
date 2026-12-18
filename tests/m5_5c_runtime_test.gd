extends SceneTree

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func _run() -> void:
	var generator := DungeonGenerator.new()
	check(RoomTheme.IDS.size() == 4, "four authored environment themes exist")
	var unique_pixels: Dictionary = {}
	for theme in RoomTheme.IDS:
		var texture := RoomTheme.atlas(theme)
		var image := texture.get_image()
		check(image.get_size() == Vector2i(512, 32), "%s is a sixteen-cell 32px atlas" % theme)
		check(image.get_pixel(8, 8).a > 0.99 and image.get_pixel(9 * 32 + 16, 8).a > 0.0, "%s has floor and visible art props" % theme)
		unique_pixels[image.get_pixel(8, 8).to_html()] = true
	check(unique_pixels.size() == 4, "themes have distinct floor artwork")
	var first := generator.generate(71234)
	check(first == generator.generate(71234), "same seed reproduces theme sequence")
	var coverage: Dictionary = {}
	for room in first:
		coverage[room.theme] = true
	check(coverage.size() == 4, "one route includes all four themes")
	check(first[5].type == "mini_boss" and first[-1].type == "final_boss", "themed route preserves both bosses (rooms 6 and 12)")

	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	scene.start_new_run(71234)
	# v0.8.4 adds liquid, centrepiece and prop collision layers, the map runtime and lighting; v0.8.5b the Y-sorted TallSprites node.
	check(scene.arena.get_child_count() == 19, "three art layers, wall, pit, liquid, centrepiece and prop collision layers, four outer walls, four ambient sprites, map runtime, lighting and tall sprites")
	var wall_count := 0
	for child in scene.arena.get_children():
		if child is StaticBody2D:
			wall_count += 1
	check(wall_count == 4 and scene.arena.get_node("InsetCollisions").get_child_count() == scene.arena.layout.merged_rects("#").size() and scene.arena.get_node("DecorLayer").get_child_count() == 0, "four outer walls and the layout's merged wall rectangles keep decoration noncolliding")
	for theme in RoomTheme.IDS:
		scene.arena.apply_room("cross", theme)
		scene.exit_portal.set_theme(theme)
		check(scene.arena.theme_id == theme and scene.exit_portal.theme_id == theme and scene.arena.get_node("FloorLayer").theme_id == theme, "%s updates layered floor and door" % theme)
		scene.exit_portal.set_unlocked(true)
		check(scene.exit_portal.unlocked, "%s exit opens" % theme)
		scene.exit_portal.set_unlocked(false)
		check(not scene.exit_portal.unlocked, "%s exit closes" % theme)
	var completed := 0
	for seed in range(42000, 42010):
		scene.start_new_run(seed)
		var room_count: int = scene.dungeon.size()
		var valid := room_count == 12
		for room_index in range(room_count):
			valid = valid and scene.arena.theme_id == String(scene.get_current_room().theme)
			valid = valid and scene.exit_portal.theme_id == scene.arena.theme_id
			scene.debug_defeat_room_enemies()
			if room_index < room_count - 1:
				# v0.7: the exit opens after a path card; debug_enter_exit picks one.
				valid = valid and scene.run_state == "cleared"
				scene.debug_enter_exit()
				await process_frame
		completed += int(valid and scene.run_state == "victory" and scene.current_room_index == room_count - 1)
	check(completed == 10, "ten complete seeded themed runs reach Victory without transition softlocks")
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
