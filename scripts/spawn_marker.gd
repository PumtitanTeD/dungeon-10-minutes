class_name SpawnMarker
extends Node2D
## v0.8.2b spawn safety (spec B5): a ground marker shows for spawn.marker_time seconds where
## an enemy is about to appear. The enemy is not in the tree until then, so it cannot move,
## be targeted or deal damage. If the hero has walked within spawn.safe_radius of the spot,
## the controller moves the spawn to a safe point and starts a new marker there.
## The marker is a room effect: clearing the room frees it and the waiting enemy.

const COLOR := Color(1.0, 0.36, 0.26)

## The enemy that appears when the marker ends (not in the tree yet).
var enemy: Node2D
var duration := 0.5
var left := 0.5
## Called with this marker when the time is up.
var on_done: Callable
var _done := false


func _ready() -> void:
	add_to_group("room_effects")
	add_to_group("spawn_markers")
	# Drawn on the floor, before the enemies (tree order); a negative z would hide it under
	# the floor tiles.
	z_index = 0
	left = duration


func _process(delta: float) -> void:
	if _done:
		return
	left -= delta
	queue_redraw()
	if left <= 0.0:
		_done = true
		var callback := on_done
		if callback.is_valid():
			callback.call(self)
		queue_free()


## Hands the enemy over (the caller adds it to the tree); the marker no longer frees it.
func release_enemy() -> Node2D:
	var result := enemy
	enemy = null
	return result


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and enemy != null and is_instance_valid(enemy) and not enemy.is_inside_tree():
		enemy.free()


func _draw() -> void:
	var progress := 1.0 - clampf(left / maxf(duration, 0.01), 0.0, 1.0)
	var pulse := 0.0 if UiAnim.reduce_motion else 0.15 * sin(progress * TAU * 2.0)
	draw_circle(Vector2(0, 18), 20.0, Color(COLOR, 0.16 + 0.12 * progress))
	draw_arc(Vector2(0, 18), 20.0 * (0.55 + 0.45 * progress) + pulse * 4.0, 0.0, TAU, 28, Color(COLOR, 0.85), 2.0)
	draw_arc(Vector2(0, 18), 8.0, 0.0, TAU, 16, Color(COLOR, 0.5 + 0.4 * progress), 2.0)
