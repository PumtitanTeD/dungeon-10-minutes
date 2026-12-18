class_name M3RunState
extends Node

signal changed
signal level_choices_ready
signal loadout_changed
signal card_choices_ready
## v0.8.1: levels gained by one EXP award (the controller freezes the world in combat).
signal leveled_up(count: int)

const MAX_SLOTS := 6
const MAX_WEAPON_LEVEL := 5
## Rarity ids in order. Display names come from rarity_name() (keys rarity.0 .. rarity.6).
const RARITIES := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine"]
const PASSIVES := ["damage", "attack_speed", "max_hp", "move_speed", "critical_chance"]
## Level-up cards unlocked from the meta shop.
const UNLOCKABLE_PASSIVES := ["regen", "gold_rush", "armor"]
const BASE_WEAPON_TYPES := ["sword", "bow", "staff", "whip"]
## v0.8.2b: rooms after which the path screen offers the shop.
const ROOM_SHOP_TYPES := ["combat", "challenge", "elite", "treasure"]

@export var definitions: Array[WeaponDefinition] = []
@export var rarity_weights := PackedInt32Array([55, 25, 11, 5, 2, 1, 1])
@export var enemy_exp := 8
@export var enemy_gold := 5
@export var healing_drop_chance := 0.14
@export var treasure_gold := 18
## Level-up passive caps. A maxed passive is never offered.
@export var passive_caps := {"damage": 5, "attack_speed": 5, "max_hp": 5, "move_speed": 3, "critical_chance": 14, "regen": 3, "gold_rush": 3, "armor": 5}
## Gold granted when a card choice has nothing left to offer.
@export var empty_choice_gold := 20
@export var shop_weapon_pool := PackedStringArray(["bow", "staff", "whip"])
@export var treasure_weapon_pool := PackedStringArray(["sword", "bow", "staff", "whip"])

var level := 1
var exp := 0
var pending_levels := 0
var gold := 0
## v0.8.2 kill reward remainders (EXP and gold per enemy are fractions).
var _kill_exp_rest := 0.0
var _kill_gold_rest := 0.0
var slots: Array[Dictionary] = []
var passive_levels: Dictionary = {}
var choices: Array[String] = []
var shop_offers: Array[Dictionary] = []
var treasure_claimed := false
var treasure_bonus := 0
var pending_treasure: Dictionary = {}
## Weapon type -> level 1..5. Levels stay for the run even if the weapon leaves the slots.
var weapon_levels: Dictionary = {}
## Pending "choose 1 of N" cards: {"kind": "upgrade"|"passive", "type": String, "level": int}.
var card_choices: Array[Dictionary] = []
var card_picks := 0
var _card_fill_passives := true
var _card_count := 3
## Run-wide modifiers from the hero trait and meta shop: damage, range, damage_reduction, regen, max_hp_pct.
var mods: Dictionary = {}
var config: RunConfig = GameData.run_config()
var unlocked_passives: Array[String] = []
## Coins earned this run; banked to MetaProgress at run end (kept on death).
var coins_earned := 0
var second_wind_left := 0
var path_rerolls_left := 0
## Weapon waiting to be placed: {"type", "rarity", "source"}.
var pending_reward: Dictionary = {}
## v0.8.2 item rewards are pick 1 of N (loot.item_choices): the offered items; pending_reward
## is the selected one (the first until choose_reward picks another).
var reward_choices: Array = []
## Further item picks earned this room (grade S, no-hit boss): [{"choices": [...], "source": id}].
var reward_queue: Array = []
## Treasure chest choices (pick 1 of N); pending_treasure is the selected one.
var treasure_choices: Array = []
## v0.8.2 limited healing: flasks left (heal.*).
var flasks := 0
## v0.8.2 room grades this run: [{"room": number, "type": id, "grade": "S".."D", "score": n}].
var room_grades: Array = []
## Room interaction still to show: "", "chest", "shop", "rest" or "event".
var pending_interaction := ""
var event_id := ""
var last_room_type := ""
var path_choices: Array[Dictionary] = []
var chosen_path: Dictionary = {}
var _path_next_index := -1
var _path_run_time := 0.0
var shop_reroll_count := 0
## v0.8 run mode (Normal unless the controller sets another before reset_run). Kept by reset_run.
var mode: RunModeDefinition = GameData.mode("normal")
## Endless tier: bosses beaten this run.
var bosses_beaten := 0
## v0.8.5 hero XP counters (every mode): rooms completed and bosses killed this run.
var rooms_cleared := 0
var bosses_killed := 0
## v0.8.5 hero level used for this run's bonus (+HP%, +damage%).
var hero_level := 0
## Stash item brought into this run ({} for none). Stored with the run result.
var used_stash_item: Dictionary = {}
## v0.8.2b: 1-based number of the room the hero is in (0 before the first room). Drives the
## Hardcore ramp and blessings; set by the controller (set_room_number).
var current_room := 0
## Messages for rewards that fell back to gold or were not earned (shown in the post-clear
## flow): [{"kind": "challenge_failed" | "empty_cards" | "level_gold" | "timed", ...}].
var notices: Array[Dictionary] = []
## Room number of the last Event room picked (path.event_cooldown_rooms).
var event_room := -1000
## Shrine blessing: {"id": damage | move_speed | attack_speed, "from": room, "until": room}.
var blessing: Dictionary = {}
## Shrine room cleared, blessing still to pick.
var shrine_pending := false
## Room in which the in-run shop was opened (it opens once per room; the stock is rolled then).
var shop_room := -1
## Cursed twist: flasks cannot be drunk in this room.
var flasks_blocked := false
var _rng := RandomNumberGenerator.new()
var _next_item_id := 1
var _next_offer_id := 1


## v0.8.1: tuning (config/tuning.csv) is applied before the node copies its economy values.
## Tests may still change these node values afterwards.
func _init() -> void:
	Tuning.ensure_loaded()
	enemy_exp = config.enemy_exp
	enemy_gold = config.enemy_gold
	healing_drop_chance = config.healing_drop_chance
	treasure_gold = config.treasure_gold
	empty_choice_gold = config.empty_choice_gold
	rarity_weights = config.rarity_weights.duplicate()
	passive_caps = config.passive_caps.duplicate()


func reset_run(seed_value: int, starting_weapon_type := "sword") -> void:
	_rng.seed = seed_value
	level = 1
	exp = 0
	pending_levels = 0
	gold = 0
	slots.clear()
	passive_levels.clear()
	choices.clear()
	shop_offers.clear()
	treasure_claimed = false
	treasure_bonus = 0
	pending_treasure.clear()
	weapon_levels.clear()
	card_choices.clear()
	card_picks = 0
	mods.clear()
	unlocked_passives.clear()
	coins_earned = 0
	second_wind_left = 0
	path_rerolls_left = 0
	pending_reward.clear()
	reward_choices.clear()
	reward_queue.clear()
	treasure_choices.clear()
	room_grades.clear()
	flasks = GameData.difficulty().heal_flask_count
	_kill_exp_rest = 0.0
	_kill_gold_rest = 0.0
	pending_interaction = ""
	event_id = ""
	last_room_type = ""
	path_choices.clear()
	chosen_path.clear()
	_path_next_index = -1
	shop_reroll_count = 0
	bosses_beaten = 0
	rooms_cleared = 0
	bosses_killed = 0
	hero_level = 0
	used_stash_item = {}
	current_room = 0
	notices.clear()
	event_room = -1000
	blessing = {}
	shrine_pending = false
	shop_room = -1
	flasks_blocked = false
	_path_run_time = 0.0
	_next_item_id = 1
	_next_offer_id = 1
	add_weapon(starting_weapon_type if definition(starting_weapon_type) != null else "sword", 0)
	changed.emit()


func apply_hero(hero: HeroDefinition) -> void:
	if hero == null:
		return
	match hero.trait_id:
		"damage_taken":
			mods["damage_reduction"] = float(mods.get("damage_reduction", 0.0)) + hero.trait_value
		"weapon_range":
			mods["range"] = float(mods.get("range", 0.0)) + hero.trait_value
		"regen":
			mods["regen"] = float(mods.get("regen", 0.0)) + hero.trait_value
			mods["regen_interval"] = hero.trait_interval
	loadout_changed.emit()


## v0.8.5 per-hero level bonus for this run: +hero_hp_per_level max HP and
## +hero_damage_per_level damage per level (adds to the meta and in-run bonuses).
func apply_hero_level(level_number: int) -> void:
	var progress := GameData.progress_config()
	hero_level = clampi(level_number, 0, progress.hero_max_level)
	mods["damage"] = mod("damage") + progress.hero_damage_per_level * hero_level
	mods["max_hp_pct"] = mod("max_hp_pct") + progress.hero_hp_per_level * hero_level
	changed.emit()
	loadout_changed.emit()


## Hero XP this run has earned so far (banked when the run ends).
func hero_xp_earned(victory: bool) -> int:
	return GameData.progress_config().hero_xp_for_run(rooms_cleared, bosses_killed, victory)


## Rooms in this mode's run (Endless has no last room: 0).
func total_rooms() -> int:
	if mode.endless:
		return 0
	if mode.boss_rush:
		return mode.rush_rooms().size()
	return config.total_rooms


## Meta-shop bonuses for this run (levels from MetaProgress). Adds to in-run bonuses.
func apply_meta(levels: Dictionary, cards: Array) -> void:
	mods["damage"] = mod("damage") + config.meta_damage_per_level * int(levels.get("damage", 0))
	mods["max_hp_pct"] = mod("max_hp_pct") + config.meta_max_hp_per_level * int(levels.get("max_hp", 0))
	gold += config.meta_starting_gold_per_level * int(levels.get("starting_gold", 0))
	path_rerolls_left = int(levels.get("path_reroll", 0))
	second_wind_left = int(levels.get("second_wind", 0))
	unlocked_passives.clear()
	for card in cards:
		if String(card) in UNLOCKABLE_PASSIVES and not unlocked_passives.has(String(card)):
			unlocked_passives.append(String(card))
	changed.emit()
	loadout_changed.emit()


func mod(key: String) -> float:
	return float(mods.get(key, 0.0))


func definition(weapon_type: String) -> WeaponDefinition:
	for entry in definitions:
		if entry.weapon_type == weapon_type:
			return entry
	return null


func exp_threshold() -> int:
	return exp_needed(level)


## v0.8.1 EXP curve: Lv1 -> Lv2 needs exp_base; each next level needs exp_growth times the
## one before, rounded at every step: need(L+1) = round(need(L) x growth).
static func exp_needed(for_level: int, base := -1, growth := -1.0) -> int:
	var run_config := GameData.run_config()
	var need := float(run_config.exp_base if base < 0 else base)
	var rate := run_config.exp_growth if growth < 0.0 else growth
	for _step in range(maxi(0, for_level - 1)):
		need = roundf(need * rate)
	return maxi(1, int(need))


func award_exp(amount: int) -> void:
	if amount <= 0:
		return
	exp += amount
	var gained := 0
	while exp >= exp_threshold():
		exp -= exp_threshold()
		level += 1
		pending_levels += 1
		gained += 1
	if gained > 0:
		leveled_up.emit(gained)
	if pending_levels > 0 and choices.is_empty():
		_prepare_choices()
	changed.emit()


# --- Passives -------------------------------------------------------------

func passive_pool() -> Array[String]:
	var pool: Array[String] = []
	pool.assign(PASSIVES)
	pool.append_array(unlocked_passives)
	return pool


func passive_cap(passive_id: String) -> int:
	return int(passive_caps.get(passive_id, 999))


func is_passive_maxed(passive_id: String) -> bool:
	return passive_count(passive_id) >= passive_cap(passive_id)


func available_passives() -> Array[String]:
	var result: Array[String] = []
	for passive_id in passive_pool():
		if not is_passive_maxed(passive_id):
			result.append(passive_id)
	return result


func _prepare_choices() -> void:
	choices.clear()
	while pending_levels > 0:
		var pool := available_passives()
		if pool.is_empty():
			# Nothing left to offer: each pending level becomes Gold instead (shown as a notice).
			gold += empty_choice_gold
			pending_levels -= 1
			_add_notice({"kind": "level_gold", "gold": empty_choice_gold})
			continue
		for _index in range(mini(3, pool.size())):
			choices.append(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))
		level_choices_ready.emit()
		return
	changed.emit()


func choose_passive(passive_id: String) -> bool:
	if pending_levels <= 0 or not choices.has(passive_id) or is_passive_maxed(passive_id):
		return false
	passive_levels[passive_id] = passive_count(passive_id) + 1
	pending_levels -= 1
	choices.clear()
	changed.emit()
	if pending_levels > 0:
		_prepare_choices()
	loadout_changed.emit()
	return true


func passive_count(passive_id: String) -> int:
	return int(passive_levels.get(passive_id, 0))


func add_passive(passive_id: String) -> bool:
	if is_passive_maxed(passive_id):
		return false
	passive_levels[passive_id] = passive_count(passive_id) + 1
	loadout_changed.emit()
	changed.emit()
	return true


# --- Weapons and slots ----------------------------------------------------

func is_fused(item: Dictionary) -> bool:
	return bool(item.get("fused", false))


func has_weapon(weapon_type: String) -> bool:
	for item in slots:
		if item.type == weapon_type:
			return true
	return false


func set_main_slot(index: int) -> bool:
	if index <= 0 or index >= slots.size():
		return false
	var item := slots[index]
	slots[index] = slots[0]
	slots[0] = item
	changed.emit()
	loadout_changed.emit()
	return true


func add_weapon(weapon_type: String, rarity: int, replacement_index := -1) -> bool:
	if definition(weapon_type) == null or rarity < 0 or rarity >= RARITIES.size():
		return false
	if slots.size() >= MAX_SLOTS and (replacement_index < 0 or replacement_index >= slots.size()):
		return false
	if slots.size() < MAX_SLOTS and replacement_index != -1:
		return false
	var item := {"id": _next_item_id, "type": weapon_type, "rarity": rarity}
	_next_item_id += 1
	if not weapon_levels.has(weapon_type):
		weapon_levels[weapon_type] = 1
	if slots.size() < MAX_SLOTS:
		slots.append(item)
	else:
		slots[replacement_index] = item
	changed.emit()
	loadout_changed.emit()
	return true


## Brings a stash item into the run at Lv1, in the slot next to the starting weapon.
## item: {"type", "rarity", "fused"} (MetaProgress stash entry). Level never carries over.
func add_stash_weapon(item: Dictionary) -> bool:
	if item.is_empty() or slots.size() >= MAX_SLOTS:
		return false
	var weapon_type := String(item.get("type", ""))
	var rarity := int(item.get("rarity", -1))
	var fused := bool(item.get("fused", false))
	if rarity < 0 or rarity >= RARITIES.size():
		return false
	if fused and GameData.recipe(weapon_type) == null:
		return false
	if not fused and definition(weapon_type) == null:
		return false
	var entry := {"id": _next_item_id, "type": weapon_type, "rarity": rarity}
	if fused:
		entry["fused"] = true
	elif not weapon_levels.has(weapon_type):
		weapon_levels[weapon_type] = 1
	_next_item_id += 1
	slots.insert(mini(1, slots.size()), entry)
	used_stash_item = {"type": weapon_type, "rarity": rarity, "fused": fused}
	changed.emit()
	loadout_changed.emit()
	return true


## Translated item name (data stores keys).
func item_name(item: Dictionary) -> String:
	if is_fused(item):
		var recipe := GameData.recipe(String(item.type))
		return Loc.t(recipe.display_name) if recipe != null else String(item.type).capitalize()
	return weapon_name(String(item.type))


## Translated name of a base weapon type.
func weapon_name(weapon_type: String) -> String:
	var item_def := definition(weapon_type)
	return Loc.t(item_def.display_name) if item_def != null else weapon_type.capitalize()


## Translated rarity name.
func rarity_name(rarity: int) -> String:
	return Loc.t("rarity.%d" % clampi(rarity, 0, RARITIES.size() - 1))


func item_damage(item: Dictionary) -> float:
	var base := 0.0
	var upgrade := 0.0
	if is_fused(item):
		var recipe := GameData.recipe(String(item.type))
		base = recipe.base_damage if recipe != null else 0.0
	else:
		var item_def := definition(String(item.type))
		base = item_def.base_damage if item_def != null else 0.0
		upgrade = weapon_bonus(String(item.type), "damage")
	# In-run Damage passive (+12%) and meta Damage (+4%/level) add together.
	# Mode multiplier (Hardcore x0.8, ramped in rooms 1-3) applies to every weapon, before
	# other bonuses; a Shrine blessing multiplies on top.
	return base * player_damage_mult() * rarity_damage_mult(int(item.rarity)) * (1.0 + upgrade) * (1.0 + config.passive_damage * passive_count("damage") + mod("damage")) * blessing_mult("damage")


## Mode player damage multiplier in the current room (Hardcore ramp in rooms 1-3).
func player_damage_mult() -> float:
	return mode.ramped(mode.player_damage_mult, maxi(1, current_room))


## Weapon damage multiplier of a rarity (RunConfig.rarity_damage_mults).
func rarity_damage_mult(rarity: int) -> float:
	var mults := config.rarity_damage_mults
	if mults.is_empty():
		return 1.0
	return float(mults[clampi(rarity, 0, mults.size() - 1)])


func item_attack_rate(item: Dictionary) -> float:
	var base := 0.0
	var upgrade := 0.0
	if is_fused(item):
		var recipe := GameData.recipe(String(item.type))
		base = recipe.attacks_per_second if recipe != null else 1.0
	else:
		var item_def := definition(String(item.type))
		base = item_def.attacks_per_second if item_def != null else 1.0
		upgrade = weapon_bonus(String(item.type), "attack_speed")
	return base * (1.0 + config.passive_attack_speed * passive_count("attack_speed")) * (1.0 + upgrade) * blessing_mult("attack_speed")


func item_range(item: Dictionary) -> float:
	var base := 0.0
	var upgrade := 0.0
	if is_fused(item):
		var recipe := GameData.recipe(String(item.type))
		base = recipe.attack_range if recipe != null else 0.0
	else:
		var item_def := definition(String(item.type))
		base = item_def.attack_range if item_def != null else 0.0
		upgrade = weapon_bonus(String(item.type), "reach")
	return base * (1.0 + upgrade) * (1.0 + mod("range"))


# --- Weapon levels and upgrade cards --------------------------------------

func weapon_level(weapon_type: String) -> int:
	return int(weapon_levels.get(weapon_type, 0))


## Sum of every unlocked card bonus of one stat for a weapon type (bonuses add).
func weapon_bonus(weapon_type: String, stat: String) -> float:
	var total := 0.0
	var current := weapon_level(weapon_type)
	for card in GameData.UPGRADE_CARDS:
		if card.weapon_type == weapon_type and card.stat == stat and card.level <= current:
			total += card.amount
	return total


func weapon_param(weapon_type: String, stat: String, key: String, default_value: Variant) -> Variant:
	var current := weapon_level(weapon_type)
	for card in GameData.UPGRADE_CARDS:
		if card.weapon_type == weapon_type and card.stat == stat and card.level <= current and card.params.has(key):
			return card.params[key]
	return default_value


## Held, non-fused weapon types below Lv5, in slot order.
func upgradeable_types() -> Array[String]:
	var result: Array[String] = []
	for item in slots:
		var weapon_type := String(item.type)
		if is_fused(item) or result.has(weapon_type) or weapon_type not in BASE_WEAPON_TYPES:
			continue
		if weapon_level(weapon_type) < MAX_WEAPON_LEVEL:
			result.append(weapon_type)
	return result


func next_upgrade_card(weapon_type: String) -> UpgradeCard:
	return GameData.upgrade_card(weapon_type, weapon_level(weapon_type) + 1)


func apply_upgrade(weapon_type: String) -> bool:
	if not upgradeable_types().has(weapon_type):
		return false
	weapon_levels[weapon_type] = weapon_level(weapon_type) + 1
	changed.emit()
	loadout_changed.emit()
	return true


## Offer up to `count` cards: next-level upgrades first, then general passives if allowed.
## Returns false (and grants Gold) when nothing can be offered.
func prepare_card_choices(count := 3, picks := 1, fill_with_passives := true) -> bool:
	_card_count = count
	_card_fill_passives = fill_with_passives
	card_picks = picks
	return _build_card_choices()


func _build_card_choices() -> bool:
	card_choices.clear()
	var types := upgradeable_types()
	while not types.is_empty() and card_choices.size() < _card_count:
		var weapon_type: String = types.pop_at(_rng.randi_range(0, types.size() - 1))
		card_choices.append({"kind": "upgrade", "type": weapon_type, "level": weapon_level(weapon_type) + 1})
	if _card_fill_passives:
		var passives := available_passives()
		while not passives.is_empty() and card_choices.size() < _card_count:
			card_choices.append({"kind": "passive", "type": passives.pop_at(_rng.randi_range(0, passives.size() - 1)), "level": 0})
	if card_choices.is_empty():
		card_picks = 0
		gold += empty_choice_gold
		# v0.8.2b (A1): never an empty screen; the gold is shown as a notice.
		_add_notice({"kind": "empty_cards", "gold": empty_choice_gold})
		changed.emit()
		return false
	card_choices_ready.emit()
	changed.emit()
	return true


func choose_card(index: int) -> bool:
	if card_picks <= 0 or index < 0 or index >= card_choices.size():
		return false
	var card: Dictionary = card_choices[index]
	var applied := false
	if card.kind == "upgrade":
		applied = apply_upgrade(String(card.type))
	elif card.kind == "passive":
		applied = add_passive(String(card.type))
	if not applied:
		return false
	card_picks -= 1
	card_choices.clear()
	if card_picks > 0:
		_build_card_choices()
	changed.emit()
	return true


func clear_card_choices() -> void:
	card_choices.clear()
	card_picks = 0


# --- New fusion -------------------------------------------------------------

func recipe_slots(weapon_type: String) -> Array[int]:
	var result: Array[int] = []
	for index in range(slots.size()):
		if String(slots[index].type) == weapon_type and not is_fused(slots[index]):
			result.append(index)
	return result


func recipe_ready(recipe: FusionRecipe) -> bool:
	if recipe == null or recipe.ingredient_a == recipe.ingredient_b:
		return false
	return weapon_level(recipe.ingredient_a) >= MAX_WEAPON_LEVEL and weapon_level(recipe.ingredient_b) >= MAX_WEAPON_LEVEL \
		and not recipe_slots(recipe.ingredient_a).is_empty() and not recipe_slots(recipe.ingredient_b).is_empty()


## Consumes one slot of each ingredient. Pass -1 only when exactly one copy is held.
func fuse_recipe(recipe_id: String, slot_a := -1, slot_b := -1) -> bool:
	var recipe := GameData.recipe(recipe_id)
	if not recipe_ready(recipe):
		return false
	var a_slots := recipe_slots(recipe.ingredient_a)
	var b_slots := recipe_slots(recipe.ingredient_b)
	if slot_a == -1 and a_slots.size() == 1:
		slot_a = a_slots[0]
	if slot_b == -1 and b_slots.size() == 1:
		slot_b = b_slots[0]
	if not a_slots.has(slot_a) or not b_slots.has(slot_b):
		return false
	var rarity := mini(int(slots[slot_a].rarity), int(slots[slot_b].rarity))
	var fused := {"id": _next_item_id, "type": recipe.id, "rarity": rarity, "fused": true}
	_next_item_id += 1
	slots[mini(slot_a, slot_b)] = fused
	slots.remove_at(maxi(slot_a, slot_b))
	changed.emit()
	loadout_changed.emit()
	return true


# --- Rolls, rewards, shop and treasure --------------------------------------

func roll_rarity() -> int:
	return roll_rarity_with(rarity_weights)


func roll_rarity_with(weights: PackedInt32Array) -> int:
	if mode.shifts_rarity():
		return _roll_shifted(mode.shift_weights(weights))
	var total := 0
	for weight in weights:
		total += maxi(0, weight)
	if total <= 0:
		return 0
	var ticket := _rng.randi_range(1, total)
	for index in range(mini(weights.size(), RARITIES.size())):
		ticket -= maxi(0, weights[index])
		if ticket <= 0:
			return index
	return 0


## Hardcore: rarity weights shifted down (RunModeDefinition.shift_weights).
func _roll_shifted(weights: PackedFloat32Array) -> int:
	var total := 0.0
	for weight in weights:
		total += maxf(0.0, weight)
	if total <= 0.0:
		return 0
	var ticket := _rng.randf() * total
	for index in range(mini(weights.size(), RARITIES.size())):
		ticket -= maxf(0.0, weights[index])
		if ticket < 0.0:
			return index
	return mini(weights.size(), RARITIES.size()) - 1


func roll_healing_drop() -> bool:
	return _rng.randf() < healing_drop_chance


func roll_chance(chance: float) -> bool:
	return _rng.randf() < clampf(chance, 0.0, 1.0)


func roll_critical() -> bool:
	return roll_chance(minf(config.crit_max_chance, config.crit_base_chance + config.passive_crit_chance * passive_count("critical_chance")))


func _available_types(pool: PackedStringArray) -> Array[String]:
	var result: Array[String] = []
	for weapon_type in pool:
		if definition(weapon_type) != null:
			result.append(weapon_type)
	return result


## All gold earned in a run goes through here (Gold rush passive: +15% per pick).
func earn_gold(amount: int) -> int:
	if amount <= 0:
		return 0
	var value := int(round(float(amount) * (1.0 + config.passive_gold_rush * passive_count("gold_rush"))))
	gold += value
	changed.emit()
	return value


## v0.8.2: more enemies per room, so EXP and gold per enemy are divided by the room's count
## multiplier (`div`; v0.8.2b: x2.5 combat rooms, x4 elite rooms; spawn.reward_div when the
## room has none). The fractions carry over between kills, so a room gives the same total.
## exp_mult: Darkness twist (+50% EXP).
func reward_kill(div := -1.0, exp_mult := 1.0) -> void:
	if div <= 0.0:
		div = GameData.difficulty().spawn_reward_div
	div = maxf(1.0, div)
	_kill_exp_rest += float(enemy_exp) * maxf(0.0, exp_mult) / div
	_kill_gold_rest += float(enemy_gold) * (1.0 + config.passive_gold_rush * passive_count("gold_rush")) / div
	var exp_now := floori(_kill_exp_rest + 0.0001)
	var gold_now := floori(_kill_gold_rest + 0.0001)
	_kill_exp_rest -= exp_now
	_kill_gold_rest -= gold_now
	if gold_now > 0:
		gold += gold_now
	if exp_now > 0:
		award_exp(exp_now)
	changed.emit()


func roll_min_rarity(min_rarity: int) -> int:
	var weights := rarity_weights.duplicate()
	for index in range(mini(min_rarity, weights.size())):
		weights[index] = 0
	return roll_rarity_with(weights)


func _roll_weapon_type() -> String:
	var pool := _available_types(treasure_weapon_pool)
	return pool[_rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else "sword"


## Room-clear gold/coins from data and the room's reward. Challenge uses `success`.
func complete_room(room: Dictionary, success := true) -> Dictionary:
	var room_id := String(room.get("type", "combat"))
	var definition := GameData.room_type(room_id)
	var result := {"type": room_id, "success": success, "gold": 0, "coins": 0}
	if definition == null:
		return result
	var twist := String(room.get("twist", ""))
	var feedback := GameData.feedback()
	var base_gold := definition.gold if success else definition.fail_gold
	var gold_mult := 1.0
	if twist == "swarm":
		gold_mult = feedback.swarm_gold_mult
	elif twist == "timed" and bool(room.get("timed_cleared", false)):
		gold_mult = feedback.timed_gold_mult
	result.gold = earn_gold(roundi(base_gold * gold_mult))
	result.coins = definition.coins if success else definition.fail_coins
	rooms_cleared += 1
	if room_id in DungeonGenerator.BOSS_ROOM_TYPES:
		bosses_killed += 1
	if mode.boss_rush:
		# Boss Rush: a fixed number of coins per boss beaten (the clear bonus comes at the end).
		result.coins = mode.rush_coins_per_boss if room_id in DungeonGenerator.BOSS_ROOM_TYPES else 0
	coins_earned += int(result.coins)
	last_room_type = room_id
	if twist != "":
		result["twist"] = twist
	if twist == "timed":
		_add_notice({"kind": "timed", "success": bool(room.get("timed_cleared", false)), "gold": int(result.gold), "mult": feedback.timed_gold_mult})
	if not success and room_id == DungeonGenerator.ROOM_CHALLENGE:
		# v0.8.2b (A1): a failed challenge gives fail_gold and says so clearly.
		_add_notice({"kind": "challenge_failed", "gold": int(result.gold), "condition": String(room.get("challenge_condition", ""))})
	var reward_kind := definition.reward_kind
	if mode.boss_rush and room_id in DungeonGenerator.BOSS_ROOM_TYPES:
		# Boss Rush: the pick between bosses (heal, upgrade card or weapon) replaces the boss
		# weapon. After the last boss the run ends, so nothing is offered.
		reward_kind = "rush" if current_room < total_rooms() else ""
	if twist == "cursed" and reward_kind == "upgrade":
		# Cursed: a weapon pick 1 of 3 replaces the usual upgrade.
		reward_kind = "cursed_weapon"
	match reward_kind:
		"cursed_weapon":
			set_reward_choices(roll_item_choices(PackedInt32Array(), -1), "cursed")
		"upgrade":
			var weapon_type := String(room.get("reward_weapon", ""))
			if not upgradeable_types().has(weapon_type):
				var types := upgradeable_types()
				weapon_type = types[0] if not types.is_empty() else ""
			if weapon_type != "" and apply_upgrade(weapon_type):
				result.upgrade = weapon_type
			else:
				result.gold = int(result.gold) + earn_gold(config.empty_reward_gold)
		"weapon":
			set_reward_choices(roll_item_choices(config.elite_rarity_weights, -1), room_id)
		"choose_upgrades":
			if success:
				prepare_card_choices(config.cards_per_set, 2, false)
		"chest":
			treasure_claimed = false
			pending_treasure.clear()
			pending_interaction = "chest"
		"shop":
			open_shop()
			pending_interaction = "shop"
		"rest":
			pending_interaction = "rest"
			add_flasks(GameData.difficulty().heal_rest_flasks)
		"event":
			event_id = String(GameData.EVENT_IDS[_rng.randi_range(0, GameData.EVENT_IDS.size() - 1)])
			pending_interaction = "event"
		"boss_weapon":
			set_reward_choices(roll_item_choices(PackedInt32Array(), config.boss_weapon_min_rarity), room_id)
		"rush":
			pending_interaction = "rush"
	if twist == "escort":
		# Elite Escort: a guaranteed weapon pick 1 of 3 on top of the usual reward.
		set_reward_choices(roll_item_choices(PackedInt32Array(), -1), "escort")
	elif twist == "shrine":
		shrine_pending = true
	changed.emit()
	return result


# --- v0.8.2b notices, blessings, room number ---------------------------------------------

func _add_notice(entry: Dictionary) -> void:
	notices.append(entry)


func next_notice() -> Dictionary:
	return notices.pop_front() if not notices.is_empty() else {}


## Moves to a room (1-based). Rebuilds the weapons when the Hardcore ramp or a blessing changes
## what they do in the new room; clears per-room flags.
func set_room_number(number: int) -> void:
	var before := _room_signature()
	current_room = number
	flasks_blocked = false
	if _room_signature() != before:
		loadout_changed.emit()
	changed.emit()


func _room_signature() -> String:
	return "%.4f|%s" % [player_damage_mult(), active_blessing()]


## Blessing id active in this room ("" for none).
func active_blessing() -> String:
	if blessing.is_empty():
		return ""
	if current_room > int(blessing.get("from", 0)) and current_room <= int(blessing.get("until", 0)):
		return String(blessing.get("id", ""))
	return ""


## Rooms the blessing still covers, counting this one (0 when none).
func blessing_rooms_left() -> int:
	if active_blessing() == "":
		return 0
	return int(blessing.until) - current_room + 1


func blessing_mult(stat: String) -> float:
	return 1.0 + GameData.feedback().shrine_bonus if active_blessing() == stat else 1.0


## Shrine: picks a blessing for the next twist.shrine.rooms rooms.
func choose_blessing(blessing_id: String) -> bool:
	if not shrine_pending or blessing_id not in FeedbackConfig.BLESSINGS:
		return false
	shrine_pending = false
	blessing = {"id": blessing_id, "from": current_room, "until": current_room + GameData.feedback().shrine_rooms}
	changed.emit()
	return true


## Places the pending reward weapon. Full inventory returns needs_replacement.
func claim_reward(replacement_index := -1) -> Dictionary:
	if pending_reward.is_empty():
		return {}
	var reward := pending_reward.duplicate()
	if not add_weapon(String(reward.type), int(reward.rarity), replacement_index):
		reward["needs_replacement"] = true
		return reward
	pending_reward.clear()
	reward_choices.clear()
	_next_queued_reward()
	changed.emit()
	return reward


func discard_reward() -> void:
	pending_reward.clear()
	reward_choices.clear()
	_next_queued_reward()
	changed.emit()


# --- v0.8.2 item picks, flasks, grades --------------------------------------------------

## `count` different items (different weapon types while the pool allows). Rarity from
## `weights` (empty = normal weights), never below `min_rarity` (-1 = no floor).
func roll_item_choices(weights: PackedInt32Array, min_rarity := -1, count := -1) -> Array:
	var total := count if count > 0 else GameData.difficulty().loot_item_choices
	var pool := _available_types(treasure_weapon_pool)
	var result: Array = []
	for _index in range(total):
		if pool.is_empty():
			pool = _available_types(treasure_weapon_pool)
		var weapon_type: String = pool.pop_at(_rng.randi_range(0, pool.size() - 1)) if not pool.is_empty() else "sword"
		var rarity := 0
		if min_rarity >= 0:
			rarity = roll_min_rarity(min_rarity)
		elif not weights.is_empty():
			rarity = roll_rarity_with(weights)
		else:
			rarity = roll_rarity()
		result.append({"type": weapon_type, "rarity": rarity})
	return result


## Offers `choices` (pick 1); the first is selected until choose_reward picks another. If a
## pick is already waiting, this one is queued.
func set_reward_choices(choices: Array, source: String) -> void:
	if choices.is_empty():
		return
	if not pending_reward.is_empty():
		reward_queue.append({"choices": choices, "source": source})
		return
	reward_choices.clear()
	for choice in choices:
		var item: Dictionary = choice.duplicate()
		item["source"] = source
		reward_choices.append(item)
	pending_reward = reward_choices[0].duplicate()
	changed.emit()


func choose_reward(index: int) -> bool:
	if index < 0 or index >= reward_choices.size():
		return false
	pending_reward = reward_choices[index].duplicate()
	changed.emit()
	return true


func _next_queued_reward() -> void:
	if not pending_reward.is_empty() or reward_queue.is_empty():
		return
	var next: Dictionary = reward_queue.pop_front()
	set_reward_choices(next.choices, String(next.source))


## Treasure: pick 1 of N. choose_treasure selects; claim_treasure takes the selection.
func roll_treasure_choices() -> Array:
	if treasure_choices.is_empty():
		treasure_choices = roll_item_choices(PackedInt32Array(), -1)
	return treasure_choices


func choose_treasure(index: int) -> bool:
	roll_treasure_choices()
	if index < 0 or index >= treasure_choices.size():
		return false
	pending_treasure = treasure_choices[index].duplicate()
	return true


func add_flasks(amount: int) -> void:
	flasks = clampi(flasks + amount, 0, GameData.difficulty().heal_flask_max)
	changed.emit()


## Drinks a flask: heals heal.flask_amount of max HP. False when none are left or HP is full.
func drink_flask(player: CharacterBody2D) -> bool:
	if flasks_blocked or flasks <= 0 or player == null or player.health.current_health >= player.health.max_health:
		return false
	flasks -= 1
	player.health.heal(player.health.max_health * GameData.difficulty().heal_flask_amount)
	changed.emit()
	return true


## Room grade score: 100 - hits x penalty - %HP lost x penalty + speed bonus (full under par,
## 0 at grade.speed_zero x par). Clamped to 0..120.
static func grade_score(hits: int, hp_lost_fraction: float, room_time: float, par: float) -> float:
	var difficulty := GameData.difficulty()
	var score := 100.0 - hits * difficulty.grade_hit_penalty - maxf(0.0, hp_lost_fraction) * 100.0 * difficulty.grade_hp_penalty
	var zero := par * maxf(1.0001, difficulty.grade_speed_zero)
	var speed := 1.0 if room_time <= par else clampf((zero - room_time) / (zero - par), 0.0, 1.0)
	return clampf(score + speed * difficulty.grade_speed_bonus, 0.0, 120.0)


static func grade_letter(score: float) -> String:
	var difficulty := GameData.difficulty()
	if score >= difficulty.grade_s:
		return "S"
	if score >= difficulty.grade_a:
		return "A"
	if score >= difficulty.grade_b:
		return "B"
	if score >= difficulty.grade_c:
		return "C"
	return "D"


const GRADE_POINTS := {"S": 4.0, "A": 3.0, "B": 2.0, "C": 1.0, "D": 0.0}


## Records a room grade and grants its reward: S = item pick, A = room gold again (x2 total).
## A boss killed with no hits also grants an Epic+ item pick. Returns the entry.
func record_grade(room_number: int, room_type: String, score: float, room_gold: int, boss_no_hit: bool) -> Dictionary:
	var letter := grade_letter(score)
	var entry := {"room": room_number, "type": room_type, "grade": letter, "score": roundi(score), "reward": ""}
	var difficulty := GameData.difficulty()
	match letter:
		"S":
			set_reward_choices(roll_item_choices(PackedInt32Array(), -1), "grade_s")
			entry.reward = "item"
		"A":
			var extra := roundi(room_gold * (difficulty.grade_a_gold_mult - 1.0))
			if extra > 0:
				gold += extra
				entry.reward = "gold"
				entry["gold"] = extra
	if boss_no_hit:
		set_reward_choices(roll_item_choices(PackedInt32Array(), difficulty.grade_no_hit_min_rarity), "no_hit_boss")
		entry["no_hit_boss"] = true
	room_grades.append(entry)
	changed.emit()
	return entry


## Run grade: the average of the room grades (S=4 .. D=0), rounded to the nearest letter.
func run_grade() -> String:
	if room_grades.is_empty():
		return ""
	var total := 0.0
	for entry in room_grades:
		total += float(GRADE_POINTS.get(String(entry.grade), 0.0))
	var average := total / room_grades.size()
	for letter in ["S", "A", "B", "C"]:
		if average >= float(GRADE_POINTS[letter]) - 0.5:
			return letter
	return "D"


func finish_interaction() -> void:
	pending_interaction = ""
	changed.emit()


# --- Path cards ----------------------------------------------------------------

func _room_allowed(room_id: String, room_number: int) -> bool:
	if room_id == DungeonGenerator.ROOM_SHOP and last_room_type == DungeonGenerator.ROOM_SHOP:
		return false
	if room_id == DungeonGenerator.ROOM_REST and room_number < config.rest_min_room:
		return false
	if room_id == DungeonGenerator.ROOM_ELITE and config.elite_banned_rooms.has(room_number):
		return false
	# v0.8.2b: after an Event room, no Event card for path.event_cooldown_rooms rooms.
	if room_id == DungeonGenerator.ROOM_EVENT and room_number <= event_room + GameData.feedback().event_cooldown_rooms:
		return false
	return true


func _path_card(room_id: String) -> Dictionary:
	var definition := GameData.room_type(room_id)
	var card := {"type": room_id, "mystery": false, "skulls": definition.skulls if definition != null else 0, "base_skulls": definition.skulls if definition != null else 0, "twist": "", "reward_kind": definition.reward_kind if definition != null else "", "weapon_type": ""}
	if card.reward_kind == "upgrade":
		var types := upgradeable_types()
		if not types.is_empty():
			card.weapon_type = types[_rng.randi_range(0, types.size() - 1)]
	return card


## Boss room type for a 1-based room number in this mode, or "".
## Normal/Hardcore: rooms 6 and 12. Endless: every 10th room (Mini, Final, Mini, ...).
## Boss Rush: every room (4 Minis, then 4 Finals).
func boss_room_type(room_number: int) -> String:
	if mode.endless:
		return mode.endless_boss_type(room_number)
	if mode.boss_rush:
		return mode.rush_boss_type(room_number)
	if room_number == config.mini_boss_room:
		return DungeonGenerator.ROOM_MINI_BOSS
	if room_number == config.final_boss_room:
		return DungeonGenerator.ROOM_FINAL_BOSS
	return ""


## Endless tier (bosses beaten). Always 0 outside Endless.
func tier() -> int:
	return bosses_beaten if mode.endless else 0


## Builds the cards for room `next_index` (0-based). Boss slots get one fixed card.
## run_time: the run clock (the Heart Clock stage adds skulls; -1 keeps the last one).
func make_path_choices(next_index: int, run_time := -1.0) -> void:
	path_choices.clear()
	chosen_path.clear()
	_path_next_index = next_index
	if run_time >= 0.0:
		_path_run_time = run_time
	var room_number := next_index + 1
	if not mode.endless and room_number > total_rooms():
		return
	var boss := boss_room_type(room_number)
	if boss != "":
		path_choices.append(_path_card(boss))
		_finish_path_cards(room_number)
		return
	var pool: Array[RoomTypeDefinition] = []
	for definition in GameData.ROOM_TYPES:
		if definition.weight > 0 and _room_allowed(definition.id, room_number):
			pool.append(definition)
	while not pool.is_empty() and path_choices.size() < config.cards_per_set:
		var total := 0
		for definition in pool:
			total += definition.weight
		var ticket := _rng.randi_range(1, total)
		for pool_index in range(pool.size()):
			ticket -= pool[pool_index].weight
			if ticket <= 0:
				path_choices.append(_path_card(pool[pool_index].id))
				pool.remove_at(pool_index)
				break
	_roll_twists(room_number)
	var mystery_count := 0
	if mystery_count < config.max_mystery_per_set and not path_choices.is_empty() and _rng.randf() < config.mystery_chance:
		path_choices[_rng.randi_range(0, path_choices.size() - 1)].mystery = true
	_finish_path_cards(room_number)
	changed.emit()


## v0.8.2b Room Twists: from twist.min_room, each combat card has twist.chance to carry one;
## at most twist.max_per_choice per choice.
func _roll_twists(target_room: int) -> void:
	var feedback := GameData.feedback()
	if target_room < feedback.twist_min_room:
		return
	var twisted := 0
	for card in path_choices:
		if String(card.type) != DungeonGenerator.ROOM_COMBAT or twisted >= feedback.twist_max_per_choice:
			continue
		if _rng.randf() >= feedback.twist_chance:
			continue
		var twist_id := RoomTwists.roll(_rng)
		if twist_id == "":
			continue
		card.twist = twist_id
		twisted += 1


## Skulls on every card: base + twist + Hardcore (after the ramp) + Heart Clock stage, max 5.
func _finish_path_cards(target_room: int) -> void:
	for card in path_choices:
		card.skulls = card_skulls(int(card.get("base_skulls", card.get("skulls", 0))), String(card.get("twist", "")), target_room, _path_run_time)


func card_skulls(base: int, twist_id: String, target_room: int, run_time: float) -> int:
	var feedback := GameData.feedback()
	var total := base
	if twist_id != "":
		total += feedback.twist_skull_count(twist_id)
	if mode.ramp_first_rooms and target_room > feedback.hardcore_ramp.size():
		total += feedback.skulls_hardcore_add
	if feedback.skulls_clock_stages > 0:
		total += GameData.difficulty().heart_stage(run_time) / feedback.skulls_clock_stages
	return clampi(total, 0, feedback.skulls_max)


func is_boss_choice() -> bool:
	return path_choices.size() == 1 and String(path_choices[0].type) in DungeonGenerator.BOSS_ROOM_TYPES


func choose_path(index: int) -> bool:
	if index < 0 or index >= path_choices.size():
		return false
	chosen_path = path_choices[index].duplicate()
	if String(chosen_path.type) == DungeonGenerator.ROOM_EVENT:
		event_room = _path_next_index + 1
	changed.emit()
	return true


func reroll_path() -> bool:
	if path_rerolls_left <= 0 or path_choices.is_empty() or is_boss_choice() or not chosen_path.is_empty():
		return false
	path_rerolls_left -= 1
	make_path_choices(_path_next_index)
	return true


# --- Shop room -------------------------------------------------------------------

## v0.8.2: shop prices x loot.shop_price_mult.
func shop_price(base: int) -> int:
	return roundi(base * GameData.difficulty().loot_shop_price_mult)


func open_shop() -> void:
	shop_offers.clear()
	shop_reroll_count = 0
	_make_shop_offers()
	changed.emit()


## v0.8.2b in-run shop (path screen): opens once per room; the stock is rolled when it first
## opens in a room (so it changes only in a new room). No reroll, no selling.
func can_open_room_shop(room_type: String) -> bool:
	return room_type in ROOM_SHOP_TYPES and shop_room != current_room


func open_room_shop(room_type: String) -> bool:
	if not can_open_room_shop(room_type):
		return false
	shop_room = current_room
	open_shop()
	return true


## The flask is on sale only while the hero holds fewer than heal.flask_max.
func flask_on_sale() -> bool:
	return flasks < GameData.difficulty().heal_flask_max


func shop_reroll_cost() -> int:
	return config.shop_reroll_price + config.shop_reroll_step * shop_reroll_count


## Replaces every unsold offer; sold offers stay sold.
func reroll_shop() -> bool:
	var cost := shop_reroll_cost()
	if gold < cost:
		return false
	gold -= cost
	shop_reroll_count += 1
	var kept: Array[Dictionary] = []
	for offer in shop_offers:
		if offer.sold:
			kept.append(offer)
	shop_offers = kept
	_make_shop_offers()
	changed.emit()
	return true


# --- Rest and events ---------------------------------------------------------------

func rest_heal(player: CharacterBody2D) -> bool:
	if pending_interaction != "rest":
		return false
	player.health.heal(player.health.max_health * config.rest_heal_fraction)
	finish_interaction()
	return true


## v0.8.5 Boss Rush pick between bosses (pending_interaction "rush"): heal, one upgrade card
## (pick 1 of 3; Gold when nothing can be upgraded) or one weapon (pick 1 of 3, boss rarity).
func rush_heal(player: CharacterBody2D) -> bool:
	if pending_interaction != "rush":
		return false
	player.health.heal(player.health.max_health * mode.rush_heal_fraction)
	finish_interaction()
	return true


func rush_upgrade() -> bool:
	if pending_interaction != "rush":
		return false
	finish_interaction()
	# Same as the Rest room: nothing to upgrade gives Gold with a notice.
	prepare_card_choices(config.cards_per_set, 1, false)
	return true


func rush_weapon() -> bool:
	if pending_interaction != "rush":
		return false
	finish_interaction()
	set_reward_choices(roll_item_choices(PackedInt32Array(), config.boss_weapon_min_rarity), "boss_rush")
	return true


## Boss Rush victory: the bonus for beating every boss.
func finish_boss_rush() -> void:
	if mode.boss_rush:
		coins_earned += mode.rush_clear_bonus
		changed.emit()


## Opens "choose 1 upgrade card"; with nothing to upgrade, gives Gold instead.
func rest_upgrade() -> bool:
	if pending_interaction != "rest":
		return false
	finish_interaction()
	prepare_card_choices(config.cards_per_set, 1, false)
	return true


func _random_upgrade() -> String:
	var types := upgradeable_types()
	if types.is_empty():
		earn_gold(config.empty_reward_gold)
		return ""
	var weapon_type: String = types[_rng.randi_range(0, types.size() - 1)]
	apply_upgrade(weapon_type)
	return weapon_type


## Resolves the current event. Returns {"message": String} or {} when the choice is not allowed.
func resolve_event(choice: String, player: CharacterBody2D) -> Dictionary:
	if pending_interaction != "event":
		return {}
	var message := ""
	match event_id:
		"blood_altar":
			if choice == "offer":
				var cost: float = player.health.current_health * config.blood_altar_hp_cost
				player.health.current_health = maxf(1.0, player.health.current_health - cost)
				player.health.health_changed.emit(player.health.current_health, player.health.max_health)
				var upgraded := _random_upgrade()
				message = Loc.t("event.blood_altar.upgraded", {"weapon": weapon_name(upgraded)}) if upgraded != "" else Loc.t("event.blood_altar.gold", {"gold": config.empty_reward_gold})
			else:
				message = Loc.t("event.blood_altar.leave")
		"gambler":
			if choice == "pay":
				if gold < config.gambler_price:
					return {}
				gold -= config.gambler_price
				if roll_chance(config.gambler_win_chance):
					pending_reward = {"type": _roll_weapon_type(), "rarity": roll_min_rarity(config.gambler_min_rarity), "source": "gambler"}
					message = Loc.t("event.gambler.win")
				else:
					message = Loc.t("event.gambler.lose")
			else:
				message = Loc.t("event.gambler.leave")
		"lost_pack":
			if choice == "weapon":
				pending_reward = {"type": _roll_weapon_type(), "rarity": 0, "source": "lost_pack"}
				message = Loc.t("event.lost_pack.weapon_taken")
			else:
				var gained := earn_gold(config.lost_pack_gold)
				message = Loc.t("event.lost_pack.gold_taken", {"gold": gained})
		_:
			return {}
	finish_interaction()
	return {"message": message}


func _make_shop_offers() -> void:
	var weapon_pool := _available_types(shop_weapon_pool)
	for _index in range(mini(2, weapon_pool.size())):
		var weapon_type: String = weapon_pool.pop_at(_rng.randi_range(0, weapon_pool.size() - 1))
		shop_offers.append({"id": _next_offer_id, "kind": "weapon", "type": weapon_type, "rarity": roll_rarity(), "price": shop_price(definition(weapon_type).gold_price), "sold": false})
		_next_offer_id += 1
	var passives := available_passives()
	if not passives.is_empty():
		shop_offers.append({"id": _next_offer_id, "kind": "passive", "type": passives[_rng.randi_range(0, passives.size() - 1)], "price": shop_price(config.shop_passive_price), "sold": false})
		_next_offer_id += 1
	# v0.8.2: the shop heal is replaced by a flask (max heal.shop_flask_max per shop), on sale
	# only while the hero holds fewer than the most flasks (v0.8.2b).
	for _flask in range(GameData.difficulty().heal_shop_flask_max if flask_on_sale() else 0):
		shop_offers.append({"id": _next_offer_id, "kind": "flask", "type": "flask", "price": GameData.difficulty().heal_shop_flask_price, "sold": false})
		_next_offer_id += 1
	shop_offers.append({"id": _next_offer_id, "kind": "special", "type": "fortune_charm", "price": shop_price(config.shop_charm_price), "sold": false})
	_next_offer_id += 1
	var upgrade_types := upgradeable_types()
	if not upgrade_types.is_empty():
		shop_offers.append({"id": _next_offer_id, "kind": "upgrade", "type": upgrade_types[_rng.randi_range(0, upgrade_types.size() - 1)], "price": shop_price(config.shop_card_price), "sold": false})
		_next_offer_id += 1


func buy_offer(offer_id: int, player: CharacterBody2D, replacement_index := -1) -> bool:
	for offer in shop_offers:
		if offer.id != offer_id or offer.sold or gold < offer.price:
			continue
		match offer.kind:
			"upgrade":
				if not apply_upgrade(String(offer.type)):
					return false
			"weapon":
				if not add_weapon(offer.type, offer.rarity, replacement_index):
					return false
			"passive":
				if is_passive_maxed(offer.type):
					return false
				passive_levels[offer.type] = passive_count(offer.type) + 1
				loadout_changed.emit()
			"heal":
				if player.health.current_health >= player.health.max_health:
					return false
				player.health.heal(config.shop_heal_amount)
			"flask":
				if flasks >= GameData.difficulty().heal_flask_max:
					return false
				add_flasks(1)
			"special":
				if treasure_bonus >= config.shop_charm_bonus:
					return false
				treasure_bonus = config.shop_charm_bonus
			_:
				return false
		gold -= offer.price
		offer.sold = true
		changed.emit()
		return true
	return false


func claim_treasure(replacement_index := -1) -> Dictionary:
	if treasure_claimed:
		return {}
	if pending_treasure.is_empty():
		choose_treasure(0)
	var weapon_type: String = pending_treasure.type
	var rarity: int = pending_treasure.rarity
	if not add_weapon(weapon_type, rarity, replacement_index):
		return {"needs_replacement": true, "type": weapon_type, "rarity": rarity}
	treasure_claimed = true
	pending_treasure.clear()
	treasure_choices.clear()
	var gained := earn_gold(treasure_gold + treasure_bonus)
	changed.emit()
	return {"type": weapon_type, "rarity": rarity, "gold": gained}
