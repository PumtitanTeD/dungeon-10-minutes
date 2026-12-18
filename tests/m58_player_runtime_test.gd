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
	var expected := {"idle": 4, "walk": 8, "attack": 8, "dash": 4, "hurt": 4, "death": 8}
	for kind in ["warrior", "archer"]:
		var frames := load("res://assets/pixel/m58/%s/%s_sprite_frames.tres" % [kind, kind]) as SpriteFrames
		_check(frames != null and frames.get_animation_names().size() == 24, kind + " imports 24 animation directions")
		if frames == null:
			quit(1)
			return
		var total := 0
		for state in expected:
			for direction in ["down", "left", "right", "up"]:
				var name: String = state + "_" + direction
				var count: int = expected[state]
				var valid := frames.has_animation(name) and frames.get_frame_count(name) == count
				if valid:
					var first: Texture2D = frames.get_frame_texture(name, 0)
					var last: Texture2D = frames.get_frame_texture(name, count - 1)
					valid = first.get_size() == Vector2(512, 288) and last.get_size() == Vector2(512, 288)
					valid = valid and first.get_image().get_pixel(0, 0).a == 0.0
					valid = valid and first.get_image().get_data() != last.get_image().get_data()
					valid = valid and frames.get_animation_loop(name) == (state in ["idle", "walk"])
				_check(valid, kind + " " + name + " uses complete changing transparent frames")
				total += count
		_check(total == 144, kind + " contains exactly 144 frames")
		for state in ["attack", "dash", "hurt", "death"]:
			var seconds: float = {"attack": 0.28, "dash": 0.22, "hurt": 0.2, "death": 1.0}[state]
			_check(is_equal_approx(frames.get_frame_count(state + "_down") / frames.get_animation_speed(state + "_down"), seconds), kind + " " + state + " playback fits gameplay timing")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	for index in range(2):
		var kind := "warrior" if index == 0 else "archer"
		scene.selected_character = kind
		_check(scene.player.configure_character(kind), kind + " configures in existing player scene")
		scene.start_new_run(5800 + index)
		scene.clear_enemies()
		await physics_frame
		var player: Variant = scene.player
		var animator: PixelAnimator = player.pixel_animator
		_check(animator.actor_id == kind and animator.art_scale.is_equal_approx(Vector2(0.3, 0.3)) and animator.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, kind + " renders at readable nearest-filtered scale")
		_check((player.get_node("CollisionShape2D").shape as RectangleShape2D).size == ActorFeet.BOX.hero, kind + " retains original body collision")
		var icon := scene.m3_interface._hero_icon(kind) as AtlasTexture
		var expected_size := Vector2(256, 244) * animator.frame_scale
		_check(icon != null and (icon.get_size() - expected_size).length() <= 1.5 and icon.atlas.resource_path.begins_with("res://assets/pixel/runtime/%s/" % kind), kind + " selection portrait uses production art")
		var facings := true
		for vector in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			animator.set_motion("walk", vector)
			facings = facings and animator.animation == "walk_" + PixelAnimator.direction_name(vector)
		_check(facings, kind + " walks in four directions")
		if kind == "warrior":
			player.basic_sword.enabled = false
			player.basic_sword.attack(Vector2.RIGHT)
			_check(animator.animation == "attack_right", "Warrior sword signal starts facing attack frames")
		else:
			var bow: BowWeapon
			for child in player.get_children():
				if child is BowWeapon:
					bow = child
			_check(bow != null, "Archer retains starting Bow")
			if bow != null:
				bow.enabled = false
				bow.attack(Vector2.RIGHT)
				var arrows := get_nodes_in_group("room_effects").filter(func(node: Node) -> bool: return node is ArrowProjectile)
				_check(animator.animation == "attack_right" and arrows.size() == 1 and (arrows[0] as ArrowProjectile).direction.is_equal_approx(Vector2.RIGHT), "Archer attack starts visible aimed arrow")
				scene.clear_effects()
		await create_timer(0.11).timeout
		_check(animator.frame >= 2, kind + " attack frames advance before the trigger ends")
		_check(player.request_dash(Vector2.UP) and animator.animation == "dash_up", kind + " Dash uses travel facing")
		await create_timer(0.13).timeout
		_check(animator.frame >= 2, kind + " Dash frames advance")
		_check(player.take_damage(1.0) and animator.animation == "hurt_up", kind + " damage starts Hurt")
		player.health._invincibility_remaining = 0.0
		_check(player.take_damage(999.0) and animator.animation == "death_up", kind + " lethal damage starts Death")
		await create_timer(0.93).timeout
		_check(animator.frame >= 7 and scene.run_state == "defeat", kind + " Death completes while result screen remains functional")
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
