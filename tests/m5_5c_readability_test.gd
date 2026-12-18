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


func _luma(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722


func _run() -> void:
	for theme in RoomTheme.IDS:
		var image := RoomTheme.atlas(theme).get_image()
		var minimum := 1.0
		var maximum := 0.0
		for y in range(32):
			for x in range(32):
				var value := _luma(image.get_pixel(x, y))
				minimum = minf(minimum, value)
				maximum = maxf(maximum, value)
		check(maximum - minimum < 0.10, "%s center floor has restrained value contrast" % theme)
		check(_luma(image.get_pixel(9 * 32 + 16, 8)) > minimum, "%s edge prop retains light detail" % theme)
	for actor in ["warrior", "archer", "bone_knight", "ember_slime", "arcane_sentinel", "mini_boss", "final_boss"]:
		var image := (load("res://assets/pixel/%s.png" % actor) as Texture2D).get_image()
		var outline_pixels := 0
		for y in range(32):
			for x in range(32):
				var color := image.get_pixel(x, y)
				if color.a > 0.9 and color.r < 0.06 and color.g < 0.11 and color.b < 0.15:
					outline_pixels += 1
		check(image.get_size() == Vector2i(128, 768) and outline_pixels > 12, "%s keeps 32px frames and a restrained dark silhouette" % actor)
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	scene.start_new_run(72931)
	var ambient_quiet := true
	for sprite in scene.arena._ambient:
		ambient_quiet = ambient_quiet and sprite.modulate.a < 0.08
	check(ambient_quiet, "ambient lights remain below combat contrast")
	var placed := 0
	for index in range(20):
		var enemy := (scene.enemy_scene as PackedScene).instantiate()
		enemy.visual_type = ["bone_knight", "ember_slime", "arcane_sentinel"][index % 3]
		enemy.position = Vector2(380 + (index % 5) * 69, 135 + (index / 5) * 80)
		scene.add_child(enemy)
		placed += int(enemy.is_inside_tree())
	await physics_frame
	check(placed == 20 and scene.player.is_combat_active(), "dense 20-enemy room remains live with active player")
	check(scene.arena.get_node("DecorLayer").get_child_count() == 0, "edge decoration does not obstruct dense combat")
	scene.clear_enemies()
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
