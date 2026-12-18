class_name ForgedKit
extends BossKit
## v0.8.3 Forged Remnants kit: Steam Juggernaut (Mini) and Molten Forge Lord (Final).

const LAVA := Color(1.0, 0.36, 0.08, 0.34)


# --- Steam Juggernaut ------------------------------------------------------------------------------

## 1. Piston Punch: a short wide line.
func _skill_piston_punch() -> void:
	var direction := to_hero()
	boss.face(direction)
	var length := area("length")
	var start := boss.global_position
	var seconds := windup()
	var world_node := world()
	telegraph([BossHazard.line(start, direction, length, area("width"))], seconds, dmg(), [], Callable(),
		func(): BossFx.spawn(world_node, "forged/piston_impact", start + direction * length * 0.85, 110.0, direction.angle()))
	if not await wait(maxf(0.0, seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.4)


## 2. Steam Vents: vents burst in sequence; each leaves a steam cloud that slows the hero.
func _skill_steam_vents() -> void:
	boss.play_attack_pose()
	var radius := area("radius")
	var seconds := windup()
	var points := scatter(hero_pos(), count(), area("spread"), radius * 1.8)
	var world_node := world()
	var cloud_time := v("cloud_time")
	var slow := v("slow")
	for point in points:
		var at: Vector2 = point
		telegraph([BossHazard.circle(at, radius)], seconds, dmg(), [], Callable(), func():
			BossFx.spawn(world_node, "forged/steam_column", at + Vector2(0, -radius * 1.2), radius * 2.0)
			var cloud := BossZone.new()
			cloud.center = at
			cloud.radius = radius * 1.3
			cloud.duration = cloud_time
			cloud.slow = slow
			cloud.color = Color(0.85, 0.85, 0.9, 0.12)
			world_node.add_child(cloud)
			cloud.add_art(BossFx.spawn(world_node, "forged/steam_cloud_glow", at, radius * 3.0, 0.0, BossFx.CLOUD_ALPHA, cloud_time)))
		if not await wait(v("interval")):
			return
	await wait(seconds)


## 3. Overheat Rush: charges in a row, re-aiming between them; then overheats (punish).
func _skill_overheat_rush() -> void:
	var length := area("length")
	var width := area("width")
	for index in range(maxi(1, int(v("charges")))):
		var direction := to_hero()
		boss.face(direction)
		var seconds := windup()
		telegraph([BossHazard.line(boss.global_position, direction, length, width)], seconds, 0.0)
		boss.log_telegraph(skill, seconds, true)
		if not await wait(seconds):
			return
		fx("forged/steam_column", boss.global_position + Vector2(0, -40), 70.0)
		boss.start_charge(direction, length, v("speed"), dmg())
		while alive() and boss.is_charging():
			await boss.get_tree().physics_frame
		if not alive():
			return
	var overheat := v("overheat")
	fx("forged/steam_cloud_glow", boss.global_position + Vector2(0, -30), 150.0, 0.0, BossFx.CLOUD_ALPHA, overheat)
	boss.stun(overheat)


# --- Molten Forge Lord -----------------------------------------------------------------------------

## 1. Molten Swipe: a wide cone; leaves a lava strip.
func _skill_molten_swipe() -> void:
	var direction := to_hero()
	boss.face(direction)
	var center := boss.global_position
	var radius := area("radius")
	var arc := deg_to_rad(v("arc"))
	var angle := direction.angle()
	var seconds := windup()
	var world_node := world()
	var lava_time := v("lava_time")
	var lava_dps := boss.skill_damage(v("lava_dps"))
	var lava_width := area("lava_width")
	telegraph([BossHazard.sector(center, 0.0, radius, angle - arc * 0.5, angle + arc * 0.5)], seconds, dmg(), [], Callable(), func():
		for side in [-0.33, 0.0, 0.33]:
			var swing := Vector2.RIGHT.rotated(angle + arc * side)
			BossFx.Strip.new().setup(world_node, "forged/fire_wave", center + swing * 24.0, center + swing * radius, 36.0, 0.35)
		var strip_zone := BossZone.new()
		strip_zone.shape = BossHazard.line(center + direction * 20.0, direction, radius, lava_width)
		strip_zone.duration = lava_time
		strip_zone.dps = lava_dps
		strip_zone.color = LAVA
		world_node.add_child(strip_zone)
		for step in range(3):
			strip_zone.add_art(BossFx.spawn(world_node, "forged/lava_pool", center + direction * (40.0 + step * (radius - 40.0) / 2.0), lava_width * 1.6, angle, 0.95, lava_time)))
	if not await wait(maxf(0.0, seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.4)


## 2. Slag Mortar: slag balls land where the hero was; each leaves a lava pool.
func _skill_slag_mortar() -> void:
	var radius := area("radius")
	var seconds := windup()
	var world_node := world()
	var pool_time := v("pool_time")
	var pool_dps := boss.skill_damage(v("pool_dps"))
	for index in range(count()):
		var center := clamp_room(hero_pos())
		telegraph([BossHazard.circle(center, radius)], seconds, dmg(), [], Callable(), func():
			BossFx.spawn(world_node, "forged/piston_impact", center, radius * 2.2)
			var pool := BossZone.new()
			pool.center = center
			pool.radius = radius * 0.8
			pool.duration = pool_time
			pool.dps = pool_dps
			pool.color = LAVA
			world_node.add_child(pool)
			pool.add_art(BossFx.spawn(world_node, "forged/lava_pool", center, radius * 2.0, 0.0, 0.95, pool_time)))
		_lob(boss.global_position + Vector2(0, -50), center, seconds)
		boss.play_attack_pose(0.2)
		if not await wait(v("interval")):
			return
	await wait(seconds)


## A slag ball arcs from the boss to the landing point in `seconds`.
func _lob(from: Vector2, to: Vector2, seconds: float) -> void:
	var ball := fx("forged/slag_ball", from, 34.0, 0.0, 1.0, seconds)
	if ball == null:
		return
	ball.create_tween().tween_method(func(t: float):
		if is_instance_valid(ball):
			ball.global_position = from.lerp(to, t) + Vector2(0, -sin(t * PI) * 120.0), 0.0, 1.0, seconds)


## 3. Chain Hook: a line toward the hero; a hit pulls the hero to the boss and a slam follows.
func _skill_chain_hook() -> void:
	var direction := to_hero()
	boss.face(direction)
	var start := boss.global_position
	var length := area("length")
	var seconds := windup()
	var hooked := [false]
	var world_node := world()
	telegraph([BossHazard.line(start, direction, length, area("width"))], seconds, dmg(), [],
		func(_hero): hooked[0] = true,
		func():
			BossFx.Strip.new().setup(world_node, "forged/chain_link", start, start + direction * length, 12.0, 0.35)
			BossFx.spawn(world_node, "forged/chain_hook_head", start + direction * length, 30.0, direction.angle(), 1.0, 0.35))
	if not await wait(seconds):
		return
	boss.play_attack_pose()
	if not hooked[0]:
		await wait(0.3)
		return
	var hero := player()
	if hero == null or not hero.has_method("apply_yank"):
		return
	var pull_time := v("pull_time")
	hero.apply_yank(boss.global_position + (hero.global_position - boss.global_position).normalized() * 56.0, pull_time)
	var chain := strip("forged/chain_link", boss.global_position, hero.global_position, 12.0, pull_time + 0.1)
	var elapsed := 0.0
	while elapsed < pull_time and alive():
		elapsed += boss.get_physics_process_delta_time()
		if is_instance_valid(chain) and is_instance_valid(hero):
			chain.place(boss.global_position, hero.global_position)
		await boss.get_tree().physics_frame
	if not alive():
		return
	var slam_radius := area("slam_radius")
	var slam_seconds := windup()
	var center := boss.global_position
	telegraph([BossHazard.circle(center, slam_radius)], slam_seconds, dmg("slam_damage"), [], Callable(),
		func(): BossFx.spawn(world_node, "forged/piston_impact", center, slam_radius * 2.4))
	if not await wait(maxf(0.0, slam_seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.4)


## 4. Furnace Pulse: inner circle, then outer ring, then inner again.
func _skill_furnace_pulse() -> void:
	var center := boss.global_position
	var inner := area("inner")
	var outer := area("outer")
	var world_node := world()
	for pulse in range(maxi(1, int(v("pulses")))):
		var seconds := windup()
		var shapes: Array = [BossHazard.circle(center, inner)] if pulse % 2 == 0 else BossHazard.ring(center, inner, outer)
		var size := inner * 2.4 if pulse % 2 == 0 else outer * 2.3
		telegraph(shapes, seconds, dmg(), [], Callable(), func(): BossFx.spawn(world_node, "forged/furnace_pulse", center, size))
		boss.play_attack_pose(seconds)
		if not await wait(seconds + 0.1):
			return


## U. Forge Eruption: the boss slides to the centre; lava creeps in from the edges (the safe
## circle shrinks to `safe_radius` over `duration`) while fire waves with gaps spread out.
func _skill_forge_eruption() -> void:
	boss.held = true
	var centre := floor_near(ROOM.get_center())
	# v0.8.4 arena: the centrepiece stands mid-room, so the eruption (and its safe circle) moves
	# down below it.
	var block := centrepiece_rect()
	if block.size != Vector2.ZERO:
		centre = floor_near(Vector2(block.get_center().x, minf(ROOM.end.y - 24.0, block.end.y + v("safe_radius") + 8.0)))
	var slide := create_slide(centre, v("slide_time"))
	if not await wait(v("slide_time")):
		return
	if slide != null and slide.is_valid():
		slide.kill()
	boss.global_position = ActorFeet.place(boss, centre)
	boss.play_attack_pose(0.5)
	var safe_radius := v("safe_radius")
	var start_radius := 0.0
	for corner in [ROOM.position, Vector2(ROOM.end.x, ROOM.position.y), ROOM.end, Vector2(ROOM.position.x, ROOM.end.y)]:
		start_radius = maxf(start_radius, centre.distance_to(corner))
	var duration := v("duration")
	# Lava telegraph: everything outside the final safe circle, gold edge.
	var seconds := windup()
	var outside: Array = []
	var hole := BossHazard.circle(centre, safe_radius, 48)
	var split := centre.x
	for half in [Rect2(ROOM.position, Vector2(split - ROOM.position.x, ROOM.size.y)), Rect2(Vector2(split, ROOM.position.y), Vector2(ROOM.end.x - split, ROOM.size.y))]:
		for piece in Geometry2D.clip_polygons(BossHazard.rect(half), hole):
			if not Geometry2D.is_polygon_clockwise(piece):
				outside.append(piece)
	telegraph(outside, seconds, 0.0, [hole])
	boss.log_telegraph(skill, seconds, true)
	announce_wave(-1, [centre + Vector2.RIGHT * safe_radius * 0.5])
	if not await wait(seconds):
		return
	var lava := zone(centre, start_radius, duration)
	lava.outside = true
	lava.room = ROOM
	lava.tick = v("lava_tick")
	lava.tick_damage = dmg("lava_damage")
	lava.color = Color(1.0, 0.34, 0.06, 0.38)
	lava.create_tween().tween_property(lava, "radius", safe_radius, duration * 0.85)
	var waves := maxi(1, int(v("waves")))
	var interval := duration / waves
	var gap_arc := deg_to_rad(v("gap_arc"))
	for wave in range(waves):
		var base := rng.randf() * TAU
		var gaps: Array = []
		for index in range(maxi(1, int(v("gaps")))):
			gaps.append([base + TAU * index / maxf(1.0, v("gaps")), gap_arc])
		var wave_seconds := windup()
		var safe_points: Array = []
		for gap in gaps:
			# Nearest standing spot along the gap (the arena eruption sits low in the room).
			var spot := centre + Vector2.RIGHT.rotated(float(gap[0])) * minf(90.0, safe_radius * 0.65)
			# Inside 40 px of the centre the wave ring never hits, so very short spots are safe too.
			for reach in [70.0, 55.0, 45.0, 35.0, 25.0, 15.0]:
				if walkable(spot):
					break
				spot = centre + Vector2.RIGHT.rotated(float(gap[0])) * reach
			safe_points.append(spot)
		var damage := dmg()
		var speed := v("wave_speed")
		var band := v("band")
		telegraph(BossHazard.ring(centre, 40.0, 90.0, gaps), wave_seconds, 0.0, BossHazard.ring_gaps(centre, 40.0, start_radius, gaps), Callable(), func():
			announce_wave(wave, safe_points)
			wave_ring(centre, speed, band, start_radius, damage, "forged/fire_wave", gaps))
		boss.log_telegraph(skill, wave_seconds, true)
		if not await wait(interval):
			return
	boss.held = false


## Slides the boss to `to` in `seconds` (no damage; walls are ignored, like a blink).
func create_slide(to: Vector2, seconds: float) -> Tween:
	boss.pixel_animator.set_motion("dash", to - boss.global_position)
	var tween := boss.create_tween()
	tween.tween_property(boss, "global_position", to, maxf(0.05, seconds)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return tween
