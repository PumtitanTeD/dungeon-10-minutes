extends SceneTree
## v0.7 Phase 2: weapon levels, upgrade cards, new fusion, whip, heroes, passive caps.

var failures: Array[String] = []
var checks := 0
var scene: Node2D


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func physics_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func make_state(seed_value: int, starting := "sword") -> M3RunState:
	var value := M3RunState.new()
	value.definitions.assign(GameData.WEAPONS)
	root.add_child(value)
	value.reset_run(seed_value, starting)
	return value


const TEST_SAVE := "user://v07_phase2_test_progress.cfg"


func _run() -> void:
	# Isolated save file: Vine Warden is locked by default since Phase 3.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.set_coins_for_test(500)
	MetaProgress.buy("hero_vine_warden")
	_test_old_fusion_removed()
	_test_levels_and_pool()
	_test_fill_rules()
	_test_additive_bonuses()
	_test_recipes_and_rarity()
	_test_traits_data()
	_test_passive_caps()
	await _test_combat()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_old_fusion_removed() -> void:
	var state := make_state(1)
	check(not state.has_method("fuse"), "old M3RunState.fuse is removed")
	check(not state.get_script().get_script_constant_map().has("MAX_FUSION"), "old MAX_FUSION constant is removed")
	check(state.add_weapon("sword", 2) and not state.slots[1].has("fusion"), "slot items have no fusion field")
	var rig_source := (load("res://scripts/weapons/weapon_rig.gd") as GDScript).source_code
	check(not rig_source.contains("fusion"), "WeaponRig damage formula has no fusion term")
	check(is_equal_approx(state.item_damage(state.slots[1]), 12.0 * (1.0 + 0.18 * 2)), "damage = base x rarity with no fusion term")
	state.queue_free()


func _test_levels_and_pool() -> void:
	var state := make_state(2)
	check(state.weapon_level("sword") == 1 and state.weapon_level("bow") == 0, "starting type is Lv1, unheld type is Lv0")
	state.add_weapon("bow", 0)
	state.add_weapon("bow", 1)
	check(state.weapon_level("bow") == 1, "type starts at Lv1 when first obtained")
	check(",".join(state.upgradeable_types()) == "sword,bow", "card pool lists each held type once")
	for _i in range(4):
		check(state.apply_upgrade("bow"), "bow levels up")
	check(state.weapon_level("bow") == 5 and not state.apply_upgrade("bow"), "levels stop at Lv5")
	check(not state.upgradeable_types().has("bow"), "Lv5 type leaves the card pool")
	check(state.next_upgrade_card("sword").level == 2 and state.next_upgrade_card("bow") == null, "pool offers the next level card")
	check(not state.apply_upgrade("staff"), "cannot upgrade an unheld type")
	# Levels persist when the weapon is replaced.
	while state.slots.size() < state.MAX_SLOTS:
		state.add_weapon("sword", 0)
	state.add_weapon("staff", 0, 1)
	state.add_weapon("staff", 0, 2)
	check(not state.has_weapon("bow") and state.weapon_level("bow") == 5, "level persists after the weapon is replaced")
	state.add_weapon("bow", 0, 3)
	check(state.weapon_level("bow") == 5, "re-obtained type keeps its level")
	check(GameData.UPGRADE_CARDS.size() == 16, "16 upgrade cards defined as data")
	state.queue_free()


func _test_fill_rules() -> void:
	var state := make_state(3)
	check(state.prepare_card_choices(3, 1, true) and state.card_choices.size() == 3, "three cards offered")
	check(state.card_choices[0].kind == "upgrade" and state.card_choices[0].type == "sword", "upgrade cards come first")
	check(state.card_choices[1].kind == "passive" and state.card_choices[2].kind == "passive", "fewer than 3 upgrades are filled with passives")
	var gold := state.gold
	check(state.choose_card(0) and state.weapon_level("sword") == 2 and state.card_choices.is_empty(), "choosing a card applies it once")
	check(not state.choose_card(0) and state.gold == gold, "no second pick from one set")
	for _i in range(3):
		state.apply_upgrade("sword")
	for passive_id in state.PASSIVES:
		state.passive_levels[passive_id] = state.passive_cap(passive_id)
	var before := state.gold
	check(not state.prepare_card_choices(3, 1, true) and state.gold == before + 20, "no cards left gives +20 gold")
	state.passive_levels["damage"] = 4
	check(state.prepare_card_choices(3, 1, true) and state.card_choices.size() == 1, "only remaining cards are shown")
	# Two picks (used by Challenge rewards later).
	var picks := make_state(4)
	picks.add_weapon("bow", 0)
	check(picks.prepare_card_choices(3, 2, false) and picks.card_choices.size() == 2, "upgrade-only set has no passive filler")
	check(picks.choose_card(0) and picks.card_picks == 1 and not picks.card_choices.is_empty(), "second pick rebuilds the set")
	check(picks.choose_card(0) and picks.card_picks == 0, "both picks resolve")
	state.queue_free()
	picks.queue_free()


func _test_additive_bonuses() -> void:
	var state := make_state(5)
	var lv1 := state.item_damage(state.slots[0])
	state.apply_upgrade("sword")
	state.apply_upgrade("sword")
	state.apply_upgrade("sword")
	check(is_equal_approx(state.weapon_bonus("sword", "damage"), 0.4), "Lv2 +20% plus Lv4 +20% = +40%")
	check(is_equal_approx(state.item_damage(state.slots[0]), lv1 * 1.4), "damage bonuses add, not multiply")
	state.add_weapon("bow", 0)
	for _i in range(3):
		state.apply_upgrade("bow")
	check(is_equal_approx(state.item_attack_rate(state.slots[1]), 1.3 * 1.2), "Bow Lv4 attack speed +20%")
	state.add_weapon("whip", 0)
	state.apply_upgrade("whip")
	state.apply_upgrade("whip")
	check(is_equal_approx(state.item_range(state.slots[2]), 140.0 * 1.25), "Whip Lv3 reach +25%")
	state.queue_free()


func _test_recipes_and_rarity() -> void:
	check(GameData.RECIPES.size() == 6, "six recipes defined as data")
	var state := make_state(6, "bow")
	state.slots[0].rarity = 2  # Rare bow
	state.add_weapon("whip", 3)  # Epic whip
	var recipe := GameData.recipe("vinelash_bow")
	check(not state.recipe_ready(recipe), "recipe not ready below Lv5")
	for _i in range(4):
		state.apply_upgrade("bow")
		state.apply_upgrade("whip")
	check(state.recipe_ready(recipe), "recipe ready with both types at Lv5")
	var size := state.slots.size()
	check(state.fuse_recipe("vinelash_bow"), "fusion succeeds")
	check(state.slots.size() == size - 1 and state.slots[0].type == "vinelash_bow" and state.is_fused(state.slots[0]), "two items become one fused item and free a slot")
	check(int(state.slots[0].rarity) == 2, "Rare + Epic fuses to Rare (lower rarity)")
	check(not state.upgradeable_types().has("vinelash_bow") and not state.apply_upgrade("vinelash_bow"), "fused weapons are never offered or upgraded")
	check(not state.recipe_ready(recipe) and not state.fuse_recipe("vinelash_bow"), "fused weapon cannot be fused again")
	check(is_equal_approx(state.item_damage(state.slots[0]), 11.0 * (1.0 + 0.18 * 2)), "fused damage uses recipe base and normal rarity multiplier")
	# Divine + Divine, and choosing which duplicate is consumed.
	var divine := make_state(7, "sword")
	divine.slots[0].rarity = 6
	divine.add_weapon("bow", 6)
	divine.add_weapon("bow", 1)
	for _i in range(4):
		divine.apply_upgrade("sword")
		divine.apply_upgrade("bow")
	check(not divine.fuse_recipe("storm_edge"), "duplicate ingredient needs an explicit slot choice")
	check(divine.fuse_recipe("storm_edge", 0, 1) and int(divine.slots[0].rarity) == 6, "Divine + Divine fuses to Divine")
	check(divine.slots.size() == 2 and int(divine.slots[1].rarity) == 1 and divine.slots[1].type == "bow", "the chosen copy is consumed, the other stays")
	check(divine.has_weapon("bow") and not divine.has_weapon("sword"), "consumed sword no longer counts for synergies")
	state.queue_free()
	divine.queue_free()


func _test_traits_data() -> void:
	check(GameData.HEROES.size() == 4 and GameData.hero("vine_warden").starting_weapon == "whip", "four heroes defined as data (v0.8.2c Astral Blinker)")
	check(GameData.hero("vine_warden").coin_cost == 500 and GameData.hero("warrior").coin_cost == 0, "hero coin cost stored")
	var archer := make_state(8, "bow")
	archer.apply_hero(GameData.hero("archer"))
	check(is_equal_approx(archer.item_range(archer.slots[0]), 310.0 * 1.1), "Archer trait: weapon range +10%")
	archer.queue_free()


func _test_passive_caps() -> void:
	var state := make_state(9)
	state.passive_levels["move_speed"] = 3
	state.passive_levels["critical_chance"] = 14
	check(not state.available_passives().has("move_speed") and not state.available_passives().has("critical_chance"), "maxed passives leave the pool")
	check(state.passive_cap("damage") == 5 and state.passive_cap("attack_speed") == 5 and state.passive_cap("max_hp") == 5, "caps match spec")
	state.award_exp(state.exp_threshold())
	check(state.choices.size() == 3 and not state.choices.has("move_speed"), "level-up never offers a maxed passive")
	state.passive_levels["damage"] = 5
	state.passive_levels["attack_speed"] = 5
	state.choices.clear()
	state._prepare_choices()
	check(state.choices.size() == 1 and state.choices[0] == "max_hp", "fewer than 3 passives shows fewer cards")
	check(state.choose_passive("max_hp") and state.pending_levels == 0, "remaining passive can be chosen")
	state.passive_levels["max_hp"] = 5
	var gold := state.gold
	state.award_exp(state.exp_threshold())
	check(state.pending_levels == 0 and state.gold == gold + 20 and state.choices.is_empty(), "no passive left gives +20 gold")
	state.open_shop()
	check(not state.shop_offers.any(func(offer: Dictionary) -> bool: return offer.kind == "passive"), "shop offers no maxed passive")
	state.queue_free()


# --- Scene-based combat checks ------------------------------------------------

func spawn_enemy(position: Vector2) -> Node2D:
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.visual_type = "stone_golem"
	enemy.move_speed = 0.0
	enemy.attack_damage = 0.0
	enemy.position = position
	scene.add_child(enemy)
	enemy.health.max_health = 5000.0
	enemy.health.reset_health()
	enemy.health.post_hit_invincibility = 0.08
	return enemy


func hp_lost(enemy: Node2D) -> float:
	return enemy.health.max_health - enemy.health.current_health


func weapon_of(script_class: String) -> WeaponBase:
	for weapon in scene.player.weapon_rig.equipped_weapons():
		if weapon.get_script() != null and (weapon.get_script().get_global_name() == script_class or (script_class == "sword" and weapon == scene.player.basic_sword)):
			return weapon
	return null


func reset_scene(hero: String, seed_value: int) -> M3RunState:
	scene.clear_enemies()
	scene.clear_effects()
	scene.m3_interface.force_close()
	scene.selected_character = hero
	scene.player.configure_character(hero)
	scene.start_new_run(seed_value)
	scene.clear_enemies()
	scene.player.global_position = Vector2(480, 270)
	scene.player.health.post_hit_invincibility = 0.0
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false
	return scene.progression


func disable_weapons() -> void:
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false


func _test_combat() -> void:
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	await physics_frames(2)
	var origin := Vector2(480, 270)

	# Character select shows all three heroes.
	scene.run_state = "select"
	scene.m3_interface.show_character_select()
	check(scene.m3_interface.options.get_child_count() == 4 and scene.m3_interface.options.find_child("HeroCard_vine_warden", false, false) != null, "character select shows Warrior, Archer, Vine Warden and Astral Blinker")
	check(scene.select_character("vine_warden") and scene.progression.slots[0].type == "whip", "Vine Warden starts with the whip")
	check(scene.player.pixel_animator.actor_id == "vine_warden" and scene.player.pixel_animator.self_modulate == Color.WHITE, "Vine Warden uses its own untinted art")
	scene.m3_interface.force_close()

	# Whip hits every enemy on its line, not off-line ones.
	var state := reset_scene("vine_warden", 7001)
	var whip := weapon_of("WhipWeapon") as WhipWeapon
	var line_a := spawn_enemy(origin + Vector2(50, 0))
	var line_b := spawn_enemy(origin + Vector2(110, 0))
	var off_line := spawn_enemy(origin + Vector2(80, 70))
	await physics_frames(3)
	whip.attack(Vector2.RIGHT)
	check(hp_lost(line_a) > 0.0 and hp_lost(line_b) > 0.0, "whip hits several enemies in a line")
	check(hp_lost(off_line) == 0.0, "whip misses enemies off the line")

	# Whip Lv4 lifesteal and Lv5 front + back.
	scene.clear_enemies()
	for _i in range(4):
		state.apply_upgrade("whip")
	disable_weapons()
	whip = weapon_of("WhipWeapon") as WhipWeapon
	check(whip.front_back and is_equal_approx(whip.lifesteal, 0.03), "whip Lv4/Lv5 bonuses applied")
	var front := spawn_enemy(origin + Vector2(60, 0))
	var back := spawn_enemy(origin + Vector2(-60, 0))
	await physics_frames(3)
	scene.player.health.current_health = 50.0
	whip.attack(Vector2.RIGHT)
	check(hp_lost(front) > 0.0 and hp_lost(back) > 0.0, "whip Lv5 strikes front and back at once")
	check(scene.player.health.current_health > 50.0, "whip Lv4 lifesteal heals the hero")

	# Vine Warden regen trait.
	scene.clear_enemies()
	scene.player.health.current_health = 50.0
	await create_timer(3.2).timeout
	check(scene.player.health.current_health >= 50.0 + scene.player.health.max_health * 0.01 - 0.01, "Vine Warden regenerates 1% max HP every 3 s")

	# Warrior trait and sword Lv5 double swing.
	state = reset_scene("warrior", 7002)
	scene.player.health.reset_health()
	scene.player.take_damage(20.0)
	check(is_equal_approx(scene.player.health.current_health, scene.player.health.max_health - 18.0), "Warrior trait: damage taken -10%")
	for _i in range(4):
		state.apply_upgrade("sword")
	disable_weapons()
	var sword = scene.player.basic_sword
	check(sword.double_swing and is_equal_approx(sword.area_multiplier, 1.25), "sword Lv3/Lv5 bonuses applied")
	var target := spawn_enemy(origin + Vector2(40, 0))
	await physics_frames(3)
	var hits := [0]
	target.health.damaged.connect(func(_amount: float) -> void: hits[0] += 1)
	sword.attack(Vector2.RIGHT)
	await create_timer(0.35).timeout
	check(hits[0] == 2, "sword Lv5 each attack swings twice")

	# Archer: Lv3 extra arrow, Lv5 pierce.
	state = reset_scene("archer", 7003)
	check(is_equal_approx(weapon_of("BowWeapon").attack_range, 310.0 * 1.1), "Archer range trait reaches the bow")
	for _i in range(4):
		state.apply_upgrade("bow")
	disable_weapons()
	var bow := weapon_of("BowWeapon") as BowWeapon
	check(bow.extra_arrows == 1 and bow.pierce == 2, "bow Lv3/Lv5 bonuses applied")
	var row: Array[Node2D] = [spawn_enemy(origin + Vector2(70, 0)), spawn_enemy(origin + Vector2(120, 0)), spawn_enemy(origin + Vector2(170, 0))]
	await physics_frames(3)
	bow.attack(Vector2.RIGHT)
	var arrows := get_nodes_in_group("room_effects").filter(func(node: Node) -> bool: return node is ArrowProjectile)
	check(arrows.size() == 2, "bow Lv3 fires +1 arrow with spread")
	await create_timer(0.6).timeout
	check(row.all(func(enemy: Node2D) -> bool: return hp_lost(enemy) > 0.0), "bow Lv5 arrows pierce 2 enemies")

	# Staff Lv5 burn: refreshes, no stacking, deals 25%/s for 2 s.
	scene.clear_enemies()
	scene.clear_effects()
	state.add_weapon("staff", 0)
	for _i in range(4):
		state.apply_upgrade("staff")
	disable_weapons()
	var staff := weapon_of("StaffWeapon") as StaffWeapon
	check(is_equal_approx(staff.burn_ratio, 0.25) and is_equal_approx(staff.radius_multiplier, 1.3), "staff Lv3/Lv5 bonuses applied")
	var burning := spawn_enemy(origin + Vector2(165, 0))
	await physics_frames(3)
	staff.attack(Vector2.RIGHT)
	var after_hit := hp_lost(burning)
	check(after_hit > 0.0 and burning.get_node_or_null("BurnEffect") != null, "staff Lv5 hit applies burn")
	BurnEffect.apply(burning, scene.player, staff.damage * 0.25, 2.0, 0.5)
	check(burning.get_children().filter(func(node: Node) -> bool: return node is BurnEffect).size() == 1, "burn refreshes instead of stacking")
	await create_timer(2.3).timeout
	var burn_damage := hp_lost(burning) - after_hit
	check(is_equal_approx(snappedf(burn_damage, 0.01), snappedf(staff.damage * 0.5, 0.01)), "burn deals 25% of hit damage per second for 2 s")
	check(burning.get_node_or_null("BurnEffect") == null, "burn expires")

	# Every fused weapon builds and damages an enemy in front.
	# Where a second enemy sits so only the recipe's extra effect can reach it.
	var second_positions := {
		"vinelash_bow": Vector2(170, 0), "runeblade": Vector2(150, 35), "storm_edge": Vector2(170, 0),
		"chain_blade": Vector2(-100, 0), "arcane_barrage": Vector2(90, 20), "thunder_lash": Vector2(170, 0),
	}
	for recipe in GameData.RECIPES:
		state = reset_scene("warrior", 7100)
		state.slots.clear()
		state.slots.append({"id": 99, "type": recipe.id, "rarity": 0, "fused": true})
		state.loadout_changed.emit()
		disable_weapons()
		# v0.8.5b: an open room, so no inset wall stands between the hero and the targets.
		scene.arena.apply_room("open", "stone_ruins", 0)
		scene.player.position = origin
		var fused := weapon_of("FusedWeapon") as FusedWeapon
		# Runeblade: target beyond swing reach, so only the wave and its blast can hit.
		var victim := spawn_enemy(origin + (Vector2(150, 0) if recipe.id == "runeblade" else Vector2(60, 0)))
		var second := spawn_enemy(origin + second_positions[recipe.id])
		await physics_frames(3)
		fused.attack(Vector2.RIGHT)
		await create_timer(0.5).timeout
		check(fused != null and hp_lost(victim) > 0.0, "%s damages an enemy" % recipe.display_name)
		check(hp_lost(second) > 0.0, "%s extra effect reaches a second enemy" % recipe.display_name)

	scene.queue_free()
	await process_frame
