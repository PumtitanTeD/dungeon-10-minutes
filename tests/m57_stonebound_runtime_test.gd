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
	var specs := {
		"stone_golem": ["shard_stalker", Vector2(256, 256), 8, 0.145, Vector2(32, 42)],
		"stone_sentinel": ["stone_juggernaut", Vector2(192, 192), 8, 0.32, Vector2(56, 56)],
		"stone_crawler": ["crystal_beetle", Vector2(256, 256), 8, 0.175, Vector2(46, 44)],
		"temple_colossus": ["cathedral_devourer", Vector2(448, 288), 4, 0.51, Vector2(224, 136)],
	}
	for actor_id in specs:
		var spec: Array = specs[actor_id]
		var folder: String = spec[0]
		var resource := load("res://assets/pixel/m57/%s/%s_sprite_frames.tres" % [folder, folder]) as SpriteFrames
		var complete := resource != null and resource.get_animation_names().size() == 20
		var animated := true
		if resource != null:
			for state in ["idle", "walk", "attack", "hurt", "death"]:
				for direction in ["down", "left", "right", "up"]:
					var name: String = state + "_" + direction
					complete = complete and resource.has_animation(name) and resource.get_frame_count(name) == spec[2]
					if not complete:
						continue
					var hashes := []
					for index in range(spec[2]):
						var texture: Texture2D = resource.get_frame_texture(name, index)
						complete = complete and texture != null and texture.get_size() == spec[1]
						if texture != null:
							hashes.append(hash(texture.get_image().get_data()))
					animated = animated and hashes.size() == spec[2] and hashes[0] != hashes[-1]
		_check(complete, actor_id + " imports all 4 facings and 5 actions at correct frame size")
		_check(animated, actor_id + " has changing first and last frames in every action/facing")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await physics_frame
	scene.start_new_run(57120)
	scene.clear_enemies()
	scene.player.position = Vector2(300, 270)
	scene.player.basic_sword.enabled = false
	var normal_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	for actor_id in ["stone_golem", "stone_sentinel", "stone_crawler"]:
		var enemy := normal_scene.instantiate()
		enemy.visual_type = actor_id
		enemy.position = scene.player.position + Vector2(300, 0)
		scene.add_child(enemy)
		enemy.set_physics_process(false)
		await physics_frame
		_check(is_equal_approx(enemy.pixel_animator.art_scale.x, float(specs[actor_id][3])) and (enemy.collision_shape.shape as RectangleShape2D).size == ActorFeet.BOX.enemy and (enemy.hurtbox.collision_shape.shape as RectangleShape2D).size == specs[actor_id][4], actor_id + " keeps body and expected damage-receiving bounds")
		var facing_ok := true
		for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			enemy.pixel_animator.set_motion("walk", vector)
			facing_ok = facing_ok and enemy.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
		_check(facing_ok, actor_id + " selects all four movement directions")
		enemy.position = scene.player.position + Vector2(38, 0)
		enemy.pixel_animator.set_motion("idle", Vector2.LEFT)
		scene.player.health._invincibility_remaining = 0.0
		var hp_before: float = scene.player.health.current_health
		enemy._attack_cooldown_remaining = 0.0
		enemy._physics_process(0.016)
		_check(scene.player.health.current_health == hp_before and enemy.pixel_animator.animation == "attack_left", actor_id + " winds up before hit")
		await create_timer(0.145).timeout
		_check(scene.player.health.current_health < hp_before and enemy.pixel_animator.frame >= 3, actor_id + " lands one hit at visible attack frame")
		var hp_after: float = scene.player.health.current_health
		await create_timer(0.13).timeout
		_check(scene.player.health.current_health == hp_after, actor_id + " attack does not duplicate damage")
		enemy.health._invincibility_remaining = 0.0
		_check(enemy.take_damage(1.0) and enemy.pixel_animator.animation == "hurt_left", actor_id + " plays hurt")
		enemy.health._invincibility_remaining = 0.0
		var defeats := [0]
		enemy.defeated.connect(func(_ignored: Node) -> void: defeats[0] += 1)
		_check(enemy.take_damage(999.0) and enemy.pixel_animator.animation == "death_left", actor_id + " plays death")
		await create_timer(0.43).timeout
		_check(is_instance_valid(enemy) and enemy.pixel_animator.frame >= 7 and defeats[0] == 1, actor_id + " death completes before one defeat event cleanup")
		await create_timer(0.09).timeout
	var boss := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate() as BossEnemy
	boss.boss_kind = "final"
	boss.theme_id = "stone_ruins"
	boss.position = Vector2(580, 270)
	scene.add_child(boss)
	boss.set_physics_process(false)
	await physics_frame
	_check(boss.pixel_animator.actor_id == "temple_colossus" and is_equal_approx(boss.pixel_animator.art_scale.x, 0.51) and (boss.hurtbox.collision_shape.shape as RectangleShape2D).size == Vector2(224, 136), "Temple Colossus uses Cathedral art with receiving bounds aligned to larger visual")
	var boss_facing_ok := true
	for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		boss.pixel_animator.set_motion("walk", vector)
		boss_facing_ok = boss_facing_ok and boss.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
	_check(boss_facing_ok, "Temple Colossus faces four directions")
	boss.pixel_animator.set_motion("dash", Vector2.LEFT)
	_check(boss.pixel_animator.animation == "walk_left", "boss charge uses a valid movement animation")
	boss._facing = Vector2.LEFT
	# v0.8.3: the shared charge / area attacks became per-boss skills; the same frames play.
	boss.start_charge(Vector2.LEFT, 100.0, 430.0)
	_check(boss.pixel_animator.animation == "attack_left" and boss._charge_remaining > 0.0, "charge skills use the attack animation")
	boss._charge_remaining = 0.0
	boss.play_attack_pose()
	_check(boss.pixel_animator.animation == "attack_left", "area skills use the attack animation")
	boss.health._invincibility_remaining = 0.0
	boss.take_damage(boss.health.max_health * 0.45)
	_check(boss.phase == 2, "Temple Colossus enters phase two below 60% HP (v0.8.3)")
	boss.health._invincibility_remaining = 0.0
	var boss_defeats := [0]
	boss.defeated.connect(func(_ignored: Node) -> void: boss_defeats[0] += 1)
	boss.take_damage(boss.health.max_health * 2.0)
	await create_timer(0.49).timeout
	_check(is_instance_valid(boss) and boss.pixel_animator.frame >= 3 and boss_defeats[0] == 1, "Temple Colossus death completes before single reward event cleanup")
	await create_timer(0.08).timeout
	_check(not is_instance_valid(boss), "Temple Colossus despawns after playback")
	var guardian := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate() as BossEnemy
	guardian.boss_kind = "mini"
	guardian.theme_id = "stone_ruins"
	scene.add_child(guardian)
	_check(guardian.pixel_animator.actor_id == "stone_guardian" and guardian.pixel_animator.sprite_frames.get_animation_names().size() == 20 and is_equal_approx(guardian.pixel_animator.art_scale.x, 0.58), "Ancient Guardian uses Runic Knight production frames")
	guardian.queue_free()
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
