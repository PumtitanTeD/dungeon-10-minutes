class_name ArcaneKit
extends BossKit
## v0.8.3 Arcane Echo kit: Aether Bishop (Mini) and Astral Nexus (Final).

## Mirror Images clones: the boss sprite tinted cyan and semi-transparent (owner art note).
const CLONE_TINT := Color(0.45, 1.0, 1.0, 0.55)


func can_cast(skill_id: String) -> bool:
	if skill_id == "mirror_images":
		return boss.get_tree().get_nodes_in_group("boss_clones").is_empty()
	return true


# --- Aether Bishop ---------------------------------------------------------------------------------

## 1. Arcane Bolts: a fan of slow orbs that steer slightly toward the hero.
func _skill_arcane_bolts() -> void:
	var direction := to_hero()
	boss.face(direction)
	var amount := count()
	var spread := deg_to_rad(v("spread"))
	var seconds := windup()
	var angles: Array[float] = []
	for index in range(amount):
		var share := 0.0 if amount == 1 else float(index) / (amount - 1) - 0.5
		angles.append(direction.angle() + share * spread * 2.0)
	var lines: Array = []
	for angle in angles:
		lines.append(BossHazard.line(boss.global_position, Vector2.RIGHT.rotated(angle), 150.0, 14.0))
	telegraph(lines, seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	boss.play_attack_pose()
	for angle in angles:
		orb(boss.global_position + Vector2.RIGHT.rotated(angle) * 24.0, Vector2.RIGHT.rotated(angle) * v("speed"), dmg(), "arcane/arcane_orb", 30.0, v("life"), v("steer"))
	await wait(0.3)


## 2. Blink Nova: marks a spot behind the hero, blinks there, then a nova.
func _skill_blink_nova() -> void:
	var away := to_hero()
	var spot := floor_near(hero_pos() + away * v("behind"))
	var radius := area("radius")
	var seconds := windup()
	var world_node := world()
	telegraph([BossHazard.circle(spot, radius)], seconds, dmg(), [], Callable(),
		func(): BossFx.spawn(world_node, "arcane/gravity_burst", spot, radius * 2.4))
	if not await wait(seconds * 0.55):
		return
	boss.held = true
	fx("arcane/blink", boss.global_position + Vector2(0, -30), 120.0)
	boss.global_position = ActorFeet.place(boss, spot)
	fx("arcane/blink", spot + Vector2(0, -30), 120.0)
	boss.face(hero_pos() - spot)
	if not await wait(seconds * 0.45):
		return
	boss.play_attack_pose()
	boss.held = false
	await wait(0.3)


## 3. Prayer Beams: beams in a cross rotating slowly around the boss; a touch hurts at most
## once per `tick`.
func _skill_prayer_beams() -> void:
	var beams := maxi(1, int(v("beams")))
	var length := area("length")
	var width := area("width")
	var turn := deg_to_rad(v("turn"))
	var start := to_hero().angle() + PI / beams
	var seconds := windup()
	var center := boss.global_position
	var shapes: Array = []
	for index in range(beams):
		shapes.append(BossHazard.line(center, Vector2.RIGHT.rotated(start + TAU * index / beams), length, width))
	telegraph(shapes, seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	boss.play_attack_pose(0.5)
	var strips: Array[BossFx.Strip] = []
	for index in range(beams):
		strips.append(strip("arcane/prayer_beam", center, center + Vector2.RIGHT * length, width * 1.6))
	var elapsed := 0.0
	var tick_left := 0.0
	var damage := dmg()
	while elapsed < v("duration") and alive():
		var delta := boss.get_physics_process_delta_time()
		elapsed += delta
		tick_left -= delta
		var angle := start + turn * elapsed
		var hero := player()
		for index in range(beams):
			var direction := Vector2.RIGHT.rotated(angle + TAU * index / beams)
			if is_instance_valid(strips[index]):
				strips[index].place(center, center + direction * length)
			if hero != null and tick_left <= 0.0:
				var offset := hero.global_position - center
				var along := offset.dot(direction)
				if along >= 0.0 and along <= length and absf(offset.dot(direction.orthogonal())) <= width * 0.5 + 8.0:
					BossHazard.hurt(hero, damage)
					tick_left = v("tick")
		await boss.get_tree().physics_frame
	for beam in strips:
		if is_instance_valid(beam):
			beam.queue_free()


# --- Astral Nexus ----------------------------------------------------------------------------------

## 1. Star Spiral: orbs in a 2-arm spiral.
func _skill_star_spiral() -> void:
	var amount := count()
	var arms := maxi(1, int(v("arms")))
	var base := to_hero().angle()
	var seconds := windup()
	var shapes: Array = []
	for arm in range(arms):
		shapes.append(BossHazard.line(boss.global_position, Vector2.RIGHT.rotated(base + TAU * arm / arms), 190.0, 18.0))
	shapes.append(BossHazard.circle(boss.global_position, 60.0))
	telegraph(shapes, seconds, 0.0)
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	boss.play_attack_pose(0.6)
	var step := v("emit_time") / maxf(1.0, float(amount))
	var damage := dmg()
	for index in range(amount):
		var arm := index % arms
		var angle := base + TAU * arm / arms + float(index / arms) * 0.32
		orb(boss.global_position + Vector2.RIGHT.rotated(angle) * 30.0, Vector2.RIGHT.rotated(angle) * v("speed"), damage, "arcane/star_orb", 22.0, 4.0)
		if not await wait(step):
			return
	await wait(0.2)


## 2. Gravity Well: a circle pulls the hero to its centre for `pull_time`; the centre then
## explodes (its telegraph fills during the pull).
func _skill_gravity_well() -> void:
	var center := floor_near(hero_pos())
	var radius := area("radius")
	var core := area("core")
	var seconds := windup()
	telegraph([BossHazard.circle(center, radius)], seconds, 0.0)
	if not await wait(seconds):
		return
	boss.play_attack_pose()
	var pull_time := maxf(v("pull_time"), GameData.difficulty().ai_min_telegraph)
	var well := zone(center, radius, pull_time)
	well.pull_speed = v("pull_speed")
	well.color = Color(0.45, 0.3, 1.0, 0.12)
	well.add_art(fx("arcane/gravity_well", center, radius * 2.2, 0.0, 0.85, pull_time))
	var world_node := world()
	telegraph([BossHazard.circle(center, core)], pull_time, dmg(), [], Callable(),
		func(): BossFx.spawn(world_node, "arcane/gravity_burst", center, core * 3.2))
	await wait(pull_time + 0.1)


## 3. Meteor Fall: big circles one after another, each aimed where the hero is.
func _skill_meteor_fall() -> void:
	var radius := area("radius")
	var seconds := windup()
	var world_node := world()
	for index in range(count()):
		var center := clamp_room(hero_pos())
		telegraph([BossHazard.circle(center, radius)], seconds, dmg(), [], Callable(),
			func():
				BossFx.spawn(world_node, "arcane/meteor_impact", center, radius * 2.5)
				shake(4.0, 0.15))
		_drop_meteor(center, seconds, radius)
		boss.play_attack_pose()
		if not await wait(v("interval")):
			return
	await wait(seconds)


func _drop_meteor(center: Vector2, seconds: float, radius: float) -> void:
	var fall := minf(0.4, seconds)
	if not await wait(seconds - fall):
		return
	var meteor := fx("arcane/meteor", center + Vector2(-60, -220), radius * 1.1, 0.0, 1.0, fall + 0.05)
	if meteor != null:
		meteor.create_tween().tween_property(meteor, "global_position", center + Vector2(0, -radius * 0.4), fall)


## 4. Mirror Images: clones appear and fire bolts; one hit kills a clone.
func _skill_mirror_images() -> void:
	var clones := maxi(1, int(v("clones")))
	var base := rng.randf() * TAU
	var seconds := windup()
	var spots: Array[Vector2] = []
	for index in range(clones):
		spots.append(floor_near(hero_pos() + Vector2.RIGHT.rotated(base + TAU * index / clones) * v("distance")))
	var shapes: Array = []
	for spot in spots:
		shapes.append(BossHazard.circle(spot, 26.0, 20))
	telegraph(shapes, seconds, 0.0)
	# The clones fire (each volley has its own aim telegraph).
	boss.log_telegraph(skill, seconds, true)
	if not await wait(seconds):
		return
	boss.play_attack_pose()
	for spot in spots:
		_run_clone(_make_clone(spot))
	await wait(0.2)


func _make_clone(spot: Vector2) -> BossTarget:
	var size: Vector2 = DamageHurtbox.SIZES.get(boss.boss_id, Vector2(80, 80)) * 0.55
	var clone := target_object(spot, 0.01, size, "arcane/blink", 110.0)
	clone.hurt_offset = Vector2(0, boss.pixel_animator.position.y)
	clone.add_to_group("boss_clones")
	var body := AnimatedSprite2D.new()
	body.sprite_frames = boss.pixel_animator.sprite_frames
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.scale = boss.pixel_animator.scale
	body.position = boss.pixel_animator.position
	body.modulate = CLONE_TINT
	var idle := "idle_down"
	if body.sprite_frames != null and body.sprite_frames.has_animation(idle):
		body.play(idle)
	clone.add_child(body)
	var shimmer := BossFx.spawn(clone, "arcane/clone_shimmer", spot, 110.0, 0.0, 0.9)
	if shimmer != null:
		shimmer.position = Vector2(0, boss.pixel_animator.position.y)
	return clone


## A clone fires bolts at the hero (each volley has its own aim-line telegraph) until it is hit
## or its time is up.
func _run_clone(clone: BossTarget) -> void:
	var elapsed := 0.0
	var duration := v("duration")
	var bolt_count := count()
	var damage := dmg()
	var speed := v("speed")
	var interval := v("volley_interval")
	var clone_skill := skill
	while is_instance_valid(clone) and alive() and elapsed < duration:
		var seconds := boss.windup()
		var pause := maxf(0.0, interval - seconds)
		if not await wait(pause):
			break
		elapsed += pause
		if not is_instance_valid(clone):
			return
		var from := clone.global_position + Vector2(0, -20)
		var direction := (hero_pos() - from).normalized()
		var aim := BossHazard.make(world(), boss, clone_skill, [BossHazard.line(from, direction, 220.0, 12.0)], [], seconds, 0.0)
		boss.log_telegraph(clone_skill, seconds, true)
		aim.name = "CloneAim"
		if not await wait(seconds):
			break
		elapsed += seconds
		if not is_instance_valid(clone):
			return
		for index in range(bolt_count):
			var angle := direction.angle() + (index - (bolt_count - 1) * 0.5) * 0.18
			orb(from, Vector2.RIGHT.rotated(angle) * speed, damage, "arcane/star_orb", 22.0, 3.0)
	if is_instance_valid(clone):
		clone.queue_free()


## U. Collapsing Starfield: the room dims; lasers sweep it in lanes with 1-2 gold gaps:
## horizontal, then vertical, then diagonal.
func _skill_collapsing_starfield() -> void:
	boss.held = true
	boss.play_attack_pose(0.5)
	var dim := Dim.new()
	dim.alpha = v("dim")
	world().add_child(dim)
	# Let the dim take its floor slot first (telegraphs go after it).
	await boss.get_tree().process_frame
	var lanes := maxi(2, int(v("lanes")))
	var orientations := [Vector2.RIGHT, Vector2.DOWN, Vector2(1, 1).normalized()]
	for sweep in range(int(v("sweeps"))):
		var along: Vector2 = orientations[sweep % orientations.size()]
		var across := along.orthogonal()
		var spans := _lane_spans(across, lanes)
		var lane_shapes: Array = []
		for span in spans:
			var mid := ROOM.get_center() + across * ((span.x + span.y) * 0.5)
			var shape := BossHazard.line(mid - along * 1200.0, along, 2400.0, span.y - span.x)
			lane_shapes.append(BossHazard.clip(shape, ROOM))
		# 1-2 safe lanes (gold), preferring lanes with floor to stand on.
		var gap_count := rng.randi_range(1, maxi(1, int(v("gaps"))))
		var candidates: Array = []
		for index in range(lanes):
			if not lane_shapes[index].is_empty() and walkable(floor_in(lane_shapes[index][0])) and not overlaps_centrepiece(lane_shapes[index][0]):
				candidates.append(index)
		if candidates.size() < gap_count:
			candidates = range(lanes)
		var safe_ids: Array = []
		while safe_ids.size() < gap_count and not candidates.is_empty():
			safe_ids.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
		var danger: Array = []
		var safe: Array = []
		var safe_points: Array = []
		var beams: Array[Vector2] = []
		for index in range(lanes):
			for piece in lane_shapes[index]:
				if index in safe_ids:
					safe.append(piece)
					safe_points.append(floor_in(piece))
				else:
					danger.append(piece)
			if index not in safe_ids:
				beams.append(Vector2((spans[index].x + spans[index].y) * 0.5, spans[index].y - spans[index].x))
		var seconds := windup()
		announce_wave(sweep, safe_points)
		var world_node := world()
		telegraph(danger, seconds, dmg(), safe, Callable(), func():
			for beam in beams:
				var mid := ROOM.get_center() + across * beam.x
				var from := mid - along * 700.0
				var to := mid + along * 700.0
				var clipped := Geometry2D.clip_polyline_with_polygon(PackedVector2Array([from, to]), BossHazard.rect(ROOM))
				for piece in clipped:
					if piece.size() >= 2:
						BossFx.Strip.new().setup(world_node, "arcane/laser", piece[0], piece[piece.size() - 1], minf(beam.y * 0.7, 56.0), 0.4))
		if not await wait(seconds):
			break
		shake(5.0, 0.2)
		if not await wait(v("wave_gap")):
			break
	if is_instance_valid(dim):
		dim.queue_free()
	boss.held = false


## Lane spans (offset range along `across`, from the room centre) covering the room.
func _lane_spans(across: Vector2, lanes: int) -> Array[Vector2]:
	var low := INF
	var high := -INF
	for corner in [ROOM.position, Vector2(ROOM.end.x, ROOM.position.y), ROOM.end, Vector2(ROOM.position.x, ROOM.end.y)]:
		var offset: float = (corner - ROOM.get_center()).dot(across)
		low = minf(low, offset)
		high = maxf(high, offset)
	var result: Array[Vector2] = []
	var step := (high - low) / lanes
	for index in range(lanes):
		result.append(Vector2(low + step * index, low + step * (index + 1)))
	return result


## The darkened room during Collapsing Starfield (under telegraphs and actors).
class Dim extends Node2D:
	var alpha := 0.45

	func _ready() -> void:
		add_to_group("room_effects")
		add_to_group("boss_spawned")
		add_to_group("boss_dim")
		z_index = 0
		top_level = true
		global_position = Vector2.ZERO
		BossHazard.place_on_floor(self)

	func _draw() -> void:
		draw_rect(BossKit.ROOM, Color(0.02, 0.02, 0.08, alpha))
