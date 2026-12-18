class_name EnemyNavigator
extends RefCounted
## Steering for enemies and bosses. Direct chase while the target is visible; when a wall or
## pit blocks the line, follow the arena's A* path. Paths refresh at most every
## `repath_interval` seconds, and each navigator gets its own phase slot so groups of enemies
## spread their repaths across frames.

const SIGHT_MASK := 1 | RoomLayout.PIT_LAYER
const SLOTS := 15
const WAYPOINT_REACHED := 10.0

static var _next_slot := 0
## Test/diagnostic counters.
static var total_repaths := 0
static var max_repaths_in_frame := 0
static var _count_frame := -1
static var _count_in_frame := 0

var repath_interval := 0.25
var sight_half_width := 10.0
var path := PackedVector2Array()
var repath_count := 0
var _index := 0
var _timer := 0.0


func _init(interval := 0.25) -> void:
	repath_interval = interval
	_timer = float(_next_slot % SLOTS) * repath_interval / SLOTS
	_next_slot += 1


static func reset_counters() -> void:
	total_repaths = 0
	max_repaths_in_frame = 0
	_count_frame = -1
	_count_in_frame = 0


## Unit direction toward the target, or Vector2.ZERO when there is nowhere to go.
func steer(body: CharacterBody2D, target: Node2D, delta: float) -> Vector2:
	var to_target := target.global_position - body.global_position
	_timer -= delta
	if has_line_of_sight(body, target):
		path.clear()
		_index = 0
		return to_target.normalized() if to_target.length_squared() > 0.001 else Vector2.ZERO
	if _timer <= 0.0:
		_timer += repath_interval
		if _timer <= 0.0:
			_timer = repath_interval
		_repath(body, target)
	while _index < path.size() and body.global_position.distance_to(path[_index]) <= WAYPOINT_REACHED:
		_index += 1
	if _index < path.size():
		return (path[_index] - body.global_position).normalized()
	return to_target.normalized() if to_target.length_squared() > 0.001 else Vector2.ZERO


func _repath(body: CharacterBody2D, target: Node2D) -> void:
	var arena := body.get_tree().get_first_node_in_group("arena")
	path = arena.find_path(body.global_position, target.global_position) if arena != null and arena.has_method("find_path") else PackedVector2Array()
	_index = 1 if path.size() > 1 else 0
	repath_count += 1
	total_repaths += 1
	var frame := Engine.get_physics_frames()
	if frame != _count_frame:
		_count_frame = frame
		_count_in_frame = 0
	_count_in_frame += 1
	max_repaths_in_frame = maxi(max_repaths_in_frame, _count_in_frame)


## Clear when rays along the body's centre and both sides reach the target without hitting
## a wall, pillar or pit.
func has_line_of_sight(body: CharacterBody2D, target: Node2D) -> bool:
	var from := body.global_position
	var to := target.global_position
	var direction := to - from
	if direction.length_squared() < 1.0:
		return true
	var side := Vector2(-direction.y, direction.x).normalized() * sight_half_width
	var space := body.get_world_2d().direct_space_state
	var exclude: Array[RID] = [body.get_rid()]
	if target is CollisionObject2D:
		exclude.append((target as CollisionObject2D).get_rid())
	for offset: Vector2 in [Vector2.ZERO, side, -side]:
		var query := PhysicsRayQueryParameters2D.create(from + offset, to + offset, SIGHT_MASK, exclude)
		if not space.intersect_ray(query).is_empty():
			return false
	return true
