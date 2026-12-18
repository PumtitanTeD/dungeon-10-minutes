class_name EnemyBolt
extends Node2D
## v0.8.2 Kiter bolt: flies straight, hurts the player on contact, stops at walls and pillars
## (pits do not stop it). Placeholder look until Batch E1 `fx/kiter_bolt`.
## Pooled (NodePool): finished bolts leave the tree and are reused (EnemyBolt.take).

const HIT_RADIUS := 12.0
const MAX_LIFE := 3.0
const COLOR := Color(0.62, 0.95, 1.0)

const POOL_KEY := "enemy_bolt"

var direction := Vector2.RIGHT
var speed := 260.0
var damage := 10.0
var _life := 0.0
var active := false


## A bolt from the pool (or a new one) not yet in the tree.
static func take() -> EnemyBolt:
	var bolt := NodePool.take(POOL_KEY) as EnemyBolt
	return bolt if bolt != null else EnemyBolt.new()


func _ready() -> void:
	add_to_group("room_effects")
	add_to_group("enemy_projectiles")
	z_index = 4


func launch(new_direction: Vector2, new_speed: float, new_damage: float) -> void:
	direction = new_direction.normalized() if new_direction.length_squared() > 0.0 else Vector2.RIGHT
	speed = new_speed
	damage = new_damage
	rotation = direction.angle()
	_life = 0.0
	active = true
	visible = true
	modulate = Color.WHITE
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not active:
		return
	_life += delta
	var step := direction * speed * delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var space := get_world_2d().direct_space_state
	# Walls and pillars only: the player's own body (also layer 1) must not stop the bolt.
	var exclude: Array[RID] = []
	if player is CollisionObject2D:
		exclude.append((player as CollisionObject2D).get_rid())
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1, exclude)
	if not space.intersect_ray(query).is_empty() or _life >= MAX_LIFE:
		finish()
		return
	global_position += step
	if player != null and global_position.distance_to(player.global_position) <= HIT_RADIUS + 8.0:
		if not player.has_method("is_combat_active") or player.is_combat_active():
			player.take_damage(damage)
		finish()


## Back to the pool (leaves the tree; reused by EnemyBolt.take).
func finish() -> void:
	active = false
	visible = false
	NodePool.give(POOL_KEY, self)


func _draw() -> void:
	draw_line(Vector2(-12, 0), Vector2(6, 0), Color(COLOR, 0.5), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(10, 0), Vector2(2, -4), Vector2(2, 4)]), COLOR)
