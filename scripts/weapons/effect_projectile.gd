class_name EffectProjectile
extends Node2D
## Secondary projectile for fused weapons (Runeblade wave, Storm Edge blades).
## Deals bonus damage through the owner's apply_effect_damage. Stops at walls.
## Art: FusionVFX (rune_wave / energy_blade, rune_burst on explode).

const WALL_MASK := 1

var direction := Vector2.RIGHT
var speed := 420.0
var remaining := 200.0
var contact_radius := 10.0
var damage := 0.0
## 0 = stop on first enemy. N = pass through N enemies.
var pierce_remaining := 0
## > 0: explode on contact, damaging every enemy in this radius.
var explode_radius := 0.0
var kind := "blade"
var color := Color("8fe8ff")
var owner_body: Node2D
var _hit_ids: Dictionary = {}
var _exploded_at := Vector2.INF
var _visual: AnimatedSprite2D


func launch(source: Node2D, start: Vector2, shot_direction: Vector2, travel: float, shot_speed: float, amount: float) -> void:
	owner_body = source
	global_position = start
	direction = shot_direction.normalized()
	remaining = maxf(0.0, travel)
	speed = maxf(1.0, shot_speed)
	damage = amount
	# Projectile art shows reach, so it ignores the combat-effects setting (like arrows).
	if _visual != null:
		_visual.queue_free()
	_visual = FusionVFX.directional(String(FusionVFX.PROJECTILE_ART.get(kind, "energy_blade")), direction)
	add_child(_visual)


func _ready() -> void:
	add_to_group("room_effects")


func _physics_process(delta: float) -> void:
	if owner_body == null or not is_instance_valid(owner_body) or (owner_body.has_method("is_combat_active") and not owner_body.is_combat_active()):
		queue_free()
		return
	var step := minf(speed * delta, remaining)
	var next := global_position + direction * step
	var ray := PhysicsRayQueryParameters2D.create(global_position, next, WALL_MASK)
	ray.exclude = [owner_body.get_rid()] if owner_body is CollisionObject2D else []
	var wall := get_world_2d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		global_position = wall.position
		if explode_radius > 0.0:
			_explode()
		else:
			queue_free()
		return
	global_position = next
	remaining -= step
	for target in CombatQuery.circle(get_world_2d(), global_position, contact_radius):
		if _hit_ids.has(target.get_instance_id()):
			continue
		if explode_radius > 0.0:
			_explode()
			return
		_hit_ids[target.get_instance_id()] = true
		owner_body.apply_effect_damage(target, damage, kind)
		if pierce_remaining <= 0:
			queue_free()
			return
		pierce_remaining -= 1
	if remaining <= 0.0:
		if explode_radius > 0.0:
			_explode()
		else:
			queue_free()


func _explode() -> void:
	_exploded_at = global_position
	for target in CombatQuery.circle(get_world_2d(), global_position, explode_radius):
		owner_body.apply_effect_damage(target, damage, kind)
	if FusionVFX.EXPLODE_ART.has(kind):
		FusionVFX.spawn_burst(get_parent(), FusionVFX.EXPLODE_ART[kind], global_position, explode_radius)
	queue_free()
