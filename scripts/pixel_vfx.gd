class_name PixelVFX
extends Node2D

const ATLAS := preload("res://assets/pixel/combat_vfx.png")
const KINDS := {"slash": 0, "arrow": 1, "staff": 2, "hit": 3, "crit": 4, "dash": 5}
static var effects_enabled := true

var kind := "hit"
var lifetime := 0.18
var remaining := 0.18
var angle := 0.0


static func spawn(world: Node, effect_kind: String, world_position: Vector2, direction := Vector2.RIGHT) -> void:
	if world == null or not KINDS.has(effect_kind) or not effects_enabled:
		return
	# v0.8.2: hit effects are pooled (NodePool).
	var effect := NodePool.take("pixel_vfx") as PixelVFX
	if effect == null:
		effect = PixelVFX.new()
	world.add_child(effect)
	effect.global_position = world_position
	effect.kind = effect_kind
	effect.angle = direction.angle()
	effect.lifetime = 0.27 if effect_kind == "dash" else 0.19
	effect.remaining = effect.lifetime
	effect.queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("room_effects")


func _process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0.0:
		remaining = 0.0
		NodePool.give("pixel_vfx", self)
	else:
		queue_redraw()


func _draw() -> void:
	var index: int = KINDS.get(kind, 3)
	draw_set_transform(Vector2.ZERO, angle if kind in ["slash", "arrow", "dash"] else 0.0, Vector2.ONE)
	draw_texture_rect_region(ATLAS, Rect2(-16, -16, 32, 32), Rect2(index * 32, 0, 32, 32), Color(1, 1, 1, clampf(remaining / lifetime, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
