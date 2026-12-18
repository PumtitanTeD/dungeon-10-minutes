class_name ArrowProjectile
extends Node2D

var direction := Vector2.RIGHT
var speed := 540.0
var remaining_range := 0.0
## Any weapon with resolve_arrow_hit(target, arrow): BowWeapon or a fused bow.
var source_weapon: WeaponBase
var owner_body: CollisionObject2D
## Bow Lv5 / fused extras.
var pierce_remaining := 0
var bounce_remaining := 0
var bounce_radius := 160.0
## v0.8.2c: the bow attack this arrow belongs to (Astral Charge counts one attack instance).
var attack_number := -1
const TIP_OFFSET := 18.0
const TIP_HALF_WIDTH := 2.0
const TAIL_OFFSET := 13.0
const ARROW_FRAMES := preload("res://assets/pixel/m59/archer_arrow/archer_arrow_frames.tres")
var _first_step := true
var _visual: AnimatedSprite2D
var _hit_ids: Dictionary = {}
var _excluded_rids: Array[RID] = []


func launch(weapon: WeaponBase, shot_direction: Vector2, distance: float, shot_speed: float) -> void:
	source_weapon = weapon
	attack_number = weapon._attack_count
	owner_body = weapon.get_parent() as CollisionObject2D
	remaining_range = maxf(0.0, distance)
	speed = maxf(1.0, shot_speed)
	_first_step = true
	_set_direction(shot_direction)
	_visual.play()


func _set_direction(value: Vector2) -> void:
	direction = value.normalized()
	var facing := PixelAnimator.direction_name(direction)
	_visual.animation = facing
	var base_angle: float = {"right": 0.0, "down": PI * 0.5, "left": PI, "up": -PI * 0.5}[facing]
	_visual.rotation = wrapf(direction.angle() - base_angle, -PI, PI)


## Swap the arrow art (fused bows). Call after add_child, before launch.
func use_frames(frames: SpriteFrames) -> void:
	_visual.sprite_frames = frames


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("room_effects")
	_visual = AnimatedSprite2D.new()
	_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visual.sprite_frames = ARROW_FRAMES
	_visual.scale = Vector2.ONE * 0.33
	add_child(_visual)


func _physics_process(delta: float) -> void:
	if source_weapon == null or not is_instance_valid(source_weapon) or source_weapon.is_queued_for_deletion() or remaining_range <= 0.0:
		queue_free()
		return
	if owner_body == null or not is_instance_valid(owner_body) or not owner_body.is_combat_active():
		queue_free()
		return
	var step := minf(speed * delta, remaining_range)
	var end := global_position + direction * step
	var tip := global_position + direction * TIP_OFFSET
	var side := Vector2(-direction.y, direction.x)
	var hit: Dictionary = {}
	var nearest := INF
	var exclude: Array[RID] = [owner_body.get_rid()]
	exclude.append_array(_excluded_rids)
	# Sweep the drawn arrow tip over the entire physics step, including its visible width.
	for offset: float in [-TIP_HALF_WIDTH, 0.0, TIP_HALF_WIDTH]:
		var start_point: Vector2 = (global_position - direction * TAIL_OFFSET if _first_step else tip) + side * offset
		var query := PhysicsRayQueryParameters2D.create(start_point, tip + direction * step + side * offset, 5)
		query.exclude = exclude
		query.collide_with_areas = true
		query.hit_from_inside = true
		var candidate := get_world_2d().direct_space_state.intersect_ray(query)
		if not candidate.is_empty():
			var distance: float = start_point.distance_squared_to(candidate.position)
			if distance < nearest:
				nearest = distance
				hit = candidate
	if not hit.is_empty():
		var travelled := maxf(0.0, (hit.position - direction * TIP_OFFSET).distance_to(global_position))
		global_position = hit.position - direction * TIP_OFFSET
		remaining_range -= travelled
		_first_step = false
		var area := hit.get("collider") as DamageHurtbox
		if area != null:
			_excluded_rids.append(area.get_rid())
			var target := area.damage_target()
			if target != null and _hit_ids.has(target.get_instance_id()):
				return
			if target != null and target.has_method("take_damage") and (not target.has_method("is_dead") or not target.is_dead()):
				_hit_ids[target.get_instance_id()] = true
				source_weapon.resolve_arrow_hit(target, self)
				if pierce_remaining > 0:
					pierce_remaining -= 1
					return
				if bounce_remaining > 0 and _bounce_from(target):
					return
		else:
			M59WeaponVFX.spawn(get_parent(), "arrow_impact", hit.position, direction)
		queue_free()
		return
	global_position = end
	_first_step = false
	remaining_range -= step
	if remaining_range <= 0.0:
		queue_free()


static func attack_of(arrow: Node) -> int:
	return int(arrow.get("attack_number")) if arrow != null and arrow.get("attack_number") != null else -1


func _bounce_from(target: Node2D) -> bool:
	var next := CombatQuery.nearest_enemy(get_tree(), target.global_position, bounce_radius, _hit_ids)
	if next == null:
		return false
	bounce_remaining -= 1
	global_position = target.global_position
	_set_direction(next.global_position - target.global_position)
	remaining_range = bounce_radius + 24.0
	_first_step = true
	return true


func _draw() -> void:
	pass
