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
		"scrap_walker": ["scrap_walker", Vector2(448, 288), 4, 0.18, Vector2(68, 46)],
		"flame_turret": ["flame_turret", Vector2(448, 288), 4, 0.18, Vector2(68, 42)],
		"saw_crawler": ["saw_crawler_quad", Vector2(448, 288), 4, 0.17, Vector2(70, 42)],
		"steam_juggernaut": ["steam_juggernaut_hammer", Vector2(448, 288), 4, 0.44, Vector2(202, 104)],
		"forge_lord": ["molten_forge_lord", Vector2(448, 288), 4, 0.78, Vector2(350, 184)],
	}
	for actor_id in specs:
		var spec: Array = specs[actor_id]
		var folder: String = spec[0]
		var resource := load("res://assets/pixel/m57/%s/%s_sprite_frames.tres" % [folder, folder]) as SpriteFrames
		var complete := resource != null and resource.get_animation_names().size() == 20
		var changing := true
		var loops := true
		if resource != null:
			for state in ["idle", "walk", "attack", "hurt", "death"]:
				for direction in ["down", "left", "right", "up"]:
					var name: String = state + "_" + direction
					complete = complete and resource.has_animation(name) and resource.get_frame_count(name) == spec[2]
					if not complete:
						continue
					loops = loops and resource.get_animation_loop(name) == (state in ["idle", "walk"])
					var first: Texture2D = resource.get_frame_texture(name, 0)
					var last: Texture2D = resource.get_frame_texture(name, spec[2] - 1)
					complete = complete and first.get_size() == spec[1] and last.get_size() == spec[1]
					changing = changing and first.get_image().get_data() != last.get_image().get_data()
		_check(complete, actor_id + " imports all real frames at source size")
		_check(changing and loops, actor_id + " animates every state/direction with valid looping")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await physics_frame
	scene.start_new_run(57300)
	scene.clear_enemies()
	scene.player.position = Vector2(300, 270)
	scene.player.basic_sword.enabled = false
	var normal_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	for actor_id in ["scrap_walker", "flame_turret", "saw_crawler"]:
		var enemy := normal_scene.instantiate()
		enemy.visual_type = actor_id
		enemy.position = scene.player.position + Vector2(300, 0)
		scene.add_child(enemy)
		enemy.set_physics_process(false)
		await physics_frame
		_check(is_equal_approx(enemy.pixel_animator.art_scale.x, float(specs[actor_id][3])) and (enemy.collision_shape.shape as RectangleShape2D).size == ActorFeet.BOX.enemy and (enemy.hurtbox.collision_shape.shape as RectangleShape2D).size == specs[actor_id][4] and enemy.hurtbox.position.y == enemy.pixel_animator.position.y, actor_id + " scale and hurtbox fit art while body collision stays unchanged")
		var facings := true
		for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			enemy.pixel_animator.set_motion("walk", vector)
			facings = facings and enemy.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
		_check(facings, actor_id + " selects four movement facings")
		enemy.position = scene.player.position + Vector2(38, 0)
		enemy.pixel_animator.set_motion("idle", Vector2.LEFT)
		scene.player.health._invincibility_remaining = 0.0
		var before: float = scene.player.health.current_health
		enemy._attack_cooldown_remaining = 0.0
		enemy._physics_process(0.016)
		_check(scene.player.health.current_health == before and enemy.pixel_animator.animation == "attack_left", actor_id + " telegraphs hit before damage")
		await create_timer(0.18).timeout
		_check(scene.player.health.current_health < before and enemy.pixel_animator.frame >= 2, actor_id + " applies one hit at visible contact frame")
		var after: float = scene.player.health.current_health
		await create_timer(0.13).timeout
		_check(scene.player.health.current_health == after, actor_id + " does not duplicate a hit")
		enemy.health._invincibility_remaining = 0.0
		_check(enemy.take_damage(1.0) and enemy.pixel_animator.animation == "hurt_left", actor_id + " plays hurt")
		enemy.health._invincibility_remaining = 0.0
		var defeats := [0]
		enemy.defeated.connect(func(_ignored: Node) -> void: defeats[0] += 1)
		_check(enemy.take_damage(999.0) and enemy.pixel_animator.animation == "death_left", actor_id + " plays death")
		await create_timer(0.43).timeout
		_check(is_instance_valid(enemy) and enemy.pixel_animator.frame >= specs[actor_id][2] - 1 and defeats[0] == 1, actor_id + " death finishes before one defeat event cleanup")
		await create_timer(0.09).timeout
	var boss_scene := load("res://scenes/enemies/boss_enemy.tscn") as PackedScene
	for kind in ["mini", "final"]:
		var boss := boss_scene.instantiate() as BossEnemy
		boss.boss_kind = kind
		boss.theme_id = "forged_remnants"
		boss.position = Vector2(580, 270)
		scene.add_child(boss)
		boss.set_physics_process(false)
		await physics_frame
		var actor_id: String = "steam_juggernaut" if kind == "mini" else "forge_lord"
		_check(boss.pixel_animator.actor_id == actor_id and is_equal_approx(boss.pixel_animator.art_scale.x, float(specs[actor_id][3])) and (boss.hurtbox.collision_shape.shape as RectangleShape2D).size == specs[actor_id][4] and boss.hurtbox.position.y == boss.pixel_animator.position.y, actor_id + " uses production art with adjusted receiving bounds")
		var facings := true
		for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			boss.pixel_animator.set_motion("walk", vector)
			facings = facings and boss.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
		_check(facings, actor_id + " faces four directions")
		boss.pixel_animator.set_motion("dash", Vector2.LEFT)
		_check(boss.pixel_animator.animation == "walk_left", actor_id + " charge maps to real walk frames")
		boss._facing = Vector2.LEFT
		# v0.8.3: the shared charge / area attacks became per-boss skills; the same frames play.
		boss.start_charge(Vector2.LEFT, 100.0, 430.0)
		_check(boss.pixel_animator.animation == "attack_left" and boss._charge_remaining > 0.0, actor_id + " charge skills use the attack frames")
		boss._charge_remaining = 0.0
		boss.play_attack_pose()
		_check(boss.pixel_animator.animation == "attack_left", actor_id + " area skills use the attack frames")
		if kind == "final":
			boss.health._invincibility_remaining = 0.0
			boss.take_damage(boss.health.max_health * 0.45)
			_check(boss.phase == 2, "Forge Lord reaches phase two below 60% HP (v0.8.3)")
		boss.health._invincibility_remaining = 0.0
		var defeats := [0]
		boss.defeated.connect(func(_ignored: Node) -> void: defeats[0] += 1)
		boss.take_damage(boss.health.max_health * 2.0)
		await create_timer(0.49).timeout
		_check(is_instance_valid(boss) and boss.pixel_animator.frame >= 3 and defeats[0] == 1, actor_id + " death finishes before one reward event cleanup")
		await create_timer(0.08).timeout
	var spore := normal_scene.instantiate()
	spore.visual_type = "sporeling"
	scene.add_child(spore)
	_check(spore.pixel_animator.sprite_frames.get_animation_names().size() == 20 and is_equal_approx(spore.pixel_animator.art_scale.x, 0.72), "Spore Puff integration remains intact")
	spore.queue_free()
	var stone := normal_scene.instantiate()
	stone.visual_type = "stone_sentinel"
	scene.add_child(stone)
	_check(stone.pixel_animator.sprite_frames.get_animation_names().size() == 20 and is_equal_approx(stone.pixel_animator.art_scale.x, 0.32), "Stonebound integration remains intact")
	stone.queue_free()
	var arcane := normal_scene.instantiate()
	arcane.visual_type = "arcane_wisp"
	scene.add_child(arcane)
	_check(arcane.pixel_animator.sprite_frames.get_animation_names().size() == 20 and is_equal_approx(arcane.pixel_animator.art_scale.x, 0.26), "Arcane Echo integration remains intact")
	arcane.queue_free()
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
