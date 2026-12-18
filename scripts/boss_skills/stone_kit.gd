class_name StoneKit
extends BossKit
## v0.8.3 Stonebound kit: Ancient Guardian (Mini) and Temple Colossus (Final).


# --- Ancient Guardian ------------------------------------------------------------------------------

## 1. Rune Cleave: a cone in front of the boss.
func _skill_rune_cleave() -> void:
	var direction := to_hero()
	boss.face(direction)
	var center := boss.global_position
	var radius := area("radius")
	var arc := deg_to_rad(v("arc"))
	var angle := direction.angle()
	var seconds := windup()
	var world_node := world()
	telegraph([BossHazard.sector(center, 0.0, radius, angle - arc * 0.5, angle + arc * 0.5)], seconds, dmg(), [], Callable(),
		func(): BossFx.spawn(world_node, "stone/rune_cleave", center + direction * radius * 0.45, radius * 1.7, angle))
	if not await wait(maxf(0.0, seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.4)


## 2. Shield Charge: a line; hitting a wall, pillar or pit stuns the boss (punish window).
func _skill_shield_charge() -> void:
	var direction := to_hero()
	boss.face(direction)
	var length := area("length")
	var seconds := windup()
	telegraph([BossHazard.line(boss.global_position, direction, length, area("width"))], seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	fx("stone/shield_charge_trail", boss.global_position + direction * 30.0, 90.0, direction.angle())
	boss.start_charge(direction, length, v("speed"), dmg(), v("stun"))
	while alive() and boss.is_charging():
		await boss.get_tree().physics_frame
	await wait(0.2)


## 3. Rune Circles: one under the hero and more near it; they erupt after `delay`.
func _skill_rune_circles() -> void:
	boss.play_attack_pose()
	var radius := area("radius")
	var seconds := windup("delay")
	var points := scatter(hero_pos(), count(), area("spread"), radius * 1.6)
	var world_node := world()
	for point in points:
		var at: Vector2 = point
		telegraph([BossHazard.circle(at, radius)], seconds, dmg(), [], Callable(),
			func(): BossFx.spawn(world_node, "stone/rune_circle_erupt", at, radius * 2.4))
	await wait(seconds + 0.2)


# --- Temple Colossus -------------------------------------------------------------------------------

## 1. Hammer Slam: a circle around the boss; cracks the floor (visual only).
func _skill_hammer_slam() -> void:
	var center := boss.global_position
	var radius := area("radius")
	var seconds := windup()
	var world_node := world()
	telegraph([BossHazard.circle(center, radius)], seconds, dmg(), [], Callable(), func():
		BossFx.spawn(world_node, "stone/hammer_slam", center, radius * 2.3)
		var cracks := Cracks.new()
		cracks.center = center
		cracks.radius = radius
		world_node.add_child(cracks))
	if not await wait(maxf(0.0, seconds - 0.2)):
		return
	boss.play_attack_pose()
	await wait(0.2)
	shake(5.0, 0.2)
	await wait(0.3)


## 2. Falling Pillars: circles around the hero; the pillars land on frame 03 and stay as
## obstacles (not on the hero or the boss).
func _skill_falling_pillars() -> void:
	boss.play_attack_pose()
	var radius := area("radius")
	var seconds := windup("delay")
	var points := scatter(hero_pos(), count(), area("spread"), radius * 2.0 + 8.0)
	for point in points:
		telegraph([BossHazard.circle(point, radius)], seconds, dmg())
	var fall_time := 3.0 / float(BossFx.KINDS["stone/pillar_fall"][1])
	if not await wait(maxf(0.0, seconds - fall_time)):
		return
	var falls: Array[BossFx.PillarFall] = []
	for point in points:
		falls.append(BossFx.PillarFall.new().setup(world(), point, radius * 1.3))
	if not await wait(fall_time + 0.02):
		for fall in falls:
			if is_instance_valid(fall):
				fall.queue_free()
		return
	shake(4.0, 0.15)
	var hero := player()
	for index in range(points.size()):
		var at: Vector2 = points[index]
		fx("stone/pillar_dust", at + Vector2(0, -6), radius * 2.2)
		if is_instance_valid(falls[index]):
			falls[index].queue_free()
		var blocked := (hero != null and hero.global_position.distance_to(at) < radius + 14.0) or boss.global_position.distance_to(at) < radius + 44.0
		if not blocked:
			obstacle(at, radius * 0.5, v("obstacle_time"), "stone/pillar_fall", "stone/pillar_dust", radius * 1.3)
	await wait(0.2)


## 3. Shockwave Rings: rings expanding from the boss, `interval` apart; Dash through them.
func _skill_shockwave_rings() -> void:
	var center := boss.global_position
	var seconds := windup()
	var max_radius := area("max_radius")
	telegraph(BossHazard.ring(center, 30.0, 70.0), seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	boss.play_attack_pose()
	for index in range(int(v("rings"))):
		wave_ring(center, v("speed"), v("band"), max_radius, dmg(), "stone/shockwave_ring", [], true)
		shake(3.0, 0.1)
		if not await wait(v("interval")):
			return
	await wait(0.3)


## 4. Earthsplitter: a line of stone spikes running along the ground toward the hero.
func _skill_earthsplitter() -> void:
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
	wave_line(start, direction, length, width, v("speed"), dmg(), "stone/stone_spike")
	await wait(0.4)


## U. Cathedral Collapse: the room is a 3x3 grid; every tile but the gold safe tiles gets a
## falling ceiling; `waves` waves and the safe tiles move each wave.
func _skill_cathedral_collapse() -> void:
	boss.held = true
	boss.play_attack_pose(0.5)
	var tiles: Array[Rect2] = []
	var size := ROOM.size / 3.0
	for row in range(3):
		for column in range(3):
			tiles.append(Rect2(ROOM.position + Vector2(column * size.x, row * size.y), size))
	var previous: Array = []
	var safe_count := clampi(int(v("safe_tiles")), 1, 8)
	for wave in range(int(v("waves"))):
		# Safe tiles: never last wave's, and only tiles with floor to stand on.
		var candidates: Array = []
		for index in range(tiles.size()):
			if index not in previous and walkable(floor_in(BossHazard.rect(tiles[index]))) and not overlaps_centrepiece(BossHazard.rect(tiles[index])):
				candidates.append(index)
		if candidates.size() < safe_count:
			candidates = range(tiles.size()).filter(func(index): return index not in previous and not overlaps_centrepiece(BossHazard.rect(tiles[index])))
		var safe_ids: Array = []
		while safe_ids.size() < safe_count and not candidates.is_empty():
			safe_ids.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
		previous = safe_ids
		var danger: Array = []
		var safe: Array = []
		var safe_points: Array = []
		for index in range(tiles.size()):
			if index in safe_ids:
				safe.append(BossHazard.rect(tiles[index].grow(-2.0)))
				safe_points.append(floor_in(BossHazard.rect(tiles[index].grow(-12.0))))
			else:
				danger.append(BossHazard.rect(tiles[index]))
		var seconds := windup()
		announce_wave(wave, safe_points)
		var world_node := world()
		var falling: Array[Rect2] = []
		for index in range(tiles.size()):
			if index not in safe_ids:
				falling.append(tiles[index])
		telegraph(danger, seconds, dmg(), safe, Callable(), func():
			for tile in falling:
				for drop in range(3):
					BossFx.spawn(world_node, "stone/ceiling_debris", tile.position + tile.size * Vector2(0.25 + 0.25 * drop, 0.35 + 0.15 * (drop % 2)), tile.size.x * 0.42))
		if not await wait(seconds):
			return
		shake(6.0, 0.25)
		if not await wait(v("wave_gap")):
			return
	boss.held = false


## Hammer Slam floor cracks (visual only, fade out).
class Cracks extends Node2D:
	var center := Vector2.ZERO
	var radius := 120.0
	var _left := 1.4
	var _lines: Array[PackedVector2Array] = []

	func _ready() -> void:
		add_to_group("room_effects")
		add_to_group("boss_spawned")
		z_index = 0
		top_level = true
		global_position = Vector2.ZERO
		BossHazard.place_on_floor(self)
		var random := RandomNumberGenerator.new()
		random.randomize()
		for index in range(7):
			var angle := TAU * index / 7.0 + random.randf_range(-0.3, 0.3)
			var points := PackedVector2Array([center])
			var at := center
			for step in range(4):
				at += Vector2.RIGHT.rotated(angle + random.randf_range(-0.5, 0.5)) * radius * 0.24
				points.append(at)
			_lines.append(points)

	func _process(delta: float) -> void:
		_left -= delta
		queue_redraw()
		if _left <= 0.0:
			queue_free()

	func _draw() -> void:
		var alpha := clampf(_left / 0.6, 0.0, 1.0)
		for points in _lines:
			draw_polyline(points, Color(0.08, 0.06, 0.05, 0.8 * alpha), 3.0)
			draw_polyline(points, Color(0.85, 0.55, 0.3, 0.35 * alpha), 1.0)
