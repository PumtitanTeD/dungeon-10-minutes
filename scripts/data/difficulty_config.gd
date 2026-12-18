class_name DifficultyConfig
extends Resource
## v0.8.2 difficulty overhaul (docs/v082-difficulty-spec.md). Defaults here and in
## data/run/difficulty.tres; every value is overridable from config/tuning.csv
## (groups clock.*, spawn.*, ai.*, heal.*, loot.*, grade.*).

@export_group("Heart Clock")
## Seconds of run time per heart stage.
@export var clock_stage_seconds := 60.0
## Per stage: enemy HP, enemy damage and spawn speed (0.08 = +8%), added linearly.
@export var clock_hp_per_stage := 0.08
@export var clock_damage_per_stage := 0.06
@export var clock_spawn_per_stage := 0.05
## Heart Frenzy: from this run time, one extra stage every clock_frenzy_step seconds.
@export var clock_frenzy_start := 600.0
@export var clock_frenzy_step := 30.0
## Heart icon animation speed: frames per second at stage 0, plus this per stage.
@export var clock_pulse_fps := 3.0
@export var clock_pulse_fps_per_stage := 0.6
## Frenzy red edge strength (0..1) and heartbeat loop volume (dB).
@export var clock_frenzy_vignette := 0.14
@export var clock_heartbeat_db := -8.0

@export_group("Spawns")
## Enemies per room x this (boss rooms excluded).
@export var spawn_count_mult := 4.0
## Alive-at-once ramp x this, capped by spawn_alive_cap.
@export var spawn_alive_mult := 4.0
@export var spawn_alive_cap := 40
## Endless: the alive cap grows by this per tier, up to spawn_endless_cap_max.
@export var spawn_endless_cap_per_tier := 1
@export var spawn_endless_cap_max := 50
## EXP and gold per enemy are divided by this (room totals stay about the same).
@export var spawn_reward_div := 4.0
## Soft separation between enemies (the flow field rebuilds when the player changes cell).
@export var spawn_separation_radius := 22.0
@export var spawn_separation_strength := 0.7

@export_group("AI")
## Enemies that may attack (wind up or fire) at the same time.
@export var ai_attack_tokens := 6
## Enemies without a token hold or circle at this distance (tiles of 32 px).
@export var ai_hold_min_tiles := 1.5
@export var ai_hold_max_tiles := 3.0
## Shortest telegraph of any ranged or special attack (s).
@export var ai_min_telegraph := 0.35
## Archetype share of a combat room's enemies: from room ai_mix_room_a (1-based) and from
## ai_mix_room_b. Elite rooms always have at least ai_elite_min_archetypes different ones.
@export var ai_mix_room_a := 3
@export var ai_mix_share_a := 0.25
@export var ai_mix_room_b := 7
@export var ai_mix_share_b := 0.40
@export var ai_elite_min_archetypes := 2
## Kiter: keeps this distance (px), telegraph, bolt speed (px/s), seconds between shots.
@export var ai_kiter_range_min := 150.0
@export var ai_kiter_range_max := 220.0
@export var ai_kiter_telegraph := 0.45
@export var ai_kiter_bolt_speed := 260.0
@export var ai_kiter_cooldown := 2.2
## Flanker: goes 90-150 degrees off the player's facing, then lunges.
@export var ai_flanker_angle_min := 90.0
@export var ai_flanker_angle_max := 150.0
@export var ai_flanker_telegraph := 0.4
@export var ai_flanker_lunge_speed := 420.0
@export var ai_flanker_lunge_distance := 150.0
@export var ai_flanker_cooldown := 2.0
## Shield bearer: speed x this, blocked front arc (degrees), turn speed (degrees/s).
@export var ai_shield_speed_mult := 0.6
@export var ai_shield_arc := 120.0
@export var ai_shield_turn_speed := 90.0
## Trapper: keeps this distance, trap radius, arming time, slow, slow time, traps alive,
## seconds between traps, how far ahead (s) it predicts the player's path.
@export var ai_trapper_range := 210.0
@export var ai_trap_radius := 40.0
@export var ai_trap_arming := 3.0
@export var ai_trap_slow := 0.4
@export var ai_trap_slow_time := 2.0
@export var ai_trap_max := 3
@export var ai_trapper_cooldown := 4.0
@export var ai_trap_predict := 0.8
## Boss phase 2 charge/slam telegraph (s); never below ai_min_telegraph.
@export var ai_boss_phase2_telegraph := 0.35

@export_group("Healing")
@export var heal_flask_count := 2
@export var heal_flask_max := 2
## Flask heal (0.35 = 35% of max HP).
@export var heal_flask_amount := 0.35
## Rest room: flasks added (up to heal_flask_max).
@export var heal_rest_flasks := 1
@export var heal_shop_flask_price := 60
@export var heal_shop_flask_max := 1

@export_group("Loot")
## Shop prices x this (weapons, cards, passives, charm; not the flask or reroll).
@export var loot_shop_price_mult := 1.5
## Item rewards offer this many choices (pick 1).
@export var loot_item_choices := 3

@export_group("Grades")
@export var grade_hit_penalty := 10.0
## Score lost per 1% of max HP lost.
@export var grade_hp_penalty := 1.0
## Speed bonus: full under par time, 0 at grade_speed_zero x par.
@export var grade_speed_bonus := 20.0
@export var grade_speed_zero := 2.0
@export var grade_s := 95.0
@export var grade_a := 80.0
@export var grade_b := 60.0
@export var grade_c := 40.0
## Room par time (s) per room type.
@export var grade_par := {"combat": 60.0, "challenge": 30.0, "elite": 70.0, "treasure": 40.0, "mini_boss": 60.0, "final_boss": 90.0}
## Grade A: room gold x this.
@export var grade_a_gold_mult := 2.0
## Boss killed with no hits: extra item pick with at least this rarity (3 = Epic).
@export var grade_no_hit_min_rarity := 3


## Heart stage at `run_time` seconds: one per clock_stage_seconds; from clock_frenzy_start
## (Heart Frenzy) one extra stage every clock_frenzy_step seconds, no cap (first extra at
## 10:30 with the defaults; 10:00 itself is stage 10).
func heart_stage(run_time: float) -> int:
	var stage := floori(maxf(0.0, run_time) / maxf(1.0, clock_stage_seconds))
	if run_time >= clock_frenzy_start:
		stage += floori((run_time - clock_frenzy_start) / maxf(1.0, clock_frenzy_step))
	return stage


func in_frenzy(run_time: float) -> bool:
	return run_time >= clock_frenzy_start


func clock_hp_mult(run_time: float) -> float:
	return 1.0 + clock_hp_per_stage * heart_stage(run_time)


func clock_damage_mult(run_time: float) -> float:
	return 1.0 + clock_damage_per_stage * heart_stage(run_time)


func clock_spawn_mult(run_time: float) -> float:
	return 1.0 + clock_spawn_per_stage * heart_stage(run_time)


## Alive cap for an Endless tier (Normal/Hardcore: tier 0).
func alive_cap(tier: int) -> int:
	return mini(spawn_alive_cap + maxi(0, tier) * spawn_endless_cap_per_tier, maxi(spawn_alive_cap, spawn_endless_cap_max))


## Share of a combat room's enemies that are new archetypes (room_number is 1-based).
func archetype_share(room_number: int) -> float:
	if room_number >= ai_mix_room_b:
		return ai_mix_share_b
	if room_number >= ai_mix_room_a:
		return ai_mix_share_a
	return 0.0


func par_time(room_type: String) -> float:
	return float(grade_par.get(room_type, grade_par.get("combat", 60.0)))
