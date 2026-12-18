class_name WeaponRig
extends Node

var state: M3RunState
var player: CharacterBody2D
var _equipped_nodes: Array[WeaponBase] = []


func configure(owner_player: CharacterBody2D, run_state: M3RunState) -> void:
	player = owner_player
	state = run_state
	if not state.loadout_changed.is_connected(rebuild):
		state.loadout_changed.connect(rebuild)
	rebuild()


func equipped_weapons() -> Array[WeaponBase]:
	var result: Array[WeaponBase] = []
	if player != null and player.basic_sword.enabled:
		result.append(player.basic_sword)
	for weapon in _equipped_nodes:
		if is_instance_valid(weapon) and not weapon.is_queued_for_deletion():
			result.append(weapon)
	return result


func rebuild() -> void:
	if state == null or player == null:
		return
	for weapon in _equipped_nodes:
		if is_instance_valid(weapon):
			weapon.enabled = false
			weapon.queue_free()
	_equipped_nodes.clear()
	player.basic_sword.enabled = false
	if player.has_method("_on_divine_attack") and player.basic_sword.attacked.is_connected(player._on_divine_attack):
		player.basic_sword.attacked.disconnect(player._on_divine_attack)
	for index in range(state.slots.size()):
		var item := state.slots[index]
		var weapon_type := String(item.type)
		var weapon: WeaponBase
		if state.is_fused(item):
			var recipe := GameData.recipe(weapon_type)
			if recipe == null:
				continue
			var fused := FusedWeapon.new()
			fused.recipe = recipe
			fused.lifesteal = float(recipe.params.get("lifesteal", 0.0))
			weapon = fused
			player.add_child(weapon)
			_equipped_nodes.append(weapon)
		else:
			if state.definition(weapon_type) == null:
				continue
			if index == 0 and weapon_type == "sword":
				weapon = player.basic_sword
			else:
				match weapon_type:
					"sword": weapon = preload("res://scripts/weapons/basic_sword.gd").new()
					"bow": weapon = BowWeapon.new()
					"staff": weapon = StaffWeapon.new()
					"whip": weapon = WhipWeapon.new()
					_: continue
				player.add_child(weapon)
				_equipped_nodes.append(weapon)
			_apply_upgrades(weapon, weapon_type)
		weapon.weapon_type = weapon_type
		weapon.damage = state.item_damage(item)
		weapon.attack_range = state.item_range(item)
		weapon.attacks_per_second = state.item_attack_rate(item)
		weapon.uses_stored_aim = index == 0
		if not weapon.attacked.is_connected(player._on_weapon_attacked):
			weapon.attacked.connect(player._on_weapon_attacked)
		# v0.8.2b: Divine weapons leave occasional sparkles on their attacks.
		var divine := DivineFx.is_divine(int(item.get("rarity", 0)))
		weapon.set_meta("divine", divine)
		if player.has_method("_on_divine_attack"):
			if divine and not weapon.attacked.is_connected(player._on_divine_attack):
				weapon.attacked.connect(player._on_divine_attack)
			elif not divine and weapon.attacked.is_connected(player._on_divine_attack):
				weapon.attacked.disconnect(player._on_divine_attack)
		weapon.enabled = true


## Per-type level bonuses. Bonuses of the same stat add (see M3RunState.weapon_bonus).
func _apply_upgrades(weapon: WeaponBase, weapon_type: String) -> void:
	weapon.lifesteal = state.weapon_bonus(weapon_type, "lifesteal")
	match weapon_type:
		"sword":
			weapon.set("area_multiplier", 1.0 + state.weapon_bonus("sword", "area"))
			weapon.set("double_swing", state.weapon_bonus("sword", "double_swing") > 0.0)
			weapon.set("second_swing_delay", float(state.weapon_param("sword", "double_swing", "delay", 0.12)))
		"bow":
			weapon.set("extra_arrows", int(round(state.weapon_bonus("bow", "projectiles"))))
			weapon.set("spread_deg", float(state.weapon_param("bow", "projectiles", "spread_deg", 10.0)))
			weapon.set("pierce", int(round(state.weapon_bonus("bow", "pierce"))))
		"staff":
			weapon.set("radius_multiplier", 1.0 + state.weapon_bonus("staff", "area"))
			weapon.set("burn_ratio", state.weapon_bonus("staff", "burn"))
			weapon.set("burn_duration", float(state.weapon_param("staff", "burn", "duration", 2.0)))
			weapon.set("burn_tick", float(state.weapon_param("staff", "burn", "tick", 0.5)))
		"whip":
			weapon.set("front_back", state.weapon_bonus("whip", "front_back") > 0.0)
