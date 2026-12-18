class_name BossHazard
extends Node2D
## v0.8.3 boss telegraph (code-drawn, docs/v082-boss-skills-spec.md section 1): red ground
## shapes fill from transparent to solid during the wind-up; when full, the hit lands on a hero
## standing inside a red shape and outside every gold safe shape. Gold outlines = safe zones.
## Shapes are world-space polygons (circles, rings, cones, lines, tiles, lanes).

signal landed(hit: bool)

const RED := Color(1.0, 0.16, 0.1)
const GOLD := Color(1.0, 0.83, 0.29)
const FILL_FROM := 0.08
const FILL_TO := 0.5

var polys: Array[PackedVector2Array] = []
var safe: Array[PackedVector2Array] = []
var windup := 0.55
var left := 0.55
var damage := 0.0
## Called with the hero when the hit lands on it.
var on_hit: Callable
## Called when the telegraph is full (hit or not), e.g. for art and follow-ups.
var on_land: Callable
var skill := ""
var _flash := 0.0
var _landed := false
var last_hit := false


## Telegraph node in `world`. Every damaging telegraph logs its wind-up on the boss (tests).
static func make(world: Node, boss: Node, skill_id: String, shapes: Array, safe_shapes: Array, seconds: float, hit_damage: float) -> BossHazard:
	var hazard := BossHazard.new()
	hazard.skill = skill_id
	for shape in shapes:
		hazard.polys.append(shape)
	for shape in safe_shapes:
		hazard.safe.append(shape)
	hazard.windup = maxf(0.01, seconds)
	hazard.left = hazard.windup
	hazard.damage = hit_damage
	if boss != null and boss.has_method("log_telegraph"):
		boss.log_telegraph(skill_id, seconds, hit_damage > 0.0)
	world.add_child(hazard)
	return hazard


func _ready() -> void:
	name = "BossHazard_" + skill
	add_to_group("room_effects")
	add_to_group("boss_spawned")
	add_to_group("boss_hazards")
	z_index = 0
	top_level = true
	global_position = Vector2.ZERO
	BossHazard.place_on_floor(self)


func progress() -> float:
	return 1.0 - clampf(left / maxf(windup, 0.001), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if _landed:
		_flash = maxf(0.0, _flash - delta)
		queue_redraw()
		if _flash <= 0.0:
			queue_free()
		return
	left = maxf(0.0, left - delta)
	queue_redraw()
	if left <= 0.0:
		_land()


func contains(point: Vector2) -> bool:
	return BossHazard.point_in(point, polys) and not BossHazard.point_in(point, safe)


func _land() -> void:
	_landed = true
	_flash = 0.14
	var player := BossHazard.hero(self)
	last_hit = false
	if damage > 0.0 and player != null and contains(player.global_position):
		last_hit = BossHazard.hurt(player, damage)
		if last_hit and on_hit.is_valid():
			on_hit.call(player)
	elif damage <= 0.0 and player != null and contains(player.global_position) and on_hit.is_valid():
		on_hit.call(player)
	if on_land.is_valid():
		on_land.call()
	landed.emit(last_hit)


func _draw() -> void:
	var fill := lerpf(FILL_FROM, FILL_TO, progress())
	if _landed:
		fill = 0.75 * (_flash / 0.14)
	for shape in polys:
		if shape.size() >= 3:
			draw_colored_polygon(shape, Color(RED, fill))
			draw_polyline(BossHazard.closed(shape), Color(RED, 0.9 if not _landed else fill), 2.0)
	for shape in safe:
		if shape.size() >= 3:
			draw_colored_polygon(shape, Color(GOLD, 0.16))
			draw_polyline(BossHazard.closed(shape), GOLD, 3.0)


# --- Shared helpers ------------------------------------------------------------------------------

## Floor drawing: right after the Arena (and the Collapsing Starfield dim) in the run scene, so it
## shows over the floor tiles and under every actor. A negative z would hide it under the floor.
static func place_on_floor(node: Node) -> void:
	var world := node.get_parent()
	if world == null:
		return
	var arena := world.get_node_or_null("Arena")
	if arena == null:
		return
	var index := arena.get_index()
	for dim in node.get_tree().get_nodes_in_group("boss_dim"):
		if dim != node and dim.get_parent() == world:
			index = maxi(index, dim.get_index())
	world.move_child.call_deferred(node, mini(index + 1, world.get_child_count() - 1))

static func hero(node: Node) -> Node2D:
	if node == null or not node.is_inside_tree():
		return null
	var player := node.get_tree().get_first_node_in_group("player") as Node2D
	if player == null or (player.has_method("is_combat_active") and not player.is_combat_active()):
		return null
	return player


## One boss hit: never more than boss.hit_cap_pct of the hero's max HP (after every multiplier).
static func capped(player: Node, amount: float) -> float:
	var max_hp := 100.0
	if player != null and "health" in player and player.health != null:
		max_hp = player.health.max_health
	return minf(amount, max_hp * GameData.boss_skills().value("hit_cap_pct"))


static func hurt(player: Node, amount: float) -> bool:
	if player == null or amount <= 0.0 or not player.has_method("take_damage"):
		return false
	return player.take_damage(BossHazard.capped(player, amount))


static func point_in(point: Vector2, shapes: Array) -> bool:
	for shape in shapes:
		if shape.size() >= 3 and Geometry2D.is_point_in_polygon(point, shape):
			return true
	return false


static func closed(shape: PackedVector2Array) -> PackedVector2Array:
	var result := shape.duplicate()
	if result.size() > 0:
		result.append(result[0])
	return result


static func circle(center: Vector2, radius: float, segments := 40) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		points.append(center + Vector2.RIGHT.rotated(TAU * index / segments) * radius)
	return points


## Annulus sector from angle a0 to a1 (radians). inner 0 = a pie slice (cone).
static func sector(center: Vector2, inner: float, outer: float, a0: float, a1: float, segments := 28) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments + 1):
		points.append(center + Vector2.RIGHT.rotated(lerpf(a0, a1, float(index) / segments)) * outer)
	if inner <= 0.5:
		points.append(center)
	else:
		for index in range(segments, -1, -1):
			points.append(center + Vector2.RIGHT.rotated(lerpf(a0, a1, float(index) / segments)) * inner)
	return points


## A full ring (inner..outer) as sectors; gaps = [[centre angle, arc], ...] are left out.
static func ring(center: Vector2, inner: float, outer: float, gaps := []) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for span in BossHazard.open_spans(gaps):
		result.append(BossHazard.sector(center, inner, outer, span.x, span.y, maxi(4, int((span.y - span.x) / TAU * 48.0))))
	return result


## The gold gap wedges of a ring (inner..outer).
static func ring_gaps(center: Vector2, inner: float, outer: float, gaps: Array) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for gap in gaps:
		var half := float(gap[1]) * 0.5
		result.append(BossHazard.sector(center, inner, outer, float(gap[0]) - half, float(gap[0]) + half, 8))
	return result


## Angle spans (x = from, y = to) of a full circle with the gaps removed.
static func open_spans(gaps: Array) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	if gaps.is_empty():
		spans.append(Vector2(0.0, PI))
		spans.append(Vector2(PI, TAU))
		return spans
	var sorted := gaps.duplicate()
	sorted.sort_custom(func(a, b): return wrapf(float(a[0]), 0.0, TAU) < wrapf(float(b[0]), 0.0, TAU))
	for index in range(sorted.size()):
		var this_gap: Array = sorted[index]
		var next_gap: Array = sorted[(index + 1) % sorted.size()]
		var from := wrapf(float(this_gap[0]), 0.0, TAU) + float(this_gap[1]) * 0.5
		var to := wrapf(float(next_gap[0]), 0.0, TAU) - float(next_gap[1]) * 0.5
		if index == sorted.size() - 1 or to <= from:
			to += TAU
		# Split long spans so each polygon stays convex enough to draw.
		var pieces := maxi(1, int(ceil((to - from) / (PI * 0.5))))
		for piece in range(pieces):
			spans.append(Vector2(lerpf(from, to, float(piece) / pieces), lerpf(from, to, float(piece + 1) / pieces)))
	return spans


## True when `angle` is inside one of the gaps.
static func in_gap(angle: float, gaps: Array) -> bool:
	for gap in gaps:
		if absf(angle_difference(angle, float(gap[0]))) <= float(gap[1]) * 0.5:
			return true
	return false


## A strip starting at `start` going `length` along `direction`, `width` wide.
static func line(start: Vector2, direction: Vector2, length: float, width: float) -> PackedVector2Array:
	var forward := direction.normalized()
	var side := forward.orthogonal() * width * 0.5
	var end := start + forward * length
	return PackedVector2Array([start + side, end + side, end - side, start - side])


static func rect(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])


## Clips a polygon to the room (lanes that cross the room diagonally).
static func clip(shape: PackedVector2Array, area: Rect2) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for piece in Geometry2D.intersect_polygons(shape, BossHazard.rect(area)):
		result.append(piece)
	return result
