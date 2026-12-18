class_name DamageHurtbox
extends Area2D

# Measured from opaque idle/walk frames at the current display scales.
# Body collisions remain on the actor; this area receives weapon hits only.
const SIZES := {
	"bone_knight": Vector2(38, 40), "ember_slime": Vector2(38, 40), "arcane_sentinel": Vector2(40, 40),
	"stone_golem": Vector2(32, 42), "stone_sentinel": Vector2(56, 56), "stone_crawler": Vector2(46, 44),
	"arcane_wisp": Vector2(50, 54), "arcane_caster": Vector2(72, 48), "arcane_drone": Vector2(66, 50),
	"scrap_walker": Vector2(68, 46), "flame_turret": Vector2(68, 42), "saw_crawler": Vector2(70, 42),
	"sporeling": Vector2(38, 42), "fungus_archer": Vector2(80, 66), "root_walker": Vector2(96, 62),
	"stone_guardian": Vector2(142, 142), "arcane_bishop": Vector2(152, 108),
	"steam_juggernaut": Vector2(202, 104), "grove_warden": Vector2(260, 140),
	"temple_colossus": Vector2(224, 136), "astral_nexus": Vector2(318, 170),
	"forge_lord": Vector2(350, 184), "elder_treant": Vector2(376, 226),
}

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func configure_actor(actor_id: String) -> void:
	var shape := RectangleShape2D.new()
	shape.size = SIZES.get(actor_id, Vector2(40, 42))
	collision_shape.shape = shape


func damage_target() -> Node2D:
	return get_parent() as Node2D
