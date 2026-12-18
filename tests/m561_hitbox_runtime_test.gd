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
	for _frame in range(count):
		await physics_frame


func _run() -> void:
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await _frames(2)
	scene.start_new_run(5611)
	scene.clear_enemies()
	scene.clear_effects()
	scene.player.position = Vector2(300, 270)
	var world: World2D = scene.get_world_2d()
	var normal_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	var boss_scene := load("res://scenes/enemies/boss_enemy.tscn") as PackedScene
	var names := ["stone_golem", "stone_sentinel", "stone_crawler", "arcane_wisp", "arcane_caster", "arcane_drone", "scrap_walker", "flame_turret", "saw_crawler", "sporeling", "fungus_archer", "root_walker"]
	var themes := ["stone_ruins", "arcane_ruins", "forged_remnants", "rootbound"]
	var all_fitted := true
	var all_contacts := true
	var all_misses := true
	for index in range(20):
		var enemy: CharacterBody2D
		if index < 12:
			enemy = normal_scene.instantiate()
			enemy.visual_type = names[index]
		else:
			enemy = boss_scene.instantiate()
			enemy.boss_kind = "mini" if index < 16 else "final"
			enemy.theme_id = themes[(index - 12) % 4]
		enemy.position = Vector2(560, 270)
		scene.add_child(enemy)
		enemy.set_physics_process(false)
		await _frames(2)
		var hurtbox: DamageHurtbox = enemy.get_node("Hurtbox")
		var half: Vector2 = (hurtbox.collision_shape.shape as RectangleShape2D).size * 0.5
		var art_scale: float = enemy.pixel_animator.scale.x
		var min_visual := Vector2(10000, 10000)
		var max_visual := Vector2(-10000, -10000)
		for state in ["idle", "walk"]:
			for direction in ["down", "left", "right", "up"]:
				var animation: String = state + "_" + direction
				for frame in range(enemy.pixel_animator.sprite_frames.get_frame_count(animation)):
					var texture: Texture2D = enemy.pixel_animator.sprite_frames.get_frame_texture(animation, frame)
					var cell: Image = texture.get_image()
					var origin := Vector2.ZERO
					var canvas_center := texture.get_size() * 0.5
					if texture is AtlasTexture:
						var atlas := texture as AtlasTexture
						cell = atlas.atlas.get_image().get_region(Rect2i(atlas.region))
						origin = atlas.margin.position
					cell.convert(Image.FORMAT_RGBA8)
					var rgba := cell.get_data()
					var used := cell.get_used_rect()
					for y in range(used.position.y, used.end.y):
						var row := y * cell.get_width() * 4
						for x in range(used.position.x, used.end.x):
							if rgba[row + x * 4 + 3] >= 128:
								var pixel := origin + Vector2(x, y) - canvas_center
								min_visual = min_visual.min(pixel)
								max_visual = max_visual.max(pixel + Vector2.ONE)
		var min_world: Vector2 = enemy.pixel_animator.position + min_visual * art_scale
		var max_world: Vector2 = enemy.pixel_animator.position + max_visual * art_scale
		var needed := Vector2(maxf(absf(min_world.x - hurtbox.position.x), absf(max_world.x - hurtbox.position.x)), maxf(absf(min_world.y - hurtbox.position.y), absf(max_world.y - hurtbox.position.y)))
		if half.x < needed.x - 0.1 or half.y < needed.y - 0.1:
			printerr("HURTBOX_SHORT ", names[index] if index < 12 else "boss_" + str(index), " needed=", needed, " half=", half)
		all_fitted = all_fitted and half.x >= needed.x - 0.1 and half.y >= needed.y - 0.1
		var ray := PhysicsRayQueryParameters2D.create(hurtbox.global_position - Vector2(half.x + 8, 0), hurtbox.global_position - Vector2(half.x - 1, 0), 4)
		ray.collide_with_areas = true
		ray.collide_with_bodies = false
		var contact_ok: bool = world.direct_space_state.intersect_ray(ray).get("collider") == hurtbox
		if not contact_ok:
			printerr("EDGE_CONTACT_MISS ", names[index] if index < 12 else "boss_" + str(index))
		all_contacts = all_contacts and contact_ok
		ray.from = hurtbox.global_position - Vector2(half.x + 8, half.y + 5)
		ray.to = hurtbox.global_position - Vector2(half.x - 1, half.y + 5)
		var near_miss_ok: bool = world.direct_space_state.intersect_ray(ray).is_empty()
		if not near_miss_ok:
			printerr("NEAR_MISS_HIT ", names[index] if index < 12 else "boss_" + str(index))
		all_misses = all_misses and near_miss_ok
		enemy.queue_free()
		await _frames(2)
	_check(all_fitted, "all 12 normal, 4 mini and 4 final hurtboxes cover opaque idle/walk silhouettes")
	_check(all_contacts and all_misses, "all 20 classes accept edge contact and reject nearby empty space")
	var sword: Node = scene.player.get_node("BasicSword")
	sword.enabled = false
	scene.player._set_aim_direction(Vector2.RIGHT)
	var front := normal_scene.instantiate()
	front.position = scene.player.position + Vector2(105, 0)
	scene.add_child(front)
	front.set_physics_process(false)
	await _frames(2)
	var hp: float = front.health.current_health
	sword.attack(Vector2.RIGHT)
	_check(front.health.current_health == hp, "sword near miss stays outside visible reach")
	front.position = scene.player.position + Vector2(77, 0)
	await _frames(3)
	_check(front.health.current_health < hp and sword._last_hit_count == 1, "moving target entering active sword swing is hit once")
	front.health.post_hit_invincibility = 0.0
	var once: float = front.health.current_health
	await _frames(12)
	_check(front.health.current_health == once, "sword does not duplicate damage in one swing")
	front.queue_free()
	await _frames(2)
	var all_sword_hits := true
	for index in range(20):
		await _frames(13)
		var enemy: CharacterBody2D
		if index < 12:
			enemy = normal_scene.instantiate()
			enemy.visual_type = names[index]
		else:
			enemy = boss_scene.instantiate()
			enemy.boss_kind = "mini" if index < 16 else "final"
			enemy.theme_id = themes[(index - 12) % 4]
		enemy.position = scene.player.position + Vector2(65, 0)
		scene.add_child(enemy)
		enemy.set_physics_process(false)
		await _frames(2)
		var before: float = enemy.health.current_health
		sword.attack(Vector2.RIGHT)
		var hit_ok: bool = enemy.health.current_health < before and sword._last_hit_count == 1
		all_sword_hits = all_sword_hits and hit_ok
		enemy.queue_free()
		await _frames(2)
	_check(all_sword_hits, "sword damages each of 12 normal, 4 mini and 4 final classes")
	scene.selected_character = "archer"
	scene.start_new_run(5612)
	scene.clear_enemies()
	scene.clear_effects()
	scene.player.position = Vector2(300, 270)
	await _frames(2)
	var bow: BowWeapon
	for child in scene.player.get_children():
		if child is BowWeapon:
			bow = child
	_check(bow != null, "Archer bow is present")
	if bow != null:
		bow.enabled = false
		var target := normal_scene.instantiate()
		target.position = scene.player.position + Vector2(150, 0)
		scene.add_child(target)
		target.set_physics_process(false)
		await _frames(2)
		var before: float = target.health.current_health
		bow.attack(Vector2.RIGHT)
		await _frames(5)
		_check(target.health.current_health == before, "arrow remains in flight before visible tip contact")
		target.position.x -= 15
		await _frames(14)
		_check(target.health.current_health < before and bow._last_hit_count == 1, "arrow tip sweep hits moving target once")
		target.queue_free()
		await _frames(2)
		var blocked := normal_scene.instantiate()
		blocked.position = Vector2(40, 270)
		scene.add_child(blocked)
		blocked.set_physics_process(false)
		await _frames(2)
		var blocked_hp: float = blocked.health.current_health
		bow.attack(Vector2.LEFT)
		await _frames(25)
		_check(blocked.health.current_health == blocked_hp, "wall blocks arrow damage")
		blocked.queue_free()
		await _frames(2)
		var close := normal_scene.instantiate()
		close.position = scene.player.position + Vector2(24, 0)
		scene.add_child(close)
		close.set_physics_process(false)
		await _frames(2)
		var close_hp: float = close.health.current_health
		bow.attack(Vector2.RIGHT)
		await _frames(3)
		_check(close.health.current_health < close_hp and bow._last_hit_count == 1, "arrow tip detects a close-range silhouette")
		close.queue_free()
		await _frames(2)
		var miss := normal_scene.instantiate()
		miss.position = scene.player.position + Vector2(145, 28)
		scene.add_child(miss)
		miss.set_physics_process(false)
		await _frames(2)
		var miss_hp: float = miss.health.current_health
		bow.attack(Vector2.RIGHT)
		await _frames(20)
		_check(miss.health.current_health == miss_hp and bow._last_hit_count == 0, "arrow passes just outside the visible silhouette")
		miss.queue_free()
		await _frames(2)
		var boss_hit := true
		for kind in ["mini", "final"]:
			for theme in themes:
				var boss := boss_scene.instantiate() as BossEnemy
				boss.boss_kind = kind
				boss.theme_id = theme
				boss.position = scene.player.position + Vector2(150, 0)
				scene.add_child(boss)
				boss.set_physics_process(false)
				await _frames(2)
				var boss_hp: float = boss.health.current_health
				bow.attack(Vector2.RIGHT)
				boss.position.x -= 10
				await _frames(17)
				boss_hit = boss_hit and boss.health.current_health < boss_hp and bow._last_hit_count == 1
				boss.queue_free()
				await _frames(2)
		_check(boss_hit, "moving arrow contact damages each of 4 mini and 4 final boss classes once")
	var crowd: Array[CharacterBody2D] = []
	for index in range(20):
		var mob := normal_scene.instantiate()
		mob.visual_type = names[index % names.size()]
		mob.position = scene.player.position + Vector2(49 + (index % 4) * 6, -18 + (index / 4) * 8)
		scene.add_child(mob)
		mob.set_physics_process(false)
		crowd.append(mob)
	await _frames(2)
	sword.attack(Vector2.RIGHT)
	var hit_count := 0
	for mob in crowd:
		if mob.health.current_health < mob.health.max_health:
			hit_count += 1
	_check(hit_count == 20 and sword._last_hit_count == 20, "one sword swing handles 20 dense enemies without duplicate hits")
	for mob in crowd:
		mob.queue_free()
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
