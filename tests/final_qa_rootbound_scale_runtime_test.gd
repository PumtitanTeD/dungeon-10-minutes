extends SceneTree

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL ", label)


func _run() -> void:
	var specs := {
		"fungus_archer": [0.28, Vector2(80, 66), "mushroom_ranger"],
		"root_walker": [0.25, Vector2(96, 62), "hollow_treant"],
		"grove_warden": [0.55, Vector2(260, 140), "verdant_paladin"],
		"elder_treant": [1.0, Vector2(376, 226), "heart_of_the_forest"],
	}
	for actor_id in specs:
		var resource_path: String = PixelAnimator.SOURCE_FRAMES[actor_id]
		var frames := load(resource_path) as SpriteFrames
		var animations_ok := frames != null and frames.get_animation_names().size() == 20
		var images_ok := animations_ok
		var variation_ok := animations_ok
		if frames != null:
			for state in ["idle", "walk", "attack", "hurt", "death"]:
				for direction in PixelAnimator.DIRECTIONS:
					var animation: String = state + "_" + direction
					if not frames.has_animation(animation) or frames.get_frame_count(animation) != 4:
						animations_ok = false
						continue
					var first: AtlasTexture = frames.get_frame_texture(animation, 0) as AtlasTexture
					var last: AtlasTexture = frames.get_frame_texture(animation, 3) as AtlasTexture
					if first == null or last == null:
						images_ok = false
						continue
					variation_ok = variation_ok and first.atlas.get_image().get_data() != last.atlas.get_image().get_data()
					for index in range(4):
						var texture := frames.get_frame_texture(animation, index) as AtlasTexture
						var image := texture.atlas.get_image()
						var rect := image.get_used_rect()
						var left := rect.position.x + texture.margin.position.x
						var top := rect.position.y + texture.margin.position.y
						var right := rect.end.x + texture.margin.position.x
						var bottom := rect.end.y + texture.margin.position.y
						images_ok = images_ok and image.get_size() == Vector2i(448, 288) and image.get_pixel(0, 0).a == 0.0 and rect.has_area() and left >= 0 and top >= 0 and right <= texture.get_width() and bottom <= texture.get_height()
		_check(animations_ok, actor_id + " has all four-facing animation states")
		_check(images_ok and variation_ok, actor_id + " uses changing transparent unclipped frames")
		var actor: CharacterBody2D
		if actor_id in ["fungus_archer", "root_walker"]:
			actor = (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate()
			actor.visual_type = actor_id
		else:
			actor = (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate()
			actor.theme_id = "rootbound"
			actor.boss_kind = "mini" if actor_id == "grove_warden" else "final"
		root.add_child(actor)
		actor.set_physics_process(false)
		var animator: PixelAnimator = actor.pixel_animator
		_check(animator.actor_id == actor_id and is_equal_approx(animator.art_scale.x, float(specs[actor_id][0])) and (actor.hurtbox.collision_shape.shape as RectangleShape2D).size == specs[actor_id][1], actor_id + " scale and receiving area match art")
		var facing_ok := true
		for direction in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			animator.set_motion("walk", direction)
			facing_ok = facing_ok and animator.animation == "walk_" + PixelAnimator.direction_name(direction)
		_check(facing_ok, actor_id + " walks in four directions")
		animator.trigger("attack", Vector2.RIGHT, 0.1)
		_check(animator.animation == "attack_right", actor_id + " attack frame is connected")
		actor.take_damage(10000.0)
		_check(actor.is_dead() and animator.animation.begins_with("death_"), actor_id + " death state starts")
		await create_timer(0.5).timeout
		_check(is_instance_valid(actor) and not actor.is_queued_for_deletion(), actor_id + " remains for complete death playback")
		await create_timer(0.2).timeout
		_check(not is_instance_valid(actor), actor_id + " despawns after death playback")
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
