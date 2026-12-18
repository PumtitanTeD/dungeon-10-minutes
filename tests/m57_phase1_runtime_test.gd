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
	var resource := load("res://assets/pixel/m57/spore_puff/animations.tres") as SpriteFrames
	_check(resource != null and resource.get_animation_names().size() == 20, "Spore Puff has 20 Godot actions/facings")
	if resource == null:
		quit(1)
		return
	var cells_valid := true
	var loops_valid := true
	var frame_total := 0
	for state in ["idle", "walk", "attack", "hurt", "death"]:
		var count: int = {"idle": 4, "walk": 8, "attack": 8, "hurt": 4, "death": 8}[state]
		for direction in ["down", "up", "left", "right"]:
			var animation: String = state + "_" + direction
			cells_valid = cells_valid and resource.has_animation(animation) and resource.get_frame_count(animation) == count
			loops_valid = loops_valid and resource.get_animation_loop(animation) == (state in ["idle", "walk"])
			for frame in range(count):
				var atlas := resource.get_frame_texture(animation, frame) as AtlasTexture
				cells_valid = cells_valid and atlas != null and atlas.region.size == Vector2(64, 64)
				frame_total += 1
	_check(cells_valid and frame_total == 128, "all 128 RGBA cells are reachable at native 64px size")
	_check(loops_valid, "only idle and walk loop; attack, hurt and death play once")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await physics_frame
	scene.start_new_run(57101)
	scene.clear_enemies()
	scene.player.position = Vector2(300, 270)
	scene.player.basic_sword.enabled = false
	var normal_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	var enemy := normal_scene.instantiate()
	enemy.visual_type = "sporeling"
	enemy.position = scene.player.position + Vector2(300, 0)
	scene.add_child(enemy)
	enemy.set_physics_process(false)
	await physics_frame
	_check(enemy.pixel_animator.sprite_frames == resource and enemy.pixel_animator.animation == "idle_down", "Sporeling scene uses the production resource")
	_check(is_equal_approx(enemy.pixel_animator.art_scale.x, 0.72) and (enemy.collision_shape.shape as RectangleShape2D).size == ActorFeet.BOX.enemy, "native 64px art keeps M5.6 screen footprint and body collider")
	_check((enemy.hurtbox.collision_shape.shape as RectangleShape2D).size == Vector2(38, 42), "M5.6.1 Sporeling damage hurtbox remains intact")
	var facing_ok := true
	for vector in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		enemy.pixel_animator.set_motion("walk", vector)
		facing_ok = facing_ok and enemy.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
	_check(facing_ok, "movement selects each of four genuine facing animations")
	enemy.pixel_animator.set_motion("idle", Vector2.LEFT)
	enemy.position = scene.player.position + Vector2(38, 0)
	var hp_before: float = scene.player.health.current_health
	enemy._attack_cooldown_remaining = 0.0
	enemy._physics_process(0.016)
	_check(enemy.pixel_animator.animation == "attack_left" and scene.player.health.current_health < hp_before, "existing melee hit event starts the attack animation without changing damage")
	await create_timer(0.13).timeout
	_check(enemy.pixel_animator.frame >= 2, "attack sequence advances visibly during its existing 0.26-second trigger")
	enemy.health._invincibility_remaining = 0.0
	_check(enemy.take_damage(1.0) and enemy.pixel_animator.animation == "hurt_left", "existing damage event starts the four-frame hurt animation")
	enemy.health._invincibility_remaining = 0.0
	_check(enemy.take_damage(999.0) and enemy.pixel_animator.animation == "death_left" and enemy.is_dead(), "lethal hit starts the eight-frame death animation")
	await create_timer(0.42).timeout
	_check(is_instance_valid(enemy) and enemy.pixel_animator.frame >= 7, "death art finishes before existing 0.48-second cleanup")
	await create_timer(0.12).timeout
	# v0.8.2: the run scene pools dead enemies (out of the tree, reused later).
	_check(not is_instance_valid(enemy) or not enemy.is_inside_tree(), "dead Sporeling is removed without a lingering hurtbox")
	var stonebound_kept := true
	for actor_id in ["stone_golem", "stone_sentinel", "stone_crawler"]:
		var stone := normal_scene.instantiate()
		stone.visual_type = actor_id
		scene.add_child(stone)
		var expected_scale: float = {"stone_golem": 0.145, "stone_sentinel": 0.32, "stone_crawler": 0.175}[actor_id]
		stonebound_kept = stonebound_kept and stone.pixel_animator.sprite_frames.get_animation_names().size() == 20 and is_equal_approx(stone.pixel_animator.art_scale.x, expected_scale)
		stone.queue_free()
	var boss_scene := load("res://scenes/enemies/boss_enemy.tscn") as PackedScene
	for kind in ["mini", "final"]:
		var boss := boss_scene.instantiate() as BossEnemy
		boss.boss_kind = kind
		boss.theme_id = "stone_ruins"
		scene.add_child(boss)
		stonebound_kept = stonebound_kept and boss.pixel_animator.sprite_frames.get_animation_names().size() == 20
		boss.queue_free()
	_check(stonebound_kept, "all five Stonebound actors use production frames")
	scene.selected_character = "archer"
	scene.start_new_run(57103)
	scene.clear_enemies()
	scene.player.position = Vector2(300, 270)
	var bow: BowWeapon
	for child in scene.player.get_children():
		if child is BowWeapon:
			bow = child
	_check(bow != null, "Archer bow survives Phase 1 animation integration")
	if bow != null:
		bow.enabled = false
		var moving := normal_scene.instantiate()
		moving.visual_type = "sporeling"
		moving.position = scene.player.position + Vector2(150, 0)
		scene.add_child(moving)
		moving.set_physics_process(false)
		await physics_frame
		var hp: float = moving.health.current_health
		bow.attack(Vector2.RIGHT)
		for _frame in range(5):
			await physics_frame
		moving.position.x -= 15
		for _frame in range(14):
			await physics_frame
		_check(moving.health.current_health < hp and bow._last_hit_count == 1, "moving Spore Puff takes exactly one visible arrow-tip hit")
		moving.queue_free()
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
