class_name RunModeDefinition
extends Resource
## v0.8 run mode: Normal, Hardcore, Endless or (v0.8.5) Boss Rush (data/modes). Every
## multiplier is tuning.

## Rarity indexes (M3RunState.RARITIES): 0 Common, 1 Uncommon, 2 Rare, 3+ Epic and above.
const RARE := 2
const EPIC := 3

@export var id := "normal"
@export var display_name := "mode.normal.name"
@export var description := "mode.normal.desc"
## UiIcons name (assets/ui/icons/<icon>.png).
@export var icon := "mode_normal"
@export var accent := Color("6fbf73")

@export_group("Combat multipliers")
## All weapons, applied before other bonuses.
@export var player_damage_mult := 1.0
@export var enemy_hp_mult := 1.0
@export var enemy_damage_mult := 1.0
@export var boss_hp_mult := 1.0
@export var boss_damage_mult := 1.0

@export_group("Rarity shift (drops, treasure, elite, shop)")
@export var rare_weight_mult := 1.0
## Epic, Legendary, Mythic and Divine.
@export var epic_up_weight_mult := 1.0

@export_group("Run")
## v0.8.2b: rooms 1-3 use part of the extra difficulty (FeedbackConfig.hardcore_ramp):
## multiplier = 1 + (m - 1) x factor, for enemy HP, enemy damage and player damage (not bosses).
@export var ramp_first_rooms := false
## Hardcore: after a victory the player keeps 1 held weapon in the stash.
@export var extraction := false
## Endless: no last room; a boss every `boss_every` rooms.
@export var endless := false
@export var boss_every := 10

@export_group("Boss Rush (v0.8.5)")
## Boss Rush: the 4 Mini Bosses in theme order, then the 4 Final Bosses, one arena each.
## Between bosses the player picks 1 of 3 (heal, upgrade card, weapon). No stash item.
@export var boss_rush := false
## Coins per boss beaten, and the bonus for beating all of them.
@export var rush_coins_per_boss := 20
@export var rush_clear_bonus := 100
## The heal pick restores this fraction of max HP.
@export var rush_heal_fraction := 0.35
## Heart Clock in this mode: 1 = on (every mode so far), 0 = off (Boss Rush, owner decision
## 2026-11-28). Off: no clock stages, so no HP / damage / spawn growth, no Frenzy, no clock skulls.
@export_range(0, 1) var heart_clock := 1

@export_group("Endless tiers (each boss beaten = +1 tier, compounding)")
@export var tier_enemy_hp_mult := 1.5
@export var tier_enemy_damage_mult := 1.3
@export var tier_enemy_count_add := 1
@export var tier_enemy_count_cap := 12
## Spawn speed +10% per tier: spawn interval / (1 + value x tier).
@export var tier_spawn_speed_add := 0.1


## A multiplier after the first-rooms ramp (1-based room number). Unchanged without the ramp.
func ramped(mult: float, room_number: int) -> float:
	if not ramp_first_rooms:
		return mult
	# Loaded at run time: GameData preloads the mode files, so a GameData reference here would
	# be a preload cycle.
	var feedback := load("res://data/run/feedback.tres") as FeedbackConfig
	return 1.0 + (mult - 1.0) * (feedback.ramp_factor(room_number) if feedback != null else 1.0)


func shifts_rarity() -> bool:
	return not is_equal_approx(rare_weight_mult, 1.0) or not is_equal_approx(epic_up_weight_mult, 1.0)


## Rare x rare_weight_mult, Epic+ x epic_up_weight_mult; Common and Uncommon take up the
## difference so the total weight stays the same (renormalized).
func shift_weights(weights: PackedInt32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var total := 0.0
	var high_total := 0.0
	var low_total := 0.0
	for index in range(weights.size()):
		var weight := float(maxi(0, weights[index]))
		total += weight
		if index >= EPIC:
			weight *= epic_up_weight_mult
		elif index == RARE:
			weight *= rare_weight_mult
		else:
			low_total += weight
		if index >= RARE:
			high_total += weight
		result.append(weight)
	if low_total > 0.0:
		var scale := (total - high_total) / low_total
		for index in range(mini(RARE, result.size())):
			result[index] *= scale
	return result


## "" for a normal room, else "mini_boss" or "final_boss" (Endless only; 1-based room number).
## Rooms 10, 30, 50... are Mini Bosses; 20, 40... are Final Bosses.
func endless_boss_type(room_number: int) -> String:
	if not endless or boss_every <= 0 or room_number <= 0 or room_number % boss_every != 0:
		return ""
	return "mini_boss" if (room_number / boss_every) % 2 == 1 else "final_boss"


## Endless tier of a 0-based room index (bosses beaten before reaching it).
func tier_for_index(index: int) -> int:
	return maxi(0, index) / maxi(1, boss_every) if endless else 0


func tier_hp_mult(tier: int) -> float:
	return pow(tier_enemy_hp_mult, tier)


func tier_damage_mult(tier: int) -> float:
	return pow(tier_enemy_damage_mult, tier)


## Boss Rush order: theme ids (RoomTheme.IDS order) and boss room types, one entry per room.
func rush_rooms() -> Array[Dictionary]:
	var rooms: Array[Dictionary] = []
	for kind in ["mini_boss", "final_boss"]:
		for theme_id in RoomTheme.IDS:
			rooms.append({"type": kind, "theme": String(theme_id)})
	return rooms


## Boss Rush: the boss room type of a 1-based room number ("" outside 1..8).
func rush_boss_type(room_number: int) -> String:
	if not boss_rush:
		return ""
	var rooms := rush_rooms()
	if room_number < 1 or room_number > rooms.size():
		return ""
	return String(rooms[room_number - 1].type)
