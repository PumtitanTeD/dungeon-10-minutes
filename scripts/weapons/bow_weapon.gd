class_name BowWeapon
extends WeaponBase

@export var mark_bonus := 0.5
@export var chain_chance := 0.35
@export var chain_radius := 135.0
@export var projectile_speed := 540.0
## Lv3 extra arrows / spread and Lv5 pierce (set by WeaponRig).
var extra_arrows := 0
var spread_deg := 10.0
var pierce := 0

var _shot_direction := Vector2.RIGHT
var _flash_remaining := 0.0
var _last_hit_count := 0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if _flash_remaining > 0.0:
		queue_redraw()


func _perform_attack(direction: Vector2) -> void:
	GameAudio.play_sfx("bow")
	_shot_direction = direction
	_flash_remaining = 0.28
	_last_hit_count = 0
	var world := get_tree().get_first_node_in_group("combat_controller") as Node2D
	if world == null:
		world = get_tree().current_scene as Node2D
	if world == null:
		return
	var count := 1 + maxi(0, extra_arrows)
	for index in range(count):
		var offset := 0.0 if count == 1 else deg_to_rad(spread_deg) * (float(index) / float(count - 1) - 0.5)
		var shot := direction.rotated(offset)
		var arrow := ArrowProjectile.new()
		world.add_child(arrow)
		arrow.global_position = global_position + shot * 28.0
		arrow.pierce_remaining = maxi(0, pierce)
		arrow.launch(self, shot, maxf(0.0, attack_range - 28.0), projectile_speed)
		if index == 0:
			M59WeaponVFX.spawn(world, "bow_shot", arrow.global_position, direction)
	queue_redraw()


func resolve_arrow_hit(target: Object, arrow: Node = null) -> void:
	var attack_damage := damage
	if target.has_meta("mark_until") and float(target.get_meta("mark_until")) > Time.get_ticks_msec() / 1000.0:
		attack_damage *= 1.0 + mark_bonus
	var owner_body := get_parent() as CollisionObject2D
	if owner_body != null and owner_body.has_method("apply_weapon_damage"):
		if owner_body.apply_weapon_damage(target, attack_damage, "bow", lifesteal, self, ArrowProjectile.attack_of(arrow)):
			_last_hit_count += 1
			owner_body.try_arc_volley(target, damage, chain_chance, chain_radius)
	elif target.take_damage(attack_damage):
		_last_hit_count += 1


func _draw() -> void:
	pass
