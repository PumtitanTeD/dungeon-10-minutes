class_name RunConfig
extends Resource
## v0.7 run structure and room tuning. Values marked tuning in the Phase 3 spec live here.

@export_group("Structure")
@export var total_rooms := 12
## 1-based room numbers.
@export var mini_boss_room := 6
@export var final_boss_room := 12

@export_group("Difficulty ramp (stretched over 12 rooms)")
@export var enemy_count_start := 3
@export var enemy_count_cap := 8
@export var spawn_interval_start := 0.75
@export var spawn_interval_min := 0.35
@export var spawn_interval_step := 0.07
@export var max_active_start := 2
@export var max_active_cap := 4
## The old 3-5 room ramp used combat indices 0..4; this spreads them over rooms 1..11.
@export var ramp_span_rooms := 10.0
@export var ramp_span_steps := 4.0

@export_group("Room layouts (data/layouts)")
## Allowed layouts per room type. Room types not listed here may use any layout.
@export var layout_rules := {
	"mini_boss": PackedStringArray(["open", "circle", "pillars"]),
	"final_boss": PackedStringArray(["open", "circle", "pillars"]),
	"shop": PackedStringArray(["open", "circle"]),
	"rest": PackedStringArray(["open", "circle"]),
	"event": PackedStringArray(["open", "circle"]),
}

@export_group("Path cards")
@export var cards_per_set := 3
@export var mystery_chance := 0.25
@export var max_mystery_per_set := 1
@export var rest_min_room := 4
@export var elite_banned_rooms := PackedInt32Array([2])

@export_group("Room content")
@export var elite_hp_mult := 2.5
@export var elite_damage_mult := 1.5
@export var elite_enemy_min := 2
@export var elite_enemy_max := 3
@export var elite_tint := Color(1.0, 0.55, 0.5, 1.0)
@export var elite_rarity_weights := PackedInt32Array([0, 25, 35, 22, 12, 4, 2])
@export var treasure_enemy_count := 2
@export var boss_weapon_min_rarity := 3
@export var challenge_time_limit := 30.0
@export var empty_reward_gold := 20

@export_group("Shop room")
@export var shop_card_price := 70
@export var shop_reroll_price := 20
@export var shop_reroll_step := 10

@export_group("Rest and events")
@export var rest_heal_fraction := 0.4
@export var blood_altar_hp_cost := 0.2
@export var gambler_price := 30
@export var gambler_win_chance := 0.5
@export var gambler_min_rarity := 2
@export var lost_pack_gold := 15

@export_group("Pacing (post-clear screens)")
## Seconds the ROOM CLEAR banner holds before the first choice screen (game keeps running).
@export var room_clear_banner_time := 1.5
## Seconds for a choice screen to fade and slide in.
@export var choice_reveal_time := 0.25
## Seconds a new choice screen ignores taps, so a tap meant for combat cannot pick a card.
@export var choice_input_lock := 0.4

@export_group("Combat feel (v0.8)")
## White flash on the hero when hit. Always shown (essential feedback).
@export var hit_flash_time := 0.08
## Screen shake when the hero is hit (hidden when combat effects are off).
@export var hit_shake_pixels := 3.0
@export var hit_shake_time := 0.12
## Red edge vignette when the hero is hit (hidden when combat effects are off).
@export var hit_vignette_alpha := 0.55
@export var hit_vignette_time := 0.3
## Dash after-images (hidden when combat effects are off).
@export var dash_afterimages := 3
@export var dash_afterimage_time := 0.15
@export var dash_afterimage_tint := Color(0.55, 0.85, 1.0, 0.55)

@export_group("EXP (v0.8.1)")
## EXP for Lv1 -> Lv2. Each next level needs `exp_growth` times the one before (rounded).
@export var exp_base := 20
@export var exp_growth := 1.25
@export var enemy_exp := 8

@export_group("Economy (v0.8.1: moved from code, same values)")
@export var enemy_gold := 5
## v0.8.2 limited healing: no heal drops from kills (heal.* in DifficultyConfig).
@export var healing_drop_chance := 0.0
@export var treasure_gold := 18
## Gold granted when a card choice has nothing left to offer.
@export var empty_choice_gold := 20
@export var shop_passive_price := 25
@export var shop_heal_price := 18
@export var shop_heal_amount := 35.0
@export var shop_charm_price := 30
## Fortune charm: extra treasure gold.
@export var shop_charm_bonus := 10
## Meta shop effect per level owned.
@export var meta_damage_per_level := 0.04
@export var meta_max_hp_per_level := 0.05
@export var meta_starting_gold_per_level := 20
## Second Wind revives with this fraction of max HP.
@export var second_wind_hp := 0.5

@export_group("Rarity (v0.8.1: moved from code, same values)")
## Normal drop weights (Common .. Divine). Elite weights are elite_rarity_weights.
@export var rarity_weights := PackedInt32Array([55, 25, 11, 5, 2, 1, 1])
## Weapon damage multiplier per rarity (Common .. Divine).
@export var rarity_damage_mults: Array[float] = [1.0, 1.18, 1.36, 1.54, 1.72, 1.9, 2.08]

@export_group("Level-up passives (value per pick; v0.8.1: moved from code, same values)")
@export var passive_damage := 0.12
@export var passive_attack_speed := 0.1
@export var passive_max_hp := 20.0
@export var passive_move_speed := 0.08
@export var passive_crit_chance := 0.05
@export var crit_base_chance := 0.05
@export var crit_max_chance := 0.75
@export var crit_damage_mult := 1.5
@export var passive_regen := 0.01
@export var passive_gold_rush := 0.15
@export var passive_armor := 0.06
@export var armor_max_reduction := 0.8
## Max picks per passive. A maxed passive is never offered.
@export var passive_caps := {"damage": 5, "attack_speed": 5, "max_hp": 5, "move_speed": 3, "critical_chance": 14, "regen": 3, "gold_rush": 3, "armor": 5}

@export_group("Hero base (v0.8.1: moved from code, same values)")
@export var hero_max_hp := 100.0
@export var hero_move_speed := 220.0
@export var hero_dash_cooldown := 1.25

@export_group("Big moments (v0.8.1)")
## Level-up during combat: the world stops for this long (real seconds).
@export var levelup_freeze_time := 1.2
## Same with Reduce motion on.
@export var levelup_freeze_time_reduced := 0.4
## No new freeze within this many seconds after the last one ends; the badge counts instead.
@export var levelup_freeze_cooldown := 2.0
## Room clear: game speed during the slow motion (0.3 = 30%).
@export var room_clear_slowmo_scale := 0.3
## Real seconds of slow motion after the last kill (boss rooms use the boss value).
@export var room_clear_slowmo_time := 0.5
@export var boss_clear_slowmo_time := 1.0
@export var boss_clear_shake_pixels := 9.0
@export var boss_clear_shake_time := 0.45
## Seconds for the clear ring to grow and fade out.
@export var room_clear_wave_time := 0.6
## Largest size of the clear ring (x the 256 px art; 3 = 384 px radius). The ring also stays
## inside the room and fades out before its edge reaches the nearest wall.
@export var room_clear_wave_max_scale := 3.0
## Seconds for leftover projectiles and effects to fade out.
@export var room_clear_dissolve_time := 0.3

@export_group("UI animation (v0.8.1)")
## Delay between cards sliding in.
@export var card_stagger := 0.06
## Pick animation before the card screen closes.
@export var card_pick_time := 0.28
@export var panel_open_time := 0.2
@export var panel_close_time := 0.15
## Hall tabs / mode select content slide.
@export var tab_slide_time := 0.18
@export var tab_slide_pixels := 40.0
## Room change: fade to black, then fade in.
@export var room_fade_time := 0.25
## Gold / coin numbers count up over this time.
@export var count_up_time := 0.4
## HP bar: the lost part waits, then drains.
@export var hp_trail_delay := 0.15
@export var hp_trail_time := 0.35
@export var exp_fill_time := 0.3
@export var fly_icon_time := 0.5
## Results: delay between stat lines.
@export var result_line_delay := 0.12

@export_group("Rarity colours")
## UI colour per rarity (Common .. Divine). Weapon reward screens use it for frame and header.
@export var rarity_colors: Array[Color] = [Color("a8b0b8"), Color("6fc46b"), Color("48a8e0"), Color("b07ae8"), Color("e89a3c"), Color("e05a5a"), Color("f5ecc8")]
