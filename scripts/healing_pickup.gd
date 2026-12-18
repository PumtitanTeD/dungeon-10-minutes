class_name HealingPickup
extends Area2D

const ICON := preload("res://assets/pixel/items/healing_pickup.png")

@export var healing := 18.0
var collected := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 0
	collision_mask = 1
	var shape_node := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 17.0
	shape_node.shape = shape
	add_child(shape_node)
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if collected or not body.is_in_group("player") or not body.health.heal(healing):
		return
	collected = true
	set_deferred("monitoring", false)
	queue_free()


func _draw() -> void:
	draw_texture(ICON, Vector2(-16, -16))
