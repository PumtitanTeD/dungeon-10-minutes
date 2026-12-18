class_name BossKit
extends RefCounted
## v0.8.3 base of the per-theme boss kits (stone / arcane / forged / root). A kit turns one skill
## id into telegraphs, waves, zones, obstacles, targets and orbs. Each skill is a coroutine
## `_skill_<id>()`; it returns when the boss may start its pause. Values come from
## BossSkillConfig as "<boss id>.<skill>.<value>".

const ROOM := Rect2(80.0, 50.0, 800.0, 440.0)

var boss: BossEnemy
var skill := ""
var ultimate := false
var rng := RandomNumberGenerator.new()


static func create(owner: BossEnemy) -> BossKit:
	var result: BossKit
	match owner.theme_id:
		"arcane_ruins":
			result = ArcaneKit.new()
		"forged_remnants":
			result = ForgedKit.new()
		"rootbound":
			result = RootKit.new()
		_:
			result = StoneKit.new()
	result.boss = owner
	result.rng.randomize()
	return result


## False when a skill cannot be used right now (e.g. clones still alive).
func can_cast(_skill_id: String) -> bool:
	return true


func cast(skill_id: String) -> void:
	skill = skill_id
	ultimate = skill_id == BossSkillConfig.ultimate_for(boss.boss_id)
	var method := "_skill_" + skill_id
	if not has_method(method):
		push_warning("BossKit: no skill " + skill_id)
		return
	await Callable(self, method).call()


# --- Values ----------------------------------------------------------------------------------------

func v(value_name: String) -> float:
	return GameData.boss_skills().value("%s.%s.%s" % [boss.boss_id, skill, value_name])


## A skill hit (phase 2 x1.15, mode, tier and clock); the hit cap applies when it lands.
func dmg(value_name := "damage") -> float:
	return boss.skill_damage(v(value_name), ultimate)


## An area value with the phase 2 and Endless area multipliers (not for Ultimates).
func area(value_name: String) -> float:
	return v(value_name) * (1.0 if ultimate else boss.area_mult())


## A projectile or landing-spot count with the Endless bonus.
func count(value_name := "count") -> int:
	return maxi(1, int(round(v(value_name))) + boss.count_bonus())


func windup(delay_name := "") -> float:
	return boss.windup(v(delay_name) if delay_name != "" else 0.0, ultimate)


# --- World -----------------------------------------------------------------------------------------

func alive() -> bool:
	return is_instance_valid(boss) and not boss.is_dead() and boss.is_inside_tree() and not boss.is_stunned()


func world() -> Node:
	return boss.get_parent()


func player() -> Node2D:
	return boss.target()


func hero_pos() -> Vector2:
	var hero := player()
	return hero.global_position if hero != null else boss.global_position + Vector2.RIGHT * 100.0


func to_hero() -> Vector2:
	var offset := hero_pos() - boss.global_position
	return offset.normalized() if offset.length_squared() > 0.01 else Vector2.RIGHT


## Waits game time (pauses with the tree: menus, level-up freeze). False if the boss is gone.
func wait(seconds: float) -> bool:
	if not alive():
		return false
	if seconds > 0.0:
		await boss.get_tree().create_timer(seconds, false, true).timeout
	return alive()


func layout() -> RoomLayout:
	var scene := world()
	if scene != null and "arena" in scene and scene.arena != null:
		return scene.arena.layout
	return null


## Floor a hero can stand on (not a wall, pillar or pit).
func walkable(point: Vector2) -> bool:
	if not ROOM.grow(-8.0).has_point(point):
		return false
	var room_layout := layout()
	return room_layout == null or room_layout.is_walkable(RoomLayout.world_to_cell(point))


## v0.8.4 boss arena: world rect of the centrepiece ("C" cells), or an empty rect.
func centrepiece_rect() -> Rect2:
	var room_layout := layout()
	if room_layout == null:
		return Rect2()
	var rects := room_layout.merged_rects("C")
	if rects.is_empty():
		return Rect2()
	var result := RoomLayout.cell_rect_to_world(rects[0])
	for rect in rects:
		result = result.merge(RoomLayout.cell_rect_to_world(rect))
	return result


## v0.8.4: gold safe zones never cover the arena centrepiece: each safe shape is cut to the room
## around it (4 strips, so no polygon holes).
func clip_safe(safe: Array) -> Array:
	var block := centrepiece_rect()
	if block.size == Vector2.ZERO or safe.is_empty():
		return safe
	var strips := [
		Rect2(ROOM.position, Vector2(block.position.x - ROOM.position.x, ROOM.size.y)),
		Rect2(Vector2(block.end.x, ROOM.position.y), Vector2(ROOM.end.x - block.end.x, ROOM.size.y)),
		Rect2(Vector2(block.position.x, ROOM.position.y), Vector2(block.size.x, block.position.y - ROOM.position.y)),
		Rect2(Vector2(block.position.x, block.end.y), Vector2(block.size.x, ROOM.end.y - block.end.y)),
	]
	var result: Array = []
	for shape in safe:
		if not overlaps_centrepiece(shape):
			result.append(shape)
			continue
		for strip: Rect2 in strips:
			if strip.size.x <= 0.0 or strip.size.y <= 0.0:
				continue
			for piece in Geometry2D.intersect_polygons(shape, BossHazard.rect(strip)):
				if piece.size() >= 3:
					result.append(piece)
	return result


## True when a safe shape would overlap the arena centrepiece (safe zones never do).
func overlaps_centrepiece(shape: PackedVector2Array) -> bool:
	var block := centrepiece_rect()
	if block.size == Vector2.ZERO or shape.is_empty():
		return false
	var box := PackedVector2Array([block.position, Vector2(block.end.x, block.position.y), block.end, Vector2(block.position.x, block.end.y)])
	return not Geometry2D.intersect_polygons(shape, box).is_empty()


func clamp_room(point: Vector2, margin := 24.0) -> Vector2:
	return point.clamp(ROOM.position + Vector2.ONE * margin, ROOM.end - Vector2.ONE * margin)


## A walkable point near `point` (spiral search), or `point` itself.
func floor_near(point: Vector2, search := 96.0) -> Vector2:
	var start := clamp_room(point)
	if walkable(start):
		return start
	for ring in range(1, 7):
		for step in range(8):
			var at := clamp_room(start + Vector2.RIGHT.rotated(TAU * step / 8.0) * search * ring / 6.0)
			if walkable(at):
				return at
	return start


## The first walkable cell centre inside a polygon (a spot a hero can really stand on).
func floor_in(shape: PackedVector2Array) -> Vector2:
	var bounds := Rect2(shape[0], Vector2.ZERO)
	for point in shape:
		bounds = bounds.expand(point)
	var center := bounds.get_center()
	var best := Vector2.INF
	var best_distance := INF
	for x in range(int(bounds.position.x) + 16, int(bounds.end.x), 16):
		for y in range(int(bounds.position.y) + 16, int(bounds.end.y), 16):
			var at := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(at, shape) and walkable(at) and at.distance_to(center) < best_distance:
				best = at
				best_distance = at.distance_to(center)
	return best if best != Vector2.INF else center


# --- Building blocks -------------------------------------------------------------------------------

## A red telegraph that hits when it fills. Returns the hazard; await `wait(seconds)` to sync.
func telegraph(shapes: Array, seconds: float, damage: float, safe := [], on_hit := Callable(), on_land := Callable()) -> BossHazard:
	var hazard := BossHazard.make(world(), boss, skill, shapes, clip_safe(safe), seconds, damage)
	hazard.on_hit = on_hit
	hazard.on_land = on_land
	return hazard


func fx(kind: String, at: Vector2, width: float, angle := 0.0, alpha := 1.0, life := 0.0) -> AnimatedSprite2D:
	return BossFx.spawn(world(), kind, at, width, angle, alpha, life)


func strip(kind: String, from: Vector2, to: Vector2, thickness: float, life := 0.0, alpha := 1.0) -> BossFx.Strip:
	return BossFx.Strip.new().setup(world(), kind, from, to, thickness, life, alpha)


func zone(center: Vector2, radius: float, seconds: float) -> BossZone:
	var result := BossZone.new()
	result.center = center
	result.radius = radius
	result.duration = seconds
	result.boss = boss
	world().add_child(result)
	return result


func wave_ring(center: Vector2, speed: float, band: float, max_distance: float, damage: float, look: String, gaps := [], dash_pass := false) -> BossWave:
	var result := BossWave.new()
	result.mode = "ring"
	result.center = center
	result.speed = speed
	result.band = band
	result.max_distance = max_distance
	result.damage = damage
	result.look = look
	result.gaps = gaps
	result.dash_pass = dash_pass
	world().add_child(result)
	return result


func wave_line(start: Vector2, direction: Vector2, length: float, width: float, speed: float, damage: float, look: String) -> BossWave:
	var result := BossWave.new()
	result.mode = "line"
	result.center = start
	result.direction = direction.normalized()
	result.max_distance = length
	result.width = width
	result.speed = speed
	result.damage = damage
	result.look = look
	world().add_child(result)
	return result


func orb(at: Vector2, velocity: Vector2, damage: float, look: String, width: float, life := 4.0, steer := 0.0) -> BossOrb:
	var result := BossOrb.new()
	result.velocity = velocity
	result.damage = damage
	result.look = look
	result.art_width = width
	result.life = life
	result.steer_deg = steer
	world().add_child(result)
	result.global_position = at
	return result


func obstacle(at: Vector2, radius: float, seconds: float, look: String, break_look: String, width: float, contact := 0.0) -> BossObstacle:
	var result := BossObstacle.new()
	result.radius = radius
	result.duration = seconds
	result.look = look
	result.break_look = break_look
	result.art_width = width
	result.contact_damage = contact
	result.position = at
	world().add_child(result)
	return result


func target_object(at: Vector2, hp: float, hurt_size: Vector2, burst: String, burst_width: float) -> BossTarget:
	var result := BossTarget.new()
	result.hp = hp
	result.hurt_size = hurt_size
	result.burst_look = burst
	result.burst_width = burst_width
	result.position = at
	world().add_child(result)
	return result


## Points spread around `center`: the first on it, the rest `spread` px away at random angles,
## at least `gap` px apart, on walkable floor.
func scatter(center: Vector2, amount: int, spread: float, gap: float, first_on_center := true) -> Array[Vector2]:
	var points: Array[Vector2] = []
	if first_on_center:
		points.append(floor_near(center))
	var tries := 0
	while points.size() < amount and tries < amount * 30:
		tries += 1
		var at := center + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(spread * 0.45, spread)
		at = clamp_room(at)
		if not walkable(at):
			continue
		var ok := true
		for other in points:
			if other.distance_to(at) < gap:
				ok = false
				break
		if ok:
			points.append(at)
	while points.size() < amount:
		points.append(clamp_room(center + Vector2.RIGHT.rotated(rng.randf() * TAU) * spread))
	return points


## Ultimate wave bookkeeping (tests teleport a hero to a safe point).
func announce_wave(index: int, safe_points: Array) -> void:
	# v0.8.4: a safe spot never sits on the arena centrepiece.
	var block := centrepiece_rect().grow(16.0)
	var points: Array = []
	for point in safe_points:
		points.append(floor_near(point + Vector2(0, block.end.y - point.y + 8.0)) if block.size != Vector2.ZERO and block.has_point(point) else point)
	boss.ultimate_wave.emit(index, points)


func shake(pixels := 4.0, seconds := 0.18) -> void:
	var scene := world()
	if scene != null and "camera" in scene and scene.camera != null:
		CombatFeel.shake(scene.camera, pixels, seconds)
