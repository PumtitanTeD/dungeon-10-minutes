class_name FeedbackConfig
extends Resource
## v0.8.2b player feedback pass (docs/v082b-feedback-spec.md). Defaults here and in
## data/run/feedback.tres; every value is overridable from config/tuning.csv
## (fx.lowhp.*, hero.dash_*, input.*, numbers.*, spawn.*, mode.hardcore.ramp_*, path.*,
## twist.*, skulls.*, divine.*).

const TWIST_IDS := ["swarm", "bounty", "goblin", "timed", "dark", "cursed", "escort", "shrine"]
const BLESSINGS := ["damage", "move_speed", "attack_speed"]

@export_group("Low HP tint and shake (A2)")
## The red edge starts below this HP fraction and is strongest at or below lowhp_full.
@export var lowhp_start := 0.5
@export var lowhp_full := 0.15
## Strongest tint opacity (0..1). Owner review of 0.8.2-alpha.2: 0.45 (was 0.72).
@export var lowhp_max_alpha := 0.45
## Width of the red edge (fraction of the screen from each edge, soft falloff). 0.18 keeps
## the middle of the screen clear (was 0.34, which turned the whole screen red).
@export var lowhp_edge := 0.18
## Hit shake: x1 at full HP, up to x lowhp_shake_max at or below lowhp_shake_full HP.
@export var lowhp_shake_max := 2.0
@export var lowhp_shake_full := 0.2

@export_group("Heart Frenzy edge (H1)")
## Frenzy red edge width (fraction of the screen from each edge).
@export var frenzy_edge := 0.15

@export_group("Dash (B1)")
@export var dash_distance_mult := 1.35
## Dash direction snaps to the nearest of 8 directions within this angle (degrees).
@export var dash_snap_deg := 12.0
## After a wall hit the dash continues along the wall while this much of it is left
## (fraction of the move; a head-on hit stops the dash).
@export var dash_min_slide := 0.2

@export_group("Joystick (B2)")
## Stick input below this (fraction of the stick radius) is ignored.
@export var stick_dead_zone := 0.15

@export_group("Combat numbers (B4)")
@export var numbers_rise := 16.0
@export var numbers_time := 0.5
@export var numbers_merge := 0.15
@export var numbers_max := 20
@export var numbers_font := 13
@export var heal_number_time := 0.9

@export_group("Spawns (B5, C1)")
## Enemies never appear closer than this to the hero (px).
@export var spawn_safe_radius := 160.0
## Ground marker time before an enemy appears (s).
@export var spawn_marker_time := 0.5
## Combat, challenge and treasure rooms (elite rooms keep spawn.count_mult / alive_mult).
@export var spawn_count_mult_combat := 2.5
@export var spawn_alive_mult_combat := 2.5

@export_group("Hardcore ramp (C2)")
## Rooms 1, 2, 3: multiplier = 1 + (m - 1) x factor. Room 4 on: the full multiplier.
@export var hardcore_ramp: Array[float] = [0.5, 0.7, 0.85]

@export_group("Path cards (E, F)")
## After an Event room, no Event card for this many rooms.
@export var event_cooldown_rooms := 3
## From this room (1-based), each combat card may carry a twist.
@export var twist_min_room := 2
@export var twist_chance := 0.4
@export var twist_max_per_choice := 2
## Per twist: 1 = on, 0 = off; roll weight; skulls added to the room's base skulls.
@export var twist_enabled := {"swarm": 1, "bounty": 1, "goblin": 1, "timed": 1, "dark": 1, "cursed": 1, "escort": 1, "shrine": 1}
@export var twist_weight := {"swarm": 10, "bounty": 10, "goblin": 10, "timed": 10, "dark": 10, "cursed": 10, "escort": 10, "shrine": 10}
@export var twist_skulls := {"swarm": 1, "bounty": 0, "goblin": 0, "timed": 1, "dark": 1, "cursed": 1, "escort": 1, "shrine": 0}

@export_group("Twist effects (F)")
@export var swarm_count_mult := 1.5
@export var swarm_hp_mult := 0.6
@export var swarm_gold_mult := 1.5
@export var bounty_hp_mult := 3.0
@export var bounty_coins := 15
@export var goblin_gold_min := 40
@export var goblin_gold_max := 80
@export var goblin_escape_time := 12.0
## Goblin speed x the hero's base speed (slower than walking, easy to catch with a dash).
@export var goblin_speed_mult := 0.9
@export var goblin_hp := 60.0
@export var timed_limit := 40.0
@export var timed_gold_mult := 2.0
@export var dark_radius := 140.0
@export var dark_alpha := 0.93
@export var dark_exp_mult := 1.5
@export var shrine_bonus := 0.15
@export var shrine_rooms := 2

@export_group("Difficulty skulls (F)")
@export var skulls_max := 5
## Hardcore adds this from room 4 (after the ramp); rooms 1-3 add nothing.
@export var skulls_hardcore_add := 1
## One extra skull per this many Heart Clock stages (0 = off).
@export var skulls_clock_stages := 5

@export_group("Divine rarity (G)")
## Card rays: turns per second; sparkles per second on the card.
@export var divine_ray_speed := 0.06
@export var divine_sparkle_rate := 7.0
## In-run aura opacity and the chance of a sparkle on each attack.
@export var divine_aura_alpha := 0.22
@export var divine_attack_sparkle := 0.35

@export_group("Hero select and results (v0.8.2c)")
## NEW RECORD! stamp angle on the results screen (degrees, negative = counter-clockwise).
@export var ui_record_angle := -8.0
## Hero select portrait size on a card (UI px; the art is 512x512).
@export var ui_hero_portrait := 112.0
## Results weapon tile size (UI px; the art is 112x112).
@export var ui_weapon_tile := 60.0


func twist_on(twist_id: String) -> bool:
	return int(twist_enabled.get(twist_id, 0)) > 0 and int(twist_weight.get(twist_id, 0)) > 0


func twist_skull_count(twist_id: String) -> int:
	return int(twist_skulls.get(twist_id, 0))


## Hardcore ramp factor for a 1-based room number (1.0 from the end of the ramp).
func ramp_factor(room_number: int) -> float:
	if room_number >= 1 and room_number <= hardcore_ramp.size():
		return clampf(float(hardcore_ramp[room_number - 1]), 0.0, 1.0)
	return 1.0


## Low-HP tint strength 0..1 for an HP fraction.
func lowhp_strength(fraction: float) -> float:
	if fraction >= lowhp_start:
		return 0.0
	if fraction <= lowhp_full:
		return 1.0
	return clampf((lowhp_start - fraction) / maxf(0.001, lowhp_start - lowhp_full), 0.0, 1.0)


## Hit shake multiplier for an HP fraction: 1 at full HP, lowhp_shake_max at lowhp_shake_full.
func shake_mult(fraction: float) -> float:
	var t := clampf((1.0 - fraction) / maxf(0.001, 1.0 - lowhp_shake_full), 0.0, 1.0)
	return lerpf(1.0, lowhp_shake_max, t)
