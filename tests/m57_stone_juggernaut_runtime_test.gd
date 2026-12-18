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
	var frames := load("res://assets/pixel/m57/stone_juggernaut/stone_juggernaut_sprite_frames.tres") as SpriteFrames
	_check(frames != null and frames.get_animation_names().size() == 20, "Godot loads 20 genuine actions and facings")
	if frames == null:
		quit(1)
		return
	var complete := true
	var endings := true
	for state in ["idle", "walk", "attack", "hurt", "death"]:
		for direction in ["down", "left", "right", "up"]:
			var name: String = state + "_" + direction
			complete = complete and frames.has_animation(name) and frames.get_frame_count(name) == 8
			endings = endings and frames.get_animation_loop(name) == (state in ["idle", "walk"])
			for index in range(8):
				var texture := frames.get_frame_texture(name, index)
				complete = complete and texture != null and texture.get_size() == Vector2(192, 192)
	_check(complete, "all 160 character PNGs imported at native 192px")
	_check(endings, "attack, hurt and death end; idle and walk loop")
	var effects_valid := true
	for direction in ["down", "left", "right", "up"]:
		for index in range(8):
			var path := "res://assets/pixel/m57/stone_juggernaut/effects/attack_%s/%02d.png" % [direction, index]
			var effect := load(path) as Texture2D
			effects_valid = effects_valid and effect != null and effect.get_size() == Vector2(192, 192)
	_check(effects_valid, "all 32 VFX PNGs import through Godot")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await physics_frame
	scene.start_new_run(57102)
	scene.clear_enemies()
	scene.player.position = Vector2(300, 270)
	scene.player.basic_sword.enabled = false
	var enemy := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate()
	enemy.visual_type = "stone_sentinel"
	enemy.position = scene.player.position + Vector2(300, 0)
	scene.add_child(enemy)
	enemy.set_physics_process(false)
	await physics_frame
	_check(String(enemy.pixel_animator.sprite_frames.get_meta("source", "")) == frames.resource_path and enemy.pixel_animator.art_scale == Vector2(0.32, 0.32) and enemy.pixel_animator.position.y == 3.0, "Ruins Sentinel uses production resource at enlarged visual scale and foot anchor")
	_check((enemy.collision_shape.shape as RectangleShape2D).size == ActorFeet.BOX.enemy and (enemy.hurtbox.collision_shape.shape as RectangleShape2D).size == Vector2(56, 56), "body collider unchanged; enlarged damage hurtbox matches visible body")
	var facing_ok := true
	for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		enemy.pixel_animator.set_motion("walk", vector)
		facing_ok = facing_ok and enemy.pixel_animator.animation == "walk_" + PixelAnimator.direction_name(vector)
	_check(facing_ok, "walk displays four real facing directions")
	enemy.position = scene.player.position + Vector2(38, 0)
	enemy.pixel_animator.set_motion("idle", Vector2.LEFT)
	var hp_before: float = scene.player.health.current_health
	enemy._attack_cooldown_remaining = 0.0
	enemy._physics_process(0.016)
	_check(enemy.pixel_animator.animation == "attack_left" and scene.player.health.current_health == hp_before, "attack begins with a visible windup before damage")
	await create_timer(0.145).timeout
	_check(enemy.pixel_animator.frame >= 3 and scene.player.health.current_health < hp_before, "single hit lands near visible contact frame")
	var after_hit: float = scene.player.health.current_health
	await create_timer(0.14).timeout
	_check(scene.player.health.current_health == after_hit, "one swing cannot damage twice")
	enemy.health._invincibility_remaining = 0.0
	_check(enemy.take_damage(1.0) and enemy.pixel_animator.animation == "hurt_left", "damage plays hurt animation")
	enemy.health._invincibility_remaining = 0.0
	var defeat_count := [0]
	enemy.defeated.connect(func(_ignored: Node) -> void: defeat_count[0] += 1)
	_check(enemy.take_damage(999.0) and enemy.pixel_animator.animation == "death_left", "lethal hit plays death animation")
	await create_timer(0.43).timeout
	_check(is_instance_valid(enemy) and enemy.pixel_animator.frame >= 7 and defeat_count[0] == 1, "death completes before cleanup with one defeat event")
	await create_timer(0.1).timeout
	# v0.8.2: the run scene pools dead enemies (out of the tree, reused later).
	_check(not is_instance_valid(enemy) or not enemy.is_inside_tree(), "dead actor is removed after playback")
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
