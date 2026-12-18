class_name BurnEffect
extends Node2D
## Staff Lv5 burn. One burn per enemy: a new hit refreshes duration and damage, never stacks.
## Art: FusionVFX "burn" above the enemy; hidden when combat effects are off.

const NODE_NAME := "BurnEffect"

var damage_per_second := 0.0
var remaining := 0.0
var tick := 0.5
var source: Node
var _tick_timer := 0.0
var _visual: AnimatedSprite2D


static func apply(target: Node, source_node: Node, per_second: float, duration: float, tick_interval: float) -> BurnEffect:
	if target == null or not is_instance_valid(target) or per_second <= 0.0 or duration <= 0.0:
		return null
	var burn := target.get_node_or_null(NODE_NAME) as BurnEffect
	if burn == null:
		burn = BurnEffect.new()
		burn.name = NODE_NAME
		target.add_child(burn)
		burn._visual = FusionVFX.sprite("burn")
		burn._visual.scale = Vector2.ONE * FusionVFX.STATUS_SCALE
		burn._visual.position = FusionVFX.BURN_OFFSET
		burn._visual.visible = PixelVFX.effects_enabled
		burn.add_child(burn._visual)
		burn._visual.play()
	burn.damage_per_second = per_second
	burn.remaining = duration
	burn.tick = maxf(0.05, tick_interval)
	burn.source = source_node
	burn._tick_timer = 0.0
	return burn


func _physics_process(delta: float) -> void:
	var target := get_parent()
	if not CombatQuery.is_valid_target(target) or remaining <= 0.0:
		queue_free()
		return
	var step := minf(delta, remaining)
	remaining -= step
	_tick_timer += step
	while _tick_timer >= tick - 0.0001:
		_tick_timer -= tick
		var amount := damage_per_second * tick
		if source != null and is_instance_valid(source) and source.has_method("apply_effect_damage"):
			source.apply_effect_damage(target, amount, "burn")
		elif target.has_method("take_effect_damage"):
			target.take_effect_damage(amount)
		if not CombatQuery.is_valid_target(target):
			break
	if remaining <= 0.0:
		queue_free()
	if _visual != null:
		_visual.visible = PixelVFX.effects_enabled
