class_name FusedWeapon
extends WeaponBase
## One script for all six fusion recipes. Base stats come from the recipe (via WeaponRig);
## extras come from recipe.params. Secondary damage uses the owner's bonus-damage path.
## Art: FusionVFX. The Runeblade / Storm Edge swing arc and the Thunder Lash line have no art yet and stay drawn.

var recipe: FusionRecipe
var _flash_remaining := 0.0
var _flash_direction := Vector2.RIGHT
## Global positions of the lightning chain (first hit, then each jump).
var _chain_points: Array[Vector2] = []
var _last_hit_count := 0

const FLASH_TIME := 0.18
const SWING_COLOR := Color("f1e6ce")


func param(key: String, default_value: Variant) -> Variant:
	return recipe.params.get(key, default_value) if recipe != null else default_value


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _flash_remaining > 0.0:
		_flash_remaining = maxf(0.0, _flash_remaining - delta)
		queue_redraw()


func _world() -> Node2D:
	var world := get_tree().get_first_node_in_group("combat_controller") as Node2D
	if world == null:
		world = get_tree().current_scene as Node2D
	return world


func _perform_attack(direction: Vector2) -> void:
	if recipe == null:
		return
	_flash_direction = direction
	_flash_remaining = FLASH_TIME
	_chain_points.clear()
	_last_hit_count = 0
	match recipe.id:
		"vinelash_bow":
			_fire_arrow(direction, int(param("bounces", 3)))
		"arcane_barrage":
			_fire_arrow(direction, 0)
		"runeblade":
			GameAudio.play_sfx("sword")
			_swing(direction, float(param("swing_width", 52.0)))
			_launch_effect(direction, "wave", float(param("wave_travel", 200.0)), float(param("wave_speed", 420.0)), 0, float(param("blast_radius", 40.0)), Color("b491dd"))
		"storm_edge":
			GameAudio.play_sfx("sword")
			_swing(direction, float(param("swing_width", 52.0)))
			var count := int(param("blade_count", 3))
			var spread := deg_to_rad(float(param("spread_deg", 30.0)))
			for index in range(count):
				var offset := 0.0 if count <= 1 else spread * (float(index) / float(count - 1) - 0.5)
				_launch_effect(direction.rotated(offset), "blade", float(param("blade_range", 220.0)), float(param("blade_speed", 520.0)), int(param("pierce", 1)), 0.0, Color("8fe8ff"))
		"chain_blade":
			GameAudio.play_sfx("sword")
			FusionVFX.spawn_sweep(self, attack_range, FLASH_TIME)
			for target in CombatQuery.circle(get_world_2d(), global_position, attack_range):
				_hit(target)
		"thunder_lash":
			GameAudio.play_sfx("staff")
			var hits: Array[Node2D] = []
			for target in CombatQuery.line(get_world_2d(), global_position, direction, attack_range, float(param("line_width", 24.0))):
				if _hit(target):
					hits.append(target)
			if not hits.is_empty():
				_chain_lightning(hits[0], hits)
	queue_redraw()


func _hit(target: Node2D, attack_number := -1) -> bool:
	var owner_body := get_parent()
	if owner_body == null or not owner_body.has_method("apply_weapon_damage"):
		return false
	if owner_body.apply_weapon_damage(target, damage, recipe.id, lifesteal, self, attack_number if attack_number >= 0 else _attack_count):
		_last_hit_count += 1
		return true
	return false


func _swing(direction: Vector2, width: float) -> void:
	for target in CombatQuery.line(get_world_2d(), global_position, direction, attack_range, width):
		_hit(target)


func _fire_arrow(direction: Vector2, bounces: int) -> void:
	GameAudio.play_sfx("bow")
	var world := _world()
	if world == null:
		return
	var arrow := ArrowProjectile.new()
	world.add_child(arrow)
	arrow.global_position = global_position + direction * 28.0
	arrow.bounce_remaining = bounces
	arrow.bounce_radius = float(param("bounce_radius", 160.0))
	if recipe.id == "vinelash_bow":
		arrow.use_frames(FusionVFX.FRAMES["vine_arrow"])
	arrow.launch(self, direction, maxf(0.0, attack_range - 28.0), float(param("projectile_speed", 540.0)))
	M59WeaponVFX.spawn(world, "bow_shot", arrow.global_position, direction)


## Called by ArrowProjectile when a fused-bow arrow hits.
func resolve_arrow_hit(target: Object, arrow: Node = null) -> void:
	if not (target is Node2D):
		return
	var applied := _hit(target, ArrowProjectile.attack_of(arrow))
	if applied and recipe.id == "arcane_barrage":
		_explode(target.global_position, float(param("blast_radius", 50.0)), target)


## Blast damages every OTHER enemy in the radius; the struck enemy already took the arrow hit.
func _explode(center: Vector2, radius: float, struck: Node) -> void:
	var owner_body := get_parent()
	for other in CombatQuery.circle(get_world_2d(), center, radius):
		if other != struck:
			owner_body.apply_effect_damage(other, damage, recipe.id)
	FusionVFX.spawn_burst(_world(), "arcane_burst", center, radius)


func _launch_effect(direction: Vector2, kind: String, travel: float, effect_speed: float, pierce: int, blast: float, tint: Color) -> void:
	var world := _world()
	if world == null:
		return
	var effect := EffectProjectile.new()
	effect.kind = kind
	effect.color = tint
	effect.pierce_remaining = pierce
	effect.explode_radius = blast
	world.add_child(effect)
	effect.launch(get_parent() as Node2D, global_position + direction * 20.0, direction, travel, effect_speed, damage)


## Lightning jumps from the first whip hit to up to N nearby enemies (each jump: ratio x damage).
func _chain_lightning(origin: Node2D, already_hit: Array[Node2D]) -> void:
	var owner_body := get_parent()
	var excluded := {}
	for target in already_hit:
		excluded[target.get_instance_id()] = true
	var current := origin
	var world := _world()
	_chain_points.clear()
	_chain_points.append(origin.global_position)
	for _jump in range(int(param("chain_count", 4))):
		var next := CombatQuery.nearest_enemy(get_tree(), current.global_position, float(param("chain_radius", 160.0)), excluded)
		if next == null:
			break
		excluded[next.get_instance_id()] = true
		owner_body.apply_effect_damage(next, damage * float(param("chain_ratio", 0.7)), recipe.id)
		_chain_points.append(next.global_position)
		FusionVFX.spawn_lightning(world, current.global_position, next.global_position, FLASH_TIME)
		current = next


func _draw() -> void:
	if _flash_remaining <= 0.0 or recipe == null:
		return
	var alpha := clampf(_flash_remaining / FLASH_TIME, 0.0, 1.0)
	var color_a := Color(recipe.icon_color_a, alpha)
	var color_b := Color(recipe.icon_color_b, alpha)
	match recipe.id:
		"runeblade", "storm_edge":
			var angle := _flash_direction.angle()
			draw_arc(Vector2.ZERO, attack_range * 0.85, angle - 0.7, angle + 0.7, 14, color_a, 4.0)
		"thunder_lash":
			draw_line(Vector2.ZERO, _flash_direction * attack_range, color_b, 4.0)


func reset_weapon() -> void:
	super.reset_weapon()
	_flash_remaining = 0.0
