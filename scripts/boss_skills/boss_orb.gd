class_name BossOrb
extends Node2D
## v0.8.3 boss projectile (Arcane Bolts, Star Spiral, Mirror Images bolts, the Slag Mortar ball
## is a BossFx arc instead). Flies on, optionally steering toward the hero (never while the
## Astral Blinker is gone), hurts the hero on contact (capped boss hit) and stops at walls,
## pillars and boss obstacles (physics layer 1).

const HIT_RADIUS := 10.0

var velocity := Vector2.RIGHT * 150.0
var steer_deg := 0.0
var life := 4.0
var damage := 10.0
var look := "arcane/arcane_orb"
var art_width := 26.0


func _ready() -> void:
	name = "BossOrb"
	add_to_group("room_effects")
	add_to_group("boss_spawned")
	add_to_group("enemy_projectiles")
	z_index = 4
	var sprite := BossFx.spawn(self, look, global_position, art_width, 0.0, 1.0, 0.0, 0)
	if sprite != null:
		sprite.position = Vector2.ZERO


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var player := BossHazard.hero(self)
	if steer_deg > 0.0 and player != null and not (player.has_method("is_untargetable") and player.is_untargetable()):
		var want := (player.global_position - global_position).angle()
		var turn := clampf(angle_difference(velocity.angle(), want), -deg_to_rad(steer_deg) * delta, deg_to_rad(steer_deg) * delta)
		velocity = velocity.rotated(turn)
	var step := velocity * delta
	var exclude: Array[RID] = []
	if player is CollisionObject2D:
		exclude.append((player as CollisionObject2D).get_rid())
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1, exclude)
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		queue_free()
		return
	global_position += step
	if player != null and global_position.distance_to(player.global_position) <= HIT_RADIUS + 8.0:
		BossHazard.hurt(player, damage)
		queue_free()
