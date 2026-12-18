class_name HealthComponent
extends Node

signal health_changed(current_health: float, maximum_health: float)
signal damaged(amount: float)
signal died
## v0.8.2b: HP gained by heal() (flask, regen, lifesteal, rest), for the heal numbers.
signal healed(amount: float)

@export var max_health := 100.0
@export var post_hit_invincibility := 0.35

var current_health := 0.0
var _invincibility_remaining := 0.0
var _dead := false


func _ready() -> void:
	reset_health()


func _process(delta: float) -> void:
	_invincibility_remaining = maxf(0.0, _invincibility_remaining - delta)


func take_damage(amount: float) -> bool:
	if amount <= 0.0 or _dead or _invincibility_remaining > 0.0:
		return false
	var applied := minf(amount, current_health)
	current_health -= applied
	_invincibility_remaining = post_hit_invincibility
	damaged.emit(applied)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_dead = true
		died.emit()
	return true


## Bonus damage (burn, explosions, chains). Ignores and does not start the post-hit window.
func take_effect_damage(amount: float) -> bool:
	if amount <= 0.0 or _dead:
		return false
	var applied := minf(amount, current_health)
	current_health -= applied
	damaged.emit(applied)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_dead = true
		died.emit()
	return true


func revive(amount: float, invincibility := 1.0) -> void:
	current_health = clampf(amount, 1.0, max_health)
	_dead = false
	_invincibility_remaining = invincibility
	health_changed.emit(current_health, max_health)


func reset_health() -> void:
	current_health = max_health
	_invincibility_remaining = 0.0
	_dead = false
	health_changed.emit(current_health, max_health)


func heal(amount: float) -> bool:
	if amount <= 0.0 or _dead or current_health >= max_health:
		return false
	var before := current_health
	current_health = minf(max_health, current_health + amount)
	healed.emit(current_health - before)
	health_changed.emit(current_health, max_health)
	return true


func is_dead() -> bool:
	return _dead


func is_invincible() -> bool:
	return _invincibility_remaining > 0.0
