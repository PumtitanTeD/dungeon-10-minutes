class_name SlowTrap
extends Node2D
## v0.8.2 Trapper trap: arms for ai.trap_arming seconds (the ring fills = telegraph), then the
## first time the player steps inside ai.trap_radius it slows them by ai.trap_slow for
## ai.trap_slow_time seconds and is used up. Max ai.trap_max alive per trapper (owner_id meta).

const COLOR := Color(0.7, 1.0, 0.62)

var armed := false
var _arming_left := 0.0


func _ready() -> void:
	add_to_group("room_effects")
	add_to_group("enemy_traps")
	z_index = -1
	_arming_left = GameData.difficulty().ai_trap_arming


func arming_left() -> float:
	return _arming_left


func _physics_process(delta: float) -> void:
	var difficulty := GameData.difficulty()
	if not armed:
		_arming_left = maxf(0.0, _arming_left - delta)
		armed = _arming_left <= 0.0
		queue_redraw()
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or global_position.distance_to(player.global_position) > difficulty.ai_trap_radius:
		return
	if player.has_method("apply_slow"):
		player.apply_slow(difficulty.ai_trap_slow, difficulty.ai_trap_slow_time)
	queue_free()


func _draw() -> void:
	var difficulty := GameData.difficulty()
	var radius := difficulty.ai_trap_radius
	if armed:
		draw_circle(Vector2.ZERO, radius, Color(COLOR, 0.18))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(COLOR, 0.9), 2.0)
		for index in range(4):
			var angle := TAU * index / 4.0 + PI / 4.0
			draw_line(Vector2.RIGHT.rotated(angle) * 8.0, Vector2.RIGHT.rotated(angle) * (radius - 6.0), Color(COLOR, 0.7), 2.0)
		return
	var progress := 1.0 - _arming_left / maxf(difficulty.ai_trap_arming, 0.01)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(COLOR, 0.35), 1.0)
	draw_arc(Vector2.ZERO, radius, -PI / 2.0, -PI / 2.0 + TAU * progress, 32, Color(1.0, 0.42, 0.28, 0.85), 3.0)
