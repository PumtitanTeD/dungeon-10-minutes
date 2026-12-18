class_name BossTarget
extends Node2D
## v0.8.3 destroyable boss object (Mirror Images clones, Seed Volley seeds, Heart Blossoms).
## In the "enemies" group with a weapon hurtbox (layer 4), so weapons and auto-fire slots hit
## it. It is never connected to the room's kill rewards: no EXP, Gold or kill credit, and it
## never keeps the room open. The boss frees every one it made when it dies.

signal destroyed(target: BossTarget)

var hp := 1.0
var max_hp := 1.0
var hurt_size := Vector2(40, 40)
var hurt_offset := Vector2.ZERO
var burst_look := ""
var burst_width := 64.0
var _dead := false


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss_targets")
	add_to_group("boss_spawned")
	add_to_group("room_effects")
	var area := Area2D.new()
	area.name = "Hurtbox"
	area.collision_layer = 4
	area.collision_mask = 0
	area.monitoring = false
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var box := RectangleShape2D.new()
	box.size = hurt_size
	shape.shape = box
	area.add_child(shape)
	area.set_script(DamageHurtbox)
	area.position = hurt_offset
	add_child(area)
	max_hp = maxf(0.01, hp)


func take_damage(amount: float) -> bool:
	if _dead or amount <= 0.0:
		return false
	hp -= amount
	CombatNumbers.report(self, amount, false)
	modulate = Color(1.6, 1.6, 1.6, modulate.a)
	create_tween().tween_property(self, "modulate", Color(1, 1, 1, modulate.a), 0.12)
	if hp <= 0.0:
		_destroy()
	return true


func take_effect_damage(amount: float) -> bool:
	return take_damage(amount)


func is_dead() -> bool:
	return _dead


func _destroy() -> void:
	_dead = true
	if burst_look != "":
		BossFx.spawn(get_parent(), burst_look, global_position, burst_width)
	destroyed.emit(self)
	queue_free()
