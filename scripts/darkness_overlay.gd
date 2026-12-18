class_name DarknessOverlay
extends Node2D
## v0.8.2b Darkness twist (spec F): the room is dark except a twist.dark_radius circle around
## the hero. A world-space mask (one rect with a shader) sits above the floor, walls and
## enemies; what must stay visible is raised above it: pickups, enemy shots, traps, spawn
## markers and any enemy that is telegraphing an attack. Enemy eyes are drawn on top.
## Independent of any later lighting system (v0.8.4): remove this node and the room is lit.

const Z := 60
const ARENA := preload("res://scripts/arena.gd")
const GROUP := "darkness_overlay"
const RAISED_GROUPS := ["room_pickups", "enemy_projectiles", "enemy_traps", "spawn_markers", "treasure_goblins"]
const SHADER := """
shader_type canvas_item;
uniform vec2 center = vec2(480.0, 270.0);
uniform float radius = 140.0;
uniform float softness = 36.0;
uniform float darkness = 0.93;
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float d = distance(world_pos, center);
	float a = smoothstep(radius - softness, radius, d) * darkness;
	COLOR = vec4(0.01, 0.012, 0.03, a * COLOR.a);
}
"""

var hero: Node2D
var _shader_material: ShaderMaterial
var _eyes: Node2D


static func active_in(tree: SceneTree) -> bool:
	return tree != null and tree.get_first_node_in_group(GROUP) != null


func _ready() -> void:
	add_to_group(GROUP)
	# A room effect: it fades out with the room clear and is freed on the next room.
	add_to_group("room_effects")
	z_index = Z
	z_as_relative = false
	var shader := Shader.new()
	shader.code = SHADER
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = shader
	material = _shader_material
	_eyes = Node2D.new()
	_eyes.name = "EnemyEyes"
	_eyes.z_index = Z + 2
	_eyes.z_as_relative = false
	_eyes.draw.connect(_draw_eyes)
	add_child(_eyes)
	_update()


func _process(_delta: float) -> void:
	_update()


func _exit_tree() -> void:
	# Lower everything we raised (the room may continue without darkness).
	for group in RAISED_GROUPS:
		for node in get_tree().get_nodes_in_group(group):
			if node is CanvasItem and (node as CanvasItem).has_meta("dark_raised"):
				(node as CanvasItem).z_index = int((node as CanvasItem).get_meta("dark_raised"))
				(node as CanvasItem).remove_meta("dark_raised")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is CanvasItem and (enemy as CanvasItem).has_meta("dark_raised"):
			(enemy as CanvasItem).z_index = int((enemy as CanvasItem).get_meta("dark_raised"))
			(enemy as CanvasItem).remove_meta("dark_raised")


func light_center() -> Vector2:
	return hero.global_position if is_instance_valid(hero) else Vector2(480, 270)


## Darkness (0..1) at a world point: 0 inside the lit circle.
func darkness_at(point: Vector2) -> float:
	var config := GameData.feedback()
	var d := point.distance_to(light_center())
	var soft := 36.0
	return clampf((d - (config.dark_radius - soft)) / soft, 0.0, 1.0) * config.dark_alpha


func _update() -> void:
	var config := GameData.feedback()
	_shader_material.set_shader_parameter("center", light_center())
	_shader_material.set_shader_parameter("radius", config.dark_radius)
	_shader_material.set_shader_parameter("darkness", config.dark_alpha)
	for group in RAISED_GROUPS:
		for node in get_tree().get_nodes_in_group(group):
			_raise(node as CanvasItem, true)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		_raise(enemy as CanvasItem, _is_telegraphing(enemy))
	queue_redraw()
	_eyes.queue_redraw()


func _raise(item: CanvasItem, up: bool) -> void:
	if item == null or not is_instance_valid(item):
		return
	if up and not item.has_meta("dark_raised"):
		item.set_meta("dark_raised", item.z_index)
		item.z_index = Z + 1
	elif not up and item.has_meta("dark_raised"):
		item.z_index = int(item.get_meta("dark_raised"))
		item.remove_meta("dark_raised")


static func _is_telegraphing(enemy: Node) -> bool:
	if "_telegraph_left" in enemy and float(enemy.get("_telegraph_left")) > 0.0:
		return true
	if "_lunge_left" in enemy and float(enemy.get("_lunge_left")) > 0.0:
		return true
	return "_telegraph_timer" in enemy and float(enemy.get("_telegraph_timer")) > 0.0


func is_raised(item: CanvasItem) -> bool:
	return item != null and item.has_meta("dark_raised") and item.z_index > Z


func _draw() -> void:
	# The room floor (with a margin); the shader cuts the lit circle out of it.
	draw_rect(Rect2(ARENA.INNER_BOUNDS.position - Vector2(40, 40), ARENA.INNER_BOUNDS.size + Vector2(80, 80)), Color.WHITE)


## Two small glowing eyes on every living enemy in the dark.
func _draw_eyes() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var body := enemy as Node2D
		if body == null or not is_instance_valid(body) or (body.has_method("is_dead") and body.is_dead()):
			continue
		if darkness_at(body.global_position) < 0.25:
			continue
		var head := _eyes.to_local(body.global_position) + Vector2(0, -12)
		var glow := Color(1.0, 0.35, 0.25, 0.35)
		var eye := Color(1.0, 0.78, 0.45, 0.95)
		for side in [-4.0, 4.0]:
			_eyes.draw_circle(head + Vector2(side, 0), 3.5, glow)
			_eyes.draw_circle(head + Vector2(side, 0), 1.6, eye)
