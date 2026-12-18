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


func _frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _arrows() -> Array[Node]:
	var found: Array[Node] = []
	for node in get_nodes_in_group("room_effects"):
		if node is ArrowProjectile and not node.is_queued_for_deletion():
			found.append(node)
	return found


func _visual_area(animator: PixelAnimator) -> float:
	var texture: Texture2D = animator.sprite_frames.get_frame_texture("idle_down", 0)
	var image: Image = texture.get_image()
	if texture is AtlasTexture:
		image = (texture as AtlasTexture).atlas.get_image().get_region(Rect2i((texture as AtlasTexture).region))
	var bounds := image.get_used_rect()
	return float(bounds.size.x * bounds.size.y) * animator.scale.x * animator.scale.y


func _run() -> void:
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	scene.selected_character = "archer"
	scene.player.configure_character("archer")
	scene.start_new_run(5601)
	_check(scene.player.pixel_animator.art_scale.is_equal_approx(Vector2(0.3, 0.3)), "Warrior and Archer production frames retain a readable visual without changing body scale")
	_check((scene.player.get_node("CollisionShape2D").shape as RectangleShape2D).size == ActorFeet.BOX.hero, "player hitbox remains at its approved size")
	var enemy := (scene.enemy_scene as PackedScene).instantiate()
	enemy.position = Vector2(500, 270)
	scene.add_child(enemy)
	_check(enemy.pixel_animator.art_scale.is_equal_approx(Vector2(1.5, 1.5)), "normal enemy visual grows while its collision body remains unscaled")
	for kind in ["mini", "final"]:
		var boss := (scene.boss_scene as PackedScene).instantiate() as BossEnemy
		boss.boss_kind = kind
		scene.add_child(boss)
		_check(_visual_area(boss.pixel_animator) > _visual_area(enemy.pixel_animator), "%s boss remains visually larger than normal enemies" % kind)
		boss.queue_free()
	scene.clear_enemies()
	await process_frame
	var safe_layouts := true
	var distinct_layouts: Dictionary = {}
	for template in DungeonGenerator.TEMPLATES:
		for variant in range(3):
			scene.arena.apply_room(String(template), "stone_ruins", variant)
			await physics_frame
			# v0.7 Phase B: walls come from the layout grid (data/layouts).
			var layout: RoomLayout = scene.arena.layout
			var segments := layout.merged_rects("#")
			var safe: bool = not segments.is_empty() and scene.arena.get_node("InsetCollisions").get_child_count() == segments.size()
			var keep_clear: Array[Vector2] = [layout.player_spawn(), layout.exit_position()]
			keep_clear.append_array(layout.spawn_points())
			for segment in segments:
				for point in keep_clear:
					safe = safe and not RoomLayout.cell_rect_to_world(segment).grow(8).has_point(point)
			var corridor_query := PhysicsRayQueryParameters2D.create(Vector2(145, 270), Vector2(820, 270), 1)
			corridor_query.exclude = [scene.player.get_rid()]
			safe = safe and scene.get_world_2d().direct_space_state.intersect_ray(corridor_query).is_empty()
			safe_layouts = safe_layouts and safe
			distinct_layouts[str(segments)] = true
	_check(safe_layouts, "all nine inset layouts keep player spawn, enemy spawns and exit clear")
	_check(distinct_layouts.size() == 9, "three room templates each have three distinct wall silhouettes")
	var generator := DungeonGenerator.new()
	var route := generator.generate(5601)
	_check(route == generator.generate(5601) and route[5].type == "mini_boss" and route[-1].type == "final_boss", "visual variants stay seeded without changing boss order")
	scene.arena.apply_room("open", "stone_ruins", 0)
	scene.player.position = Vector2(300, 270)
	var bow: BowWeapon
	for child in scene.player.get_children():
		if child is BowWeapon:
			bow = child
	_check(bow != null, "Archer keeps the equipped Bow")
	if bow != null:
		bow.enabled = false
		scene.clear_effects()
		await process_frame
		var target := (scene.enemy_scene as PackedScene).instantiate()
		target.position = Vector2(445, 270)
		scene.add_child(target)
		await _frames(2)
		var hp_before: float = target.health.current_health
		bow.attack(Vector2.RIGHT)
		_check(_arrows().size() == 1 and target.health.current_health == hp_before, "one visible arrow starts moving before damage")
		await _frames(18)
		_check(target.health.current_health < hp_before and _arrows().is_empty() and bow._last_hit_count == 1, "projectile impact applies exactly one Bow hit")
		target.queue_free()
		await process_frame
		bow._cooldown_remaining = 0.0
		scene.player._set_aim_direction(Vector2.UP)
		bow.attack(scene.player.get_aim_direction())
		_check(_arrows().size() == 1 and (_arrows()[0] as ArrowProjectile).direction.is_equal_approx(Vector2.UP), "stored aim directs the physical arrow upward")
		scene.clear_effects()
		await process_frame
		_check(_arrows().is_empty(), "room cleanup removes in-flight arrows")
		bow._cooldown_remaining = 0.0
		bow.attack(Vector2.LEFT)
		await _frames(24)
		_check(_arrows().is_empty(), "wall stops the arrow before its full range")
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
