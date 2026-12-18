class_name RootKit
extends BossKit
## v0.8.3 Rootbound kit: Grove Warden (Mini) and Elder Treant (Final).


func can_cast(skill_id: String) -> bool:
	if skill_id == "call_saplings":
		return summons_alive() < int(GameData.boss_skills().value(boss.boss_id + ".call_saplings.max_alive"))
	return true


func summons_alive() -> int:
	var alive_count := 0
	for node in boss.get_tree().get_nodes_in_group("boss_summons"):
		if is_instance_valid(node) and not node.is_queued_for_deletion() and not (node.has_method("is_dead") and node.is_dead()):
			alive_count += 1
	return alive_count


# --- Grove Warden ----------------------------------------------------------------------------------

## 1. Thorn Lance: a line thrust.
func _skill_thorn_lance() -> void:
	var direction := to_hero()
	boss.face(direction)
	var start := boss.global_position
	var length := area("length")
	var seconds := windup()
	var world_node := world()
	telegraph([BossHazard.line(start, direction, length, area("width"))], seconds, dmg(), [], Callable(),
		func(): BossFx.spawn(world_node, "root/thorn_lance", start + direction * length * 0.5, length * 1.15, direction.angle()))
	if not await wait(maxf(0.0, seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.4)


## 2. Root Snare: a circle under the hero erupts after `delay`; a hit roots the hero
## (no walking; Dash and Blink still work).
func _skill_root_snare() -> void:
	boss.play_attack_pose()
	var center := clamp_room(hero_pos())
	var radius := area("radius")
	var seconds := windup("delay")
	var root_time := v("root")
	var world_node := world()
	telegraph([BossHazard.circle(center, radius)], seconds, dmg(), [],
		func(hero): hero.apply_root(root_time),
		func(): BossFx.spawn(world_node, "root/root_snare", center, radius * 2.6))
	await wait(seconds + 0.2)


## 3. Spore Grove: spore clouds that slow and hurt; the boss heals while standing in one.
func _skill_spore_grove() -> void:
	boss.play_attack_pose()
	var radius := area("radius")
	var seconds := windup()
	var points := scatter(hero_pos(), maxi(1, int(v("clouds"))), area("spread"), radius * 1.5)
	for point in points:
		telegraph([BossHazard.circle(point, radius)], seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	var duration := v("duration")
	for point in points:
		var cloud := zone(point, radius, duration)
		cloud.dps = boss.skill_damage(v("dps"))
		cloud.slow = v("slow")
		cloud.heal_pct = v("heal_pct")
		cloud.color = Color(0.55, 0.8, 0.3, 0.14)
		cloud.add_art(fx("root/spore_cloud_glow", point, radius * 2.3, 0.0, BossFx.CLOUD_ALPHA, duration))
	await wait(0.3)


# --- Elder Treant ----------------------------------------------------------------------------------

## 1. Root Wave: roots erupt along a line across the room toward the hero.
func _skill_root_wave() -> void:
	var direction := to_hero()
	boss.face(direction)
	var start := boss.global_position
	var length := area("length")
	var width := area("width")
	var seconds := windup()
	telegraph([BossHazard.line(start, direction, length, width)], seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	boss.play_attack_pose()
	wave_line(start, direction, length, width, v("speed"), dmg(), "root/root_spike")
	await wait(0.4)


## 2. Seed Volley: seeds land around the room; after `grow_time` each grows into a thorn bush
## (an obstacle with contact damage) unless it is destroyed (1 hit).
func _skill_seed_volley() -> void:
	boss.play_attack_pose()
	var radius := area("radius")
	var seconds := windup()
	var points := scatter(hero_pos(), count(), 260.0, 56.0)
	var grow_time := v("grow_time")
	var bush_time := v("bush_time")
	var bush_damage := dmg("bush_damage")
	for point in points:
		var at: Vector2 = point
		telegraph([BossHazard.circle(at, radius, 24)], seconds, dmg(), [], Callable(), func(): _plant(at, grow_time, bush_time, bush_damage))
	await wait(seconds + 0.2)


func _plant(at: Vector2, grow_time: float, bush_time: float, bush_damage: float) -> void:
	var seed := target_object(at, 0.01, Vector2(28, 28), "root/thorn_bush_break", 48.0)
	seed.add_to_group("boss_seeds")
	BossFx.spawn(seed, "root/seed", at, 22.0, 0.0, 1.0, 0.0, 1)
	if not await wait(grow_time):
		if is_instance_valid(seed):
			seed.queue_free()
		return
	if not is_instance_valid(seed) or seed.is_dead():
		return
	seed.queue_free()
	var hero := player()
	if hero != null and hero.global_position.distance_to(at) < 34.0:
		fx("root/thorn_bush_break", at, 48.0)
		return
	obstacle(at, 16.0, bush_time, "root/thorn_bush", "root/thorn_bush_break", 54.0, bush_damage)


## 3. Call the Saplings: summons Sporelings (the existing enemy) after the 0.5 s spawn marker;
## at most `max_alive` summoned ones alive. Summons give no rewards.
func _skill_call_saplings() -> void:
	boss.play_attack_pose(0.5)
	var scene := world()
	if scene == null or not ("enemy_scene" in scene) or scene.enemy_scene == null:
		await wait(0.5)
		return
	var room_free := maxi(0, int(v("max_alive")) - summons_alive())
	var amount := mini(maxi(0, int(v("summons"))), room_free)
	var difficulty := GameData.difficulty()
	var hp_mult := 1.0
	var damage_mult := 1.0
	if scene.has_method("enemy_hp_mult") and scene.has_method("get_current_room"):
		hp_mult = scene.enemy_hp_mult(scene.get_current_room(), false) * difficulty.clock_hp_mult(float(scene.clock_time()))
		damage_mult = scene.enemy_damage_mult(scene.get_current_room(), false) * difficulty.clock_damage_mult(float(scene.clock_time()))
	for index in range(amount):
		var enemy: Node2D = scene.enemy_scene.instantiate()
		enemy.visual_type = "sporeling"
		enemy.hp_mult = hp_mult
		enemy.damage_mult = damage_mult
		enemy.add_to_group("boss_summons")
		enemy.position = floor_near(boss.global_position + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(80.0, 140.0))
		var marker := SpawnMarker.new()
		marker.enemy = enemy
		marker.duration = maxf(0.05, GameData.feedback().spawn_marker_time)
		marker.position = enemy.position
		marker.add_to_group("boss_spawned")
		marker.on_done = func(done: SpawnMarker):
			var summoned := done.release_enemy()
			if summoned == null or not is_instance_valid(summoned):
				return
			if alive() or (is_instance_valid(boss) and boss.is_stunned()):
				scene.add_child(summoned)
				summoned.position = ActorFeet.place(summoned, summoned.position)
			else:
				summoned.free()
		scene.add_child(marker)
	await wait(maxf(0.5, GameData.feedback().spawn_marker_time))


## 4. Branch Sweep: a wide sweep around the boss with one safe gap shown in gold.
func _skill_branch_sweep() -> void:
	var center := boss.global_position
	var radius := area("radius")
	var arc := deg_to_rad(clampf(v("arc"), 1.0, 359.0))
	var gap := TAU - arc
	var gap_center := rng.randf() * TAU
	var from := gap_center + gap * 0.5
	var shapes: Array = []
	var pieces := 3
	for index in range(pieces):
		shapes.append(BossHazard.sector(center, 0.0, radius, from + arc * index / pieces, from + arc * (index + 1) / pieces, 16))
	var safe := [BossHazard.sector(center, 0.0, radius, gap_center - gap * 0.5, gap_center + gap * 0.5, 12)]
	var seconds := windup()
	var world_node := world()
	telegraph(shapes, seconds, dmg(), safe, Callable(),
		func(): BossFx.spawn(world_node, "root/branch_sweep", center, radius * 2.3, gap_center + PI))
	if not await wait(maxf(0.0, seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.4)


## U. Heart of the Forest: the boss roots in place; vine rings pulse outward with rotating gold
## gaps for `duration`; Heart Blossoms spawn, and if any is left the boss heals `heal_pct`.
func _skill_heart_of_the_forest() -> void:
	boss.held = true
	boss.play_attack_pose(0.6)
	var center := boss.global_position
	var duration := v("duration")
	var blossoms: Array[BossTarget] = []
	var blossom_hp := maxf(1.0, v("blossom_hits") * average_hit())
	var spots := scatter(center, maxi(0, int(v("blossoms"))), 300.0, 120.0, false)
	for spot in spots:
		if spot.distance_to(center) < 120.0:
			spot = floor_near(center + (spot - center).normalized() * 160.0)
		var blossom := target_object(spot, blossom_hp, Vector2(40, 40), "root/heart_blossom_burst", 70.0)
		blossom.add_to_group("heart_blossoms")
		BossFx.spawn(blossom, "root/heart_blossom", spot, 46.0, 0.0, 1.0, 0.0, 1)
		blossoms.append(blossom)
	var ring_interval := maxf(0.2, v("ring_interval"))
	var rings := maxi(1, int(floor(duration / ring_interval)))
	var gap_arc := deg_to_rad(v("gap_arc"))
	var gap_count := maxi(1, int(v("gaps")))
	var base := rng.randf() * TAU
	var max_distance := 560.0
	var started := 0.0
	for ring_index in range(rings):
		var gaps: Array = []
		for index in range(gap_count):
			gaps.append([base + deg_to_rad(v("ring_turn")) * ring_index + TAU * index / gap_count, gap_arc])
		var seconds := windup()
		var safe_points: Array = []
		for gap in gaps:
			safe_points.append(center + Vector2.RIGHT.rotated(float(gap[0])) * 90.0)
		var damage := dmg()
		var speed := v("ring_speed")
		var band := v("band")
		var world_node := world()
		telegraph(BossHazard.ring(center, 40.0, 90.0, gaps), seconds, 0.0, BossHazard.ring_gaps(center, 40.0, max_distance, gaps), Callable(), func():
			announce_wave(ring_index, safe_points)
			BossFx.spawn(world_node, "root/vine_ring", center, 180.0, 0.0, 0.9, 0.5)
			wave_ring(center, speed, band, max_distance, damage, "vine", gaps))
		boss.log_telegraph(skill, seconds, true)
		if not await wait(ring_interval):
			_clear_blossoms(blossoms)
			return
		started += ring_interval
	if started < duration and not await wait(duration - started):
		_clear_blossoms(blossoms)
		return
	var left_alive := 0
	for blossom in blossoms:
		if is_instance_valid(blossom) and not blossom.is_dead():
			left_alive += 1
			fx("root/heart_blossom_burst", blossom.global_position, 80.0)
	_clear_blossoms(blossoms)
	if left_alive > 0:
		boss.heal_fraction(v("heal_pct"))
		fx("root/heart_blossom_burst", center + Vector2(0, -60), 160.0)
	boss.held = false


func _clear_blossoms(blossoms: Array[BossTarget]) -> void:
	for blossom in blossoms:
		if is_instance_valid(blossom):
			blossom.queue_free()


## One average weapon hit of the hero's held weapons (Heart Blossom HP = hits x this).
func average_hit() -> float:
	var scene := world()
	if scene == null or not ("progression" in scene) or scene.progression == null:
		return 12.0
	var state: M3RunState = scene.progression
	var total := 0.0
	var amount := 0
	for item in state.slots:
		total += state.item_damage(item)
		amount += 1
	return total / amount if amount > 0 else 12.0
