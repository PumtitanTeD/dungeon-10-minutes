class_name BossZone
extends Node2D
## v0.8.3 lingering boss area (lava strips and pools, steam and spore clouds, the gravity well,
## the Forge Eruption lava). Visible for its whole life; it is the hazard's own telegraph.
## - dps: damage per second on the hero inside, dealt every `tick` seconds (capped like any boss hit);
## - slow: the hero is slowed while inside (refreshed every frame, ends soon after leaving);
## - heal_pct: the boss heals this share of its max HP per second while standing inside;
## - pull_speed: pulls the hero toward `center` (px/s);
## - outside: the danger is everything OUTSIDE the circle (Forge Eruption lava).

var shape: PackedVector2Array = PackedVector2Array()
var center := Vector2.ZERO
var radius := 60.0
var outside := false
var duration := 2.0
var left := 2.0
var dps := 0.0
var tick := 0.5
var tick_damage := -1.0
var slow := 0.0
var heal_pct := 0.0
var pull_speed := 0.0
var boss: Node2D
var color := Color(1.0, 0.4, 0.1, 0.28)
var room := Rect2(80, 50, 800, 440)
var _tick_left := 0.0
var _art: Array[Node2D] = []


func _ready() -> void:
	name = "BossZone"
	add_to_group("room_effects")
	add_to_group("boss_spawned")
	add_to_group("boss_zones")
	z_index = 0
	top_level = true
	global_position = Vector2.ZERO
	BossHazard.place_on_floor(self)
	left = duration
	_tick_left = 0.0


func add_art(node: Node2D) -> void:
	if node != null:
		_art.append(node)


func contains(point: Vector2) -> bool:
	if outside:
		return point.distance_to(center) > radius
	if shape.size() >= 3:
		return Geometry2D.is_point_in_polygon(point, shape)
	return point.distance_to(center) <= radius


func _physics_process(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		for node in _art:
			if is_instance_valid(node):
				node.queue_free()
		queue_free()
		return
	var player := BossHazard.hero(self)
	if player != null and contains(player.global_position):
		if slow > 0.0 and player.has_method("apply_slow"):
			player.apply_slow(slow, 0.2)
		if pull_speed > 0.0 and player.has_method("apply_pull"):
			player.apply_pull(center, pull_speed, 0.1)
		_tick_left -= delta
		if (dps > 0.0 or tick_damage > 0.0) and _tick_left <= 0.0:
			_tick_left = tick
			BossHazard.hurt(player, tick_damage if tick_damage > 0.0 else dps * tick)
	else:
		_tick_left = minf(_tick_left, 0.0)
	if heal_pct > 0.0 and is_instance_valid(boss) and not boss.is_dead() and contains(boss.global_position):
		boss.heal_fraction(heal_pct * delta)
	queue_redraw()


func _draw() -> void:
	var fade := clampf(left / 0.3, 0.0, 1.0)
	if outside:
		# Lava everywhere outside the safe circle (gold edge).
		var hole := BossHazard.circle(center, radius, 48)
		# Split the room at the circle centre so no clipped piece is a polygon with a hole.
		var split := clampf(center.x, room.position.x + 1.0, room.end.x - 1.0)
		for half in [Rect2(room.position, Vector2(split - room.position.x, room.size.y)), Rect2(Vector2(split, room.position.y), Vector2(room.end.x - split, room.size.y))]:
			for piece in Geometry2D.clip_polygons(BossHazard.rect(half), hole):
				if not Geometry2D.is_polygon_clockwise(piece):
					draw_colored_polygon(piece, Color(color, color.a * fade))
		draw_polyline(BossHazard.closed(hole), Color(BossHazard.GOLD, fade), 3.0)
		return
	if shape.size() >= 3:
		draw_colored_polygon(shape, Color(color, color.a * fade))
	else:
		draw_circle(center, radius, Color(color, color.a * fade))
