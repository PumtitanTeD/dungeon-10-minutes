class_name WeaponBase
extends Node2D

signal attacked(direction: Vector2)

@export var damage := 10.0
@export var attack_range := 72.0
@export var attacks_per_second := 2.0
@export var enabled := true
@export var uses_stored_aim := true
## Run weapon type or fused recipe id; set by WeaponRig.
var weapon_type := ""
## Fraction of damage dealt returned as HP.
var lifesteal := 0.0

var _cooldown_remaining := 0.0
var _attack_count := 0


func _physics_process(delta: float) -> void:
	var combat_owner := get_parent()
	# v0.8.2b level-up freeze: the hero moves, but weapons stay silent (cooldowns wait too).
	if combat_owner != null and combat_owner.has_method("weapons_silent") and combat_owner.weapons_silent():
		return
	# v0.8.4 mana pool: cooldowns run faster while the hero stands in one.
	var speed_mult: float = combat_owner.map_attack_speed_mult() if combat_owner != null and combat_owner.has_method("map_attack_speed_mult") else 1.0
	_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta * speed_mult)
	if not enabled or _cooldown_remaining > 0.0:
		return
	if combat_owner == null or not combat_owner.has_method("get_aim_direction"):
		return
	if combat_owner.has_method("is_combat_active") and not combat_owner.is_combat_active():
		return
	var direction: Vector2 = combat_owner.get_aim_direction()
	if not uses_stored_aim and combat_owner.has_method("get_nearest_enemy"):
		var target: Node2D = combat_owner.get_nearest_enemy(attack_range)
		if target == null:
			return
		direction = target.global_position - global_position
	attack(direction)


func attack(direction: Vector2) -> void:
	if direction.length_squared() <= 0.001:
		return
	var interval := 1.0 / maxf(attacks_per_second, 0.01)
	_cooldown_remaining = interval
	_attack_count += 1
	_perform_attack(direction.normalized())
	attacked.emit(direction.normalized())


func reset_weapon() -> void:
	_cooldown_remaining = 0.0


func _perform_attack(_direction: Vector2) -> void:
	pass
