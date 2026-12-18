extends SceneTree

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		printerr("FAIL ", label)


func _run() -> void:
	var frames := load("res://assets/pixel/m57/runic_knight/runic_knight_sprite_frames.tres") as SpriteFrames
	_check(frames != null and frames.get_animation_names().size() == 20, "Runic Knight imports twenty animations")
	if frames == null:
		quit(1)
		return
	for state in ["idle", "walk", "attack", "hurt", "death"]:
		for direction in ["down", "left", "right", "up"]:
			var name: String = state + "_" + direction
			var valid := frames.has_animation(name) and frames.get_frame_count(name) == 8
			if valid:
				var first: Texture2D = frames.get_frame_texture(name, 0)
				var last: Texture2D = frames.get_frame_texture(name, 7)
				valid = first.get_size() == Vector2(256, 256) and last.get_size() == Vector2(256, 256)
				valid = valid and first.get_image().get_pixel(0, 0).a == 0.0
				valid = valid and first.get_image().get_data() != last.get_image().get_data()
				valid = valid and frames.get_animation_loop(name) == (state in ["idle", "walk"])
			_check(valid, name + " has eight distinct transparent frames and correct looping")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await physics_frame
	scene.start_new_run(57401)
	scene.clear_enemies()
	scene.player.position = Vector2(300, 270)
	scene.player.basic_sword.enabled = false
	var boss := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate() as BossEnemy
	boss.boss_kind = "mini"
	boss.theme_id = "stone_ruins"
	boss.position = Vector2(560, 270)
	scene.add_child(boss)
	boss.set_physics_process(false)
	await physics_frame
	_check(boss.pixel_animator.actor_id == "stone_guardian" and is_equal_approx(boss.pixel_animator.art_scale.x, 0.58), "Ancient Guardian shows Runic Knight at approved larger scale")
	_check((boss.hurtbox.collision_shape.shape as RectangleShape2D).size == Vector2(142, 142) and boss.hurtbox.position.y == -24.0 and (boss.collision_shape.shape as RectangleShape2D).size == ActorFeet.BOX.boss, "larger visual hurtbox aligns while movement body stays unchanged")
	_check(boss.health.max_health == GameData.boss_skills().value(boss.boss_id + ".hp") and boss.move_speed == 66.0, "mini boss HP comes from boss.<id>.hp (v0.8.3) and its speed is unchanged")
	var facings := true
	for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		boss.pixel_animator.set_motion("walk", vector)
		facings = facings and boss.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
	_check(facings, "four facing directions play")
	boss._facing = Vector2.LEFT
	# v0.8.3: the shared charge / area attacks became per-boss skills; the same frames play.
	boss.start_charge(Vector2.LEFT, 100.0, 430.0)
	_check(boss.pixel_animator.animation == "attack_left" and boss._charge_remaining > 0.0, "charge uses Runic Knight attack frames")
	boss._charge_remaining = 0.0
	boss.play_attack_pose()
	_check(boss.pixel_animator.animation == "attack_left", "area skills use the attack animation")
	boss.health._invincibility_remaining = 0.0
	_check(boss.take_damage(1.0) and boss.pixel_animator.animation == "hurt_left", "hurt playback responds to damage")
	boss.health._invincibility_remaining = 0.0
	var defeats := [0]
	boss.defeated.connect(func(_ignored: Node) -> void: defeats[0] += 1)
	_check(boss.take_damage(boss.health.max_health * 2.0) and boss.pixel_animator.animation == "death_left", "death playback begins on lethal damage")
	await create_timer(0.49).timeout
	_check(is_instance_valid(boss) and boss.pixel_animator.frame >= 7 and defeats[0] == 1, "eight death frames finish before one defeat event cleanup")
	await create_timer(0.08).timeout
	_check(not is_instance_valid(boss), "boss despawns after death playback")
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
