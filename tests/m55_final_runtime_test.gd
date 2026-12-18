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
	var actors: Array[String] = ["warrior", "archer"]
	for theme in RoomTheme.IDS:
		for actor in RoomTheme.NORMAL_ENEMIES[String(theme)]:
			actors.append(String(actor))
		actors.append(RoomTheme.boss(String(theme), false))
		actors.append(RoomTheme.boss(String(theme), true))
	var actor_ids: Dictionary = {}
	for actor in actors:
		actor_ids[actor] = true
	check(actors.size() == 22 and actor_ids.size() == 22, "two playable actors and twenty distinct themed actor sheets mapped")
	var valid_sheets := 0
	var valid_rows := 0
	var invalid_rows: Array[String] = []
	for actor in actors:
		var texture := load("res://assets/pixel/%s.png" % actor) as Texture2D
		if texture == null or texture.get_size() != Vector2(128, 768):
			continue
		valid_sheets += 1
		var image := texture.get_image()
		for row in range(24):
			var hashes: Dictionary = {}
			var good := true
			for frame in range(4):
				var region := image.get_region(Rect2i(frame * 32, row * 32, 32, 32))
				var bounds := region.get_used_rect()
				good = good and bounds.size.x > 0 and bounds.size.y > 0 and bounds.position.x >= 1 and bounds.position.y >= 0 and bounds.end.x <= 32 and bounds.end.y <= 32
				hashes[hash(region.get_data())] = true
				good = good and region.get_pixel(0, 0).a == 0.0
			if good and hashes.size() == 4:
				valid_rows += 1
			else:
				invalid_rows.append("%s row %d unique=%d" % [actor, row, hashes.size()])
	check(valid_sheets == 22, "all 22 production sheets are 128x768 RGBA atlases")
	check(valid_rows == 22 * 24, "all 528 animation rows have four nonempty distinct 32px poses: %s" % str(invalid_rows.slice(0, 5)))
	for name in GameAudio.SFX + ["ambience"]:
		var stream := load("res://assets/audio/%s.wav" % name) as AudioStream
		check(stream != null and stream.get_length() > 0.06, "%s original WAV imports" % name)
	var vfx := (load("res://assets/pixel/combat_vfx.png") as Texture2D).get_image()
	check(vfx.get_size() == Vector2i(192, 32), "six-cell combat VFX atlas preserves index compatibility")
	var previous_volume := GameAudio.volume
	M55UiKit.set_sound_volume(0.35)
	M55UiKit.read_settings()
	check(is_equal_approx(GameAudio.volume, 0.35), "sound volume persists through existing Settings config")
	check(GameAudio.SFX.size() == 9 and root.get_node_or_null("GameAudio") == null, "audio routes nine events without creating players in headless mode")
	M55UiKit.set_sound_volume(previous_volume)
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	scene.start_new_run(61550)
	scene.m3_interface.show_pause_menu()
	scene.m3_interface.show_settings()
	check(scene.m3_interface.panel.visible and scene.m3_interface.panel.find_child("SoundVolume", true, false) != null, "in-run Settings exposes persistent sound volume")
	scene.m3_interface.force_close()
	check(not paused and scene.player._touch_vector == Vector2.ZERO, "audio Settings closes without stuck movement input")
	check(scene.player.pixel_animator.sprite_frames.get_animation_names().size() == 24, "playable Idle/Walk/Attack/Hurt/Dash/Death use four directions")
	check(scene.player.pixel_animator.sprite_frames.get_animation_speed("attack_right") >= 14.0, "attack sequence fits existing trigger duration")
	var roster_valid := true
	for theme in RoomTheme.IDS:
		scene.clear_enemies()
		await process_frame
		scene.dungeon[0]["theme"] = String(theme)
		scene.current_room_index = 0
		scene._enter_current_room()
		var room: Dictionary = scene.get_current_room()
		for index in range(3):
			scene._spawn_room_enemy(room)
		var visible_roster: Dictionary = {}
		for enemy in get_nodes_in_group("enemies"):
			visible_roster[enemy.pixel_animator.actor_id] = true
		roster_valid = roster_valid and visible_roster.size() == 3
		for actor in RoomTheme.NORMAL_ENEMIES[String(theme)]:
			roster_valid = roster_valid and visible_roster.has(String(actor))
		for is_final in [false, true]:
			var boss := (scene.boss_scene as PackedScene).instantiate() as BossEnemy
			boss.theme_id = String(theme)
			boss.boss_kind = "final" if is_final else "mini"
			scene.add_child(boss)
			roster_valid = roster_valid and boss.pixel_animator.actor_id == RoomTheme.boss(String(theme), is_final)
			boss.queue_free()
		await process_frame
	check(roster_valid, "each theme spawns three matching normals and both boss visuals")
	scene.clear_enemies()
	await process_frame
	var damage_target := (scene.enemy_scene as PackedScene).instantiate()
	damage_target.visual_type = RoomTheme.normal_enemy("stone_ruins", 0)
	scene.add_child(damage_target)
	var before_hp: float = damage_target.health.current_health
	var first_hit: bool = damage_target.take_damage(5.0)
	var duplicate_hit: bool = damage_target.take_damage(5.0)
	check(first_hit and not duplicate_hit and is_equal_approx(damage_target.health.current_health, before_hp - 5.0), "themed enemy still rejects duplicate damage inside invincibility")
	damage_target.queue_free()
	await process_frame
	var completed := 0
	for seed in range(61550, 61560):
		scene.start_new_run(seed)
		var room_count: int = scene.dungeon.size()
		var valid := room_count == 12  # v0.7: 12-room path run
		for index in range(room_count):
			valid = valid and scene.arena.theme_id == String(scene.get_current_room().theme)
			scene.debug_defeat_room_enemies()
			if index < room_count - 1:
				scene.debug_enter_exit()
				await process_frame
		completed += int(valid and scene.run_state == "victory")
	check(completed == 10, "ten seeded themed dungeon runs reach Victory")
	scene.queue_free()
	await process_frame
	var audio_service := root.get_node_or_null("GameAudio")
	if audio_service != null:
		audio_service.queue_free()
		await process_frame
	print("RESULT: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
