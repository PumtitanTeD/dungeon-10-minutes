class_name CombatQuery
extends RefCounted
## Shared enemy lookups for weapons and effects (enemy hurtboxes live on physics layer 4).

const HURTBOX_MASK := 4


static func is_valid_target(target: Object) -> bool:
	return target != null and is_instance_valid(target) and target.has_method("take_damage") \
		and not (target.has_method("is_dead") and target.is_dead()) and not (target is Node and target.is_queued_for_deletion())


static func targets_in_shape(world: World2D, shape: Shape2D, xform: Transform2D) -> Array[Node2D]:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = xform
	query.collision_mask = HURTBOX_MASK
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var seen := {}
	var result: Array[Node2D] = []
	for hit in world.direct_space_state.intersect_shape(query, 64):
		var area := hit.get("collider") as DamageHurtbox
		if area == null:
			continue
		var target: Node2D = area.damage_target()
		if not is_valid_target(target) or seen.has(target.get_instance_id()):
			continue
		seen[target.get_instance_id()] = true
		result.append(target)
	return result


## Every enemy on a straight strip starting at `origin`.
static func line(world: World2D, origin: Vector2, direction: Vector2, length: float, width: float) -> Array[Node2D]:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(maxf(1.0, length), maxf(1.0, width))
	var dir := direction.normalized()
	return targets_in_shape(world, shape, Transform2D(dir.angle(), origin + dir * length * 0.5))


static func circle(world: World2D, center: Vector2, radius: float) -> Array[Node2D]:
	var shape := CircleShape2D.new()
	shape.radius = maxf(1.0, radius)
	return targets_in_shape(world, shape, Transform2D(0.0, center))


## Nearest living enemy to `origin` within `radius`, skipping instance ids in `excluded`.
static func nearest_enemy(tree: SceneTree, origin: Vector2, radius: float, excluded: Dictionary) -> Node2D:
	var best: Node2D = null
	var best_distance := radius * radius
	for enemy in tree.get_nodes_in_group("enemies"):
		if not is_valid_target(enemy) or excluded.has(enemy.get_instance_id()):
			continue
		var distance: float = origin.distance_squared_to(enemy.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = enemy
	return best
