class_name StaffWeapon
extends WeaponBase

@export var blast_radius := 42.0
## Lv3 radius and Lv5 burn (set by WeaponRig).
var radius_multiplier := 1.0
var burn_ratio := 0.0
var burn_duration := 2.0
var burn_tick := 0.5
var _flash_remaining := 0.0
var _blast_center := Vector2.ZERO
var _last_hit_count := 0
## v0.8.2c: star bolts launched (Astral Blinker staff; tests).
var bolts_fired := 0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_flash_remaining = maxf(0.0, _flash_remaining - delta)
	if _flash_remaining > 0.0:
		queue_redraw()


func _perform_attack(direction: Vector2) -> void:
	GameAudio.play_sfx("staff")
	_blast_center = direction * minf(attack_range, 165.0)
	_last_hit_count = 0
	var owner_body := get_parent()
	var hero: HeroDefinition = owner_body.get("hero") if owner_body != null else null
	if hero != null and hero.staff_art == "star_bolt":
		# v0.8.2c Astral Blinker: a star_bolt flies to the blast point; the blast lands there.
		var world := get_tree().get_first_node_in_group("combat_controller") as Node2D
		if world != null:
			var bolt := AstralFx.StarBolt.new()
			world.add_child(bolt)
			bolt.launch(owner_body, global_position, global_position + _blast_center, hero.bolt_speed, _land_bolt.bind(_attack_count, damage))
			bolts_fired += 1
			return
	_flash_remaining = 0.2
	PixelVFX.spawn(get_tree().get_first_node_in_group("combat_controller"), "staff", global_position + _blast_center)
	blast(global_position + _blast_center, _attack_count, damage)


## v0.8.2c: the star bolt arrived. Damage is the value when it was fired.
func _land_bolt(point: Vector2, attack_number: int, amount: float) -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	var owner_body := get_parent()
	var hero: HeroDefinition = owner_body.get("hero") if owner_body != null else null
	var charged: bool = owner_body != null and owner_body.has_method("charge_would_apply") and owner_body.charge_would_apply(self, attack_number)
	var hits := blast(point, attack_number, amount)
	var world := get_tree().get_first_node_in_group("combat_controller")
	AstralFx.spawn_impact(world, point, blast_radius * radius_multiplier, charged and hits > 0, hero.charge_impact_scale if hero != null else 1.35)


## Damages every enemy within the blast radius of `point`. Returns the number hit.
func blast(point: Vector2, attack_number: int, amount: float) -> int:
	_last_hit_count = 0
	var shape := CircleShape2D.new()
	shape.radius = blast_radius * radius_multiplier
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, point)
	query.collision_mask = 4
	query.collide_with_bodies = false
	query.collide_with_areas = true
	var seen := {}
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var area := hit.get("collider") as DamageHurtbox
		if area == null:
			continue
		var target: Object = area.damage_target()
		if target == null or not target.has_method("take_damage") or seen.has(target.get_instance_id()):
			continue
		seen[target.get_instance_id()] = true
		var owner_body := get_parent()
		if owner_body.has_method("apply_weapon_damage") and owner_body.apply_weapon_damage(target, amount, "staff", lifesteal, self, attack_number):
			_last_hit_count += 1
			if burn_ratio > 0.0 and target is Node:
				BurnEffect.apply(target, owner_body, amount * burn_ratio, burn_duration, burn_tick)
	queue_redraw()
	return _last_hit_count


func _draw() -> void:
	pass
