extends SceneTree

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func make_state(seed_value: int) -> M3RunState:
	var value := M3RunState.new()
	value.definitions = [load("res://data/weapons/sword.tres"), load("res://data/weapons/bow.tres"), load("res://data/weapons/staff.tres")]
	root.add_child(value)
	value.reset_run(seed_value)
	return value


func make_enemy(parent: Node2D, position: Vector2) -> CharacterBody2D:
	var enemy := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate() as CharacterBody2D
	enemy.position = position
	parent.add_child(enemy)
	enemy.move_speed = 0.0
	enemy.attack_damage = 0.0
	enemy.health.max_health = 500.0
	enemy.health.post_hit_invincibility = 0.0
	enemy.health.reset_health()
	return enemy


func _run() -> void:
	var a := make_state(7755)
	var b := make_state(7755)
	var rolls_a: Array[int] = []
	var rolls_b: Array[int] = []
	for _i in range(30):
		rolls_a.append(a.roll_rarity())
		rolls_b.append(b.roll_rarity())
	check(rolls_a == rolls_b, "seeded rarity rolls reproduce")
	check(a.RARITIES.size() == 7 and a.rarity_weights.size() == 7, "seven weighted rarities exist")
	check(a.slots.size() == 1 and a.slots[0].type == "sword", "run starts with one sword")
	check(a.add_weapon("bow", 2) and a.add_weapon("staff", 1), "bow and staff items equip")
	check(a.set_main_slot(1) and a.slots[0].type == "bow", "main weapon can change without losing items")
	check(a.add_weapon("sword", 0) and a.add_weapon("sword", 0) and a.add_weapon("bow", 0), "six slots can fill")
	var before_ids: Array[int] = []
	for item in a.slots:
		before_ids.append(item.id)
	check(a.slots.size() == 6 and not a.add_weapon("staff", 0), "seventh weapon needs explicit replacement")
	check(not a.add_weapon("staff", 0, 6) and before_ids.size() == a.slots.size(), "invalid replacement retains inventory")
	check(a.add_weapon("staff", 0, 5) and a.slots.size() == 6, "full inventory replaces only selected slot")
	var ids: Dictionary = {}
	for item in a.slots:
		ids[item.id] = true
	check(ids.size() == 6, "equipped slots have unique item identities")
	# v0.7: duplicate-weapon fusion was removed (new recipe fusion is covered by tests/v07_phase2_test.gd).
	check(not a.has_method("fuse") and not a.slots[3].has("fusion"), "old duplicate fusion API and fusion field are gone")
	var baseline_crits := 0
	var upgraded_crits := 0
	a.passive_levels["critical_chance"] = 5
	for _roll in range(300):
		if a.roll_critical():
			upgraded_crits += 1
		if b.roll_critical():
			baseline_crits += 1
	check(upgraded_crits > baseline_crits + 45, "Critical Chance passive materially raises critical frequency")

	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.character_select_enabled = false
	root.add_child(scene)
	await frames(3)
	var state: M3RunState = scene.progression
	var player: CharacterBody2D = scene.player
	var ui: M3Interface = scene.m3_interface
	player.basic_sword.enabled = false
	scene.set_combat_enabled(false)
	# v0.8.4: new layouts changed the seeded room 1; these checks place enemies in the open room.
	scene.arena.apply_room("open", "stone_ruins", 0)
	await frames(2)
	ui.inventory_button.pressed.emit()
	check(paused and ui.panel.visible and ui.options.get_child_count() >= 1, "weapon inventory opens from mobile HUD")
	ui.close_modal()
	check(not paused, "inventory close resumes gameplay")
	state.enemy_exp = 25
	# v0.8.2 divides kill EXP and gold by spawn.reward_div (tests/v082_spawns_test.gd); this
	# check keeps the per-kill reward path at divider 1.
	var reward_div := GameData.difficulty().spawn_reward_div
	GameData.difficulty().spawn_reward_div = 1.0
	# v0.8.2b: rooms divide by their own count multiplier (room "reward_div"); use 1 here too.
	scene.get_current_room()["reward_div"] = 1.0
	var reward_enemy := make_enemy(scene, Vector2(700, 350))
	reward_enemy.defeated.connect(scene._on_enemy_defeated)
	var chaser := make_enemy(scene, Vector2(700, 270))
	chaser.move_speed = 90.0
	var gold_before: int = state.gold
	var level_before: int = state.level
	reward_enemy.take_damage(999.0)
	check(state.gold == gold_before + state.enemy_gold and state.level == level_before + 1, "enemy death grants EXP and Gold immediately")
	var gold_after: int = state.gold
	scene._on_enemy_defeated(reward_enemy)
	check(state.gold == gold_after, "duplicate death signal cannot duplicate rewards")
	GameData.difficulty().spawn_reward_div = reward_div
	# v0.7: a level-up mid-room only shows the badge; the pick screen opens after the clear.
	# v0.8.1: the kill that levels up freezes the world briefly first (no pick screen).
	check(paused and scene.is_frozen() and not ui.panel.visible and state.choices.size() == 3, "level up mid-room freezes the world briefly without a pick screen")
	scene._end_level_freeze(scene._freeze_token)
	check(not paused and not ui.panel.visible and ui._level_badge.visible and state.choices.size() == 3, "level up mid-room does not interrupt combat")
	ui.show_level_choices()
	check(paused and ui.panel.visible and state.choices.size() == 3, "the level-up screen pauses gameplay and shows three choices")
	var paused_position: Vector2 = chaser.position
	await frames(5)
	check(chaser.position.is_equal_approx(paused_position), "enemy movement stops during passive selection")
	var unique_choices: Dictionary = {}
	for choice in state.choices:
		unique_choices[choice] = true
	check(unique_choices.size() == 3 and not state.choose_passive("invalid"), "passive choices are distinct and validated")
	var selected: String = state.choices[0]
	(ui.options.get_child(0) as Button).pressed.emit()
	check(not paused and state.passive_count(selected) == 1, "selection applies a passive and safely resumes")
	chaser.queue_free()
	state.award_exp(180)
	var queued: int = state.pending_levels
	while state.pending_levels > 0:
		ui._select_passive(state.choices[0])
	check(queued >= 3 and not paused, "multiple pending levels resolve in order")
	check(state.passive_count("max_hp") + state.passive_count("damage") + state.passive_count("attack_speed") + state.passive_count("move_speed") + state.passive_count("critical_chance") == 1 + queued, "passive stacks are retained")
	state.reset_run(2222)
	player.configure_run_state(state)
	player.reset_player()
	var original_damage: float = player.basic_sword.damage
	var original_speed: float = player.basic_sword.attacks_per_second
	state.passive_levels = {"damage": 1, "attack_speed": 1, "max_hp": 1, "move_speed": 1}
	state.loadout_changed.emit()
	check(player.basic_sword.damage > original_damage and player.basic_sword.attacks_per_second > original_speed, "Damage and Attack Speed passives recalculate weapon stats")
	check(player.health.max_health == 120.0 and player.speed > 220.0, "Max HP and Move Speed passives recalculate player stats")

	state.reset_run(4321)
	player.configure_run_state(state)
	player.reset_player(Vector2(480, 270))
	player.basic_sword.enabled = false
	state.add_weapon("bow", 0)
	state.add_weapon("staff", 0)
	await frames(2)
	var bow: BowWeapon = null
	var staff: StaffWeapon = null
	for child in player.get_children():
		if child is BowWeapon:
			bow = child
		elif child is StaffWeapon:
			staff = child
	check(bow != null and staff != null, "all three weapon runtimes are equipped")
	check(bow != null and staff != null and not bow.uses_stored_aim and not staff.uses_stored_aim, "secondary weapons choose targets independently of stored aim")
	if bow != null and staff != null:
		bow.enabled = false
		staff.enabled = false
		player.position = Vector2(480, 270)
		var marked := make_enemy(scene, Vector2(600, 270))
		var nearby := make_enemy(scene, Vector2(630, 325))
		await frames(2)
		player.apply_weapon_damage(marked, 10.0, "sword")
		check(marked.has_meta("mark_until"), "sword applies Mark only with Bow equipped")
		var marked_hp: float = marked.health.current_health
		bow.chain_chance = 0.0
		bow.attack(Vector2.RIGHT)
		check(is_equal_approx(marked.health.current_health, marked_hp), "Bow damage waits for the visible projectile impact")
		await frames(18)
		check(marked.health.current_health <= marked_hp - bow.damage * 1.4, "Bow deals bonus damage to Marked targets")
		bow._cooldown_remaining = 0.0
		marked.health.reset_health()
		nearby.health.reset_health()
		bow.chain_chance = 1.0
		bow.attack(Vector2.RIGHT)
		await frames(18)
		check(nearby.health.current_health < nearby.health.max_health, "Staff enables one Bow chain hit on another enemy")
		check(bow._last_hit_count == 1, "chain effect does not recurse or duplicate primary hit")
		marked.queue_free()
		nearby.queue_free()
		await frames(2)
		var staff_target := make_enemy(scene, Vector2(645, 270))
		await frames(2)
		staff.attack(Vector2.RIGHT)
		check(staff_target.health.current_health < staff_target.health.max_health, "Staff area blast deals actual damage")
		staff_target.queue_free()
		var auto_target := make_enemy(scene, Vector2(640, 270))
		await frames(2)
		var bow_count: int = bow._attack_count
		var staff_count: int = staff._attack_count
		bow._cooldown_remaining = 0.0
		staff._cooldown_remaining = 0.0
		bow.enabled = true
		staff.enabled = true
		await frames(3)
		check(bow._attack_count > bow_count and staff._attack_count > staff_count, "Bow and Staff auto-attack on independent cooldowns")
		bow.enabled = false
		staff.enabled = false
		auto_target.queue_free()
		var common_damage: float = bow.damage
		state.add_weapon("bow", 6)
		var divine_damage := 0.0
		for child in player.get_children():
			if child is BowWeapon and child != bow and not child.is_queued_for_deletion():
				divine_damage = child.damage
		check(divine_damage > common_damage, "Divine rarity increases weapon damage over Common")

	state.reset_run(900)
	player.configure_run_state(state)
	player.reset_player()
	scene.run_state = "cleared"
	# v0.7: Shop is a room; its offers add an upgrade card for the held weapon type.
	# v0.8.2b: the flask is on sale only while the hero holds fewer than 2.
	state.flasks = 1
	state.complete_room({"type": "shop"})
	var kinds := state.shop_offers.map(func(offer: Dictionary) -> String: return String(offer.kind))
	check(state.shop_offers.size() == 6 and kinds.count("weapon") == 2 and kinds.has("passive") and kinds.has("flask") and kinds.has("special") and kinds.has("upgrade"), "Shop room offers weapons, passive, a flask (v0.8.2, replaces the heal), special item and an upgrade card")
	ui.show_shop()
	check(paused and ui.panel.visible, "shop interaction pauses combat")
	ui.close_modal()
	check(not paused, "closing shop resumes combat")
	var weapon_offer: Dictionary = state.shop_offers[0]
	check(not state.buy_offer(weapon_offer.id, player), "unaffordable purchase does not change inventory")
	state.gold = 500
	var price: int = weapon_offer.price
	check(state.buy_offer(weapon_offer.id, player) and state.gold == 500 - price, "valid weapon purchase deducts Gold once")
	var after_purchase: int = state.gold
	check(not state.buy_offer(weapon_offer.id, player) and state.gold == after_purchase, "sold offers cannot be purchased twice")
	# v0.8.2 limited healing: the shop sells a flask instead of a heal.
	var flask_offer: Dictionary = state.shop_offers[3]
	state.flasks = 2
	check(String(flask_offer.kind) == "flask" and not state.buy_offer(flask_offer.id, player), "flask purchase is refused while holding the maximum")
	state.flasks = 1
	check(state.buy_offer(flask_offer.id, player) and state.flasks == 2, "flask purchase adds a flask")
	var treasure := state.claim_treasure()
	check(not treasure.is_empty() and state.treasure_claimed, "treasure grants one weapon and Gold")
	check(state.claim_treasure().is_empty(), "treasure cannot be collected twice")
	check(state.gold >= 0, "Gold never becomes negative")
	state.complete_room({"type": "treasure"})
	state.open_shop()
	while state.slots.size() < state.MAX_SLOTS:
		state.add_weapon("sword", 0)
	var full_gold: int = state.gold
	var pending := state.claim_treasure()
	check(pending.has("needs_replacement") and state.gold == full_gold and not state.treasure_claimed, "full inventory holds treasure without collecting or charging")
	var same_reward := state.claim_treasure()
	check(same_reward.type == pending.type and same_reward.rarity == pending.rarity, "pending treasure stays fixed until replacement")
	var replaced := state.claim_treasure(2)
	check(replaced.has("gold") and state.slots.size() == 6 and state.treasure_claimed, "treasure replacement commits once")
	var full_offer: Dictionary = state.shop_offers[0]
	state.gold = 500
	check(not state.buy_offer(full_offer.id, player) and state.gold == 500, "full shop purchase without replacement preserves Gold")
	check(state.buy_offer(full_offer.id, player, 2) and state.gold == 500 - full_offer.price, "shop replacement charges only after valid slot selection")

	scene.start_new_run(31415)
	scene.set_combat_enabled(false)
	scene.arena.apply_room("open", "stone_ruins", 0)
	scene.run_state = "idle"
	player.health.post_hit_invincibility = 0.0
	player.take_damage(30.0)
	var hurt_hp: float = player.health.current_health
	state.healing_drop_chance = 1.0
	state.enemy_exp = 0
	var drop_enemy := make_enemy(scene, Vector2(520, 270))
	drop_enemy.defeated.connect(scene._on_enemy_defeated)
	drop_enemy.take_damage(999.0)
	await frames(2)
	var pickups := get_nodes_in_group("room_pickups")
	check(pickups.size() == 1, "configured healing drop creates one collectible")
	if pickups.size() == 1:
		player.position = ActorFeet.place(player, pickups[0].position)
		await frames(3)
		check(player.health.current_health > hurt_hp, "touching healing drop restores player HP")

	var wins := 0
	for seed_value in range(501, 511):
		scene.start_new_run(seed_value)
		var room_count: int = scene.dungeon.size()
		for room_index in range(room_count):
			scene.debug_defeat_room_enemies()
			if room_index < room_count - 1:
				scene.debug_enter_exit()
				await frames(1)
		if scene.run_state == "victory" and state.gold >= 0 and state.slots.size() <= 6:
			wins += 1
	check(wins == 10, "ten seeded M3 runs finish without invalid state or softlock")
	scene.start_new_run(777)
	check(state.level == 1 and state.exp == 0 and state.gold == 0 and state.slots.size() == 1 and state.passive_levels.is_empty(), "new run resets all run-only RPG state")

	scene.set_combat_enabled(false)
	scene.queue_free()
	a.queue_free()
	b.queue_free()
	await process_frame
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)
