class_name MapShot
extends MapInteractable
## v0.8.4 map projectiles: stone darts (fly the whole row or column, hit every unit once) and
## crystal turret orbs (hit the first unit, hero or enemy). Walls and breakables stop them.

const HIT_RADIUS := {"dart": 14.0, "orb": 14.0}

var direction := Vector2.RIGHT
var speed := 300.0
var remaining := 600.0
var damage := 10.0
## Bodies the shot passes through (the turret that fired it).
var exclude: Array[RID] = []
var _hit: Dictionary = {}


func launch(kind_value: String, origin: Vector2, dir_value: Vector2, distance: float) -> void:
	kind = kind_value
	position = origin
	direction = dir_value.normalized()
	remaining = distance
	var map := config()
	if kind == "dart":
		speed = map.value("dart_speed")
		damage = map.value("dart_damage")
	else:
		speed = map.value("turret_orb_speed")
		damage = map.value("turret_damage")
		remaining = map.value("turret_range") * 1.5
	z_index = 5
	add_to_group("room_effects")
	MapLighting.keep_bright(self)


func tick(delta: float) -> void:
	anim_time += delta
	var step := minf(speed * delta, remaining)
	var next := global_position + direction * step
	var query := PhysicsRayQueryParameters2D.create(global_position, next, 1)
	query.exclude = exclude
	if kind == "dart":
		# Darts start inside the wall they come from.
		query.hit_from_inside = false
	var wall := get_world_2d().direct_space_state.intersect_ray(query)
	var radius: float = HIT_RADIUS.get(kind, 12.0)
	for unit in units():
		if _hit.has(unit.get_instance_id()):
			continue
		if Geometry2D.get_closest_point_to_segment(unit.global_position, global_position, next).distance_to(unit.global_position) <= radius:
			_hit[unit.get_instance_id()] = true
			MapInteractable.hurt(unit, damage)
			if kind == "orb":
				queue_free()
				return
	if not wall.is_empty() and anim_time > 0.05:
		var collider: Object = wall.get("collider")
		var owner_node: Node = collider.get_parent() if collider is Node else null
		if owner_node is MapBreakable and kind == "orb":
			owner_node.take_effect_damage(damage)
		queue_free()
		return
	global_position = next
	remaining -= step
	if remaining <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if kind == "dart":
		var frames := MapKit.interactable(theme_id, "stone_dart", "flight")
		draw_set_transform(Vector2.ZERO, direction.angle(), Vector2.ONE)
		if frames.is_empty():
			draw_line(Vector2(-12, 0), Vector2(12, 0), Color(0.8, 0.75, 0.6), 3.0)
		else:
			draw_texture(frames[0], Vector2(-16, -4))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var orb := MapKit.interactable(theme_id, "turret_orb", "loop")
	if orb.is_empty():
		draw_circle(Vector2.ZERO, 7.0, Color(0.5, 0.95, 1.0))
	else:
		draw_texture(orb[loop_frame(orb.size(), 10.0)], Vector2(-16, -16))


## One-shot frame animation (barrel explosion, spore burst), drawn at `diameter` px.
class Burst:
	extends Node2D
	var frames: Array[Texture2D] = []
	var diameter := 128.0
	var flash := Color(1, 1, 1, 0)
	var time := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = 6
		add_to_group("room_effects")

	func _process(delta: float) -> void:
		time += delta
		if time > maxf(0.1, frames.size() / 14.0):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, diameter * 0.5, Color(flash, flash.a * maxf(0.0, 1.0 - time * 3.0)))
		if frames.is_empty() or not PixelVFX.effects_enabled:
			return
		var index := mini(frames.size() - 1, int(time * 14.0))
		var size := Vector2.ONE * minf(diameter, 128.0 * 1.4)
		draw_texture_rect(frames[index], Rect2(-size * 0.5, size), false)
