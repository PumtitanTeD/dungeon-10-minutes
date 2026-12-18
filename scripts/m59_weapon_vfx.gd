class_name M59WeaponVFX
extends Node2D

const FRAMES := {
	"slash": preload("res://assets/pixel/m59/warrior_sword_slash/warrior_sword_slash_frames.tres"),
	"bow_shot": preload("res://assets/pixel/m59/archer_shot/archer_shot_frames.tres"),
	"sword_impact": preload("res://assets/pixel/m59/sword_impact/sword_impact_frames.tres"),
	"arrow_impact": preload("res://assets/pixel/m59/arrow_impact/arrow_impact_frames.tres"),
	"whip_impact": preload("res://assets/pixel/whip/whip_impact/whip_impact_frames.tres"),
}
const SCALES := {"slash": 0.45, "bow_shot": 0.38, "sword_impact": 0.42, "arrow_impact": 0.4, "whip_impact": 0.42}

var sprite: AnimatedSprite2D
var kind := ""


static func spawn(world: Node, kind: String, world_position: Vector2, direction := Vector2.RIGHT) -> M59WeaponVFX:
	if world == null or not FRAMES.has(kind) or not PixelVFX.effects_enabled:
		return null
	# v0.8.2: impacts are pooled per kind (NodePool); a finished one is reused.
	var effect := NodePool.take("m59_" + kind) as M59WeaponVFX
	if effect == null:
		effect = M59WeaponVFX.new()
		effect.add_to_group("room_effects")
		effect.kind = kind
		effect.sprite = AnimatedSprite2D.new()
		effect.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		effect.sprite.sprite_frames = FRAMES[kind]
		effect.sprite.scale = Vector2.ONE * SCALES[kind]
		effect.add_child(effect.sprite)
		effect.sprite.animation_finished.connect(effect._finished)
	world.add_child(effect)
	effect.global_position = world_position
	effect.sprite.animation = PixelAnimator.direction_name(direction)
	effect.sprite.frame = 0
	if kind == "slash":
		# The four supplied frames span the existing 0.19 second active swing.
		effect.sprite.speed_scale = 4.0 / (14.0 * 0.19)
	effect.sprite.play()
	return effect


func _finished() -> void:
	NodePool.give("m59_" + kind, self)
