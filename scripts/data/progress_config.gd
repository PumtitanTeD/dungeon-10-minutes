class_name ProgressConfig
extends Resource
## v0.8 stash and local records tuning (data/run/progress_config.tres).

@export_group("Stash")
@export var stash_capacity := 20
## Coins per rarity (Common .. Divine) when an item is sold.
@export var sell_prices := PackedInt32Array([5, 10, 25, 60, 150, 350, 800])
@export var fused_sell_mult := 1.5

@export_group("Records")
## Results shown per mode in the Records panel.
@export var records_shown := 5
## Results kept in the save; the oldest that are not in any top list are dropped first.
@export var results_kept := 200


func sell_price(rarity: int, fused: bool) -> int:
	if sell_prices.is_empty():
		return 0
	var base := sell_prices[clampi(rarity, 0, sell_prices.size() - 1)]
	return roundi(float(base) * (fused_sell_mult if fused else 1.0))


# --- v0.8.5 per-hero levels -------------------------------------------------------------------

@export_group("Hero levels (v0.8.5)")
## Hero XP earned in a run: per room cleared, per boss killed, and once for a victory.
@export var hero_xp_room := 10
@export var hero_xp_boss := 25
@export var hero_xp_win := 50
## Heroes start at level 0. Reaching level n needs hero_xp_base + hero_xp_step x (n - 1) XP more.
@export var hero_max_level := 10
@export var hero_xp_base := 100
@export var hero_xp_step := 50
## Bonus per hero level for that hero only (0.01 = +1%).
@export var hero_hp_per_level := 0.01
@export var hero_damage_per_level := 0.01
## The hero's colour skin unlocks at this level (earned in play, never sold).
@export var hero_skin_level := 5


## XP needed to go from level n - 1 to level n (n >= 1).
func hero_xp_step_for(level_number: int) -> int:
	return maxi(1, hero_xp_base + hero_xp_step * (maxi(1, level_number) - 1))


## Total XP needed to reach `level_number` from level 0.
func hero_xp_total(level_number: int) -> int:
	var total := 0
	for n in range(1, mini(level_number, hero_max_level) + 1):
		total += hero_xp_step_for(n)
	return total


## Hero level for a total XP amount (0 .. hero_max_level).
func hero_level_for(xp: int) -> int:
	var level_number := 0
	var left := maxi(0, xp)
	while level_number < hero_max_level and left >= hero_xp_step_for(level_number + 1):
		left -= hero_xp_step_for(level_number + 1)
		level_number += 1
	return level_number


## Hero XP from one run's numbers.
func hero_xp_for_run(rooms_cleared: int, bosses_killed: int, victory: bool) -> int:
	return hero_xp_room * maxi(0, rooms_cleared) + hero_xp_boss * maxi(0, bosses_killed) + (hero_xp_win if victory else 0)
