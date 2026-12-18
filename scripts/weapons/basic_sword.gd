extends WeaponBase

@export var hit_width := 48.0
@export var swing_visual_time := 0.19
## Lv3 swing area and Lv5 double swing (set by WeaponRig).
var area_multiplier := 1.0
var double_swing := false
var second_swing_delay := 0.12
var _second_swing_remaining := -1.0

var _swing_direction := Vector2.DOWN
var _swing_remaining := 0.0
var _last_hit_count := 0
var _swing_hit_ids: Dictionary = {}


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _swing_remaining > 0.0:
		_hit_targets()
		_swing_remaining = maxf(0.0, _swing_remaining - delta)
		queue_redraw()
	if _second_swing_remaining >= 0.0:
		_second_swing_remaining -= delta
		if _second_swing_remaining < 0.0:
			_start_swing(_swing_direction)


func _perform_attack(direction: Vector2) -> void:
	_second_swing_remaining = second_swing_delay if double_swing else -1.0
	_start_swing(direction)


func _start_swing(direction: Vector2) -> void:
	var combat_owner := get_parent() as CollisionObject2D
	if combat_owner != null and combat_owner.has_method("is_combat_active") and not combat_owner.is_combat_active():
		return
	GameAudio.play_sfx("sword")
	_swing_direction = direction
	_swing_remaining = swing_visual_time
	_last_hit_count = 0
	_swing_hit_ids.clear()
	M59WeaponVFX.spawn(get_tree().get_first_node_in_group("combat_controller"), "slash", global_position + direction * minf(attack_range * 0.5, 40.0), direction)
	_hit_targets()
	queue_redraw()


func _hit_targets() -> void:
	var combat_owner := get_parent() as CollisionObject2D
	if combat_owner != null and combat_owner.has_method("is_combat_active") and not combat_owner.is_combat_active():
		return
	var shape := RectangleShape2D.new()
	shape.size = Vector2(attack_range, hit_width * area_multiplier)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(_swing_direction.angle(), global_position + _swing_direction * attack_range * 0.5)
	query.collision_mask = 4
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var results := get_world_2d().direct_space_state.intersect_shape(query, 64)
	for result in results:
		var area := result.get("collider") as DamageHurtbox
		if area == null:
			continue
		var collider: Node2D = area.damage_target()
		if collider == null or not collider.has_method("take_damage") or (collider.has_method("is_dead") and collider.is_dead()):
			continue
		if (collider.global_position - global_position).dot(_swing_direction) < -1.0:
			continue
		var collider_id := collider.get_instance_id()
		if _swing_hit_ids.has(collider_id):
			continue
		_swing_hit_ids[collider_id] = true
		var applied := false
		if combat_owner != null and combat_owner.has_method("apply_weapon_damage"):
			applied = combat_owner.apply_weapon_damage(collider, damage, "sword", lifesteal, self, _attack_count)
		else:
			applied = collider.take_damage(damage)
		if applied:
			_last_hit_count += 1


func _draw() -> void:
	pass


func reset_weapon() -> void:
	super.reset_weapon()
	_swing_remaining = 0.0
	_second_swing_remaining = -1.0
	_swing_hit_ids.clear()
