class_name EnemyTuning
extends Resource
## v0.8.1 enemy and boss stats (data/enemies/enemy_tuning.tres), overridable from config/tuning.csv.
## Normal enemies: the scene values (HP 36, damage 10, speed 92, cooldown 0.85) are scaled by
## base / default x the per-type multiplier, so the defaults change nothing.

const ENEMY_TYPES := ["bone_knight", "ember_slime", "arcane_sentinel", "stone_golem", "stone_sentinel", "stone_crawler", "arcane_wisp", "arcane_caster", "arcane_drone", "scrap_walker", "flame_turret", "saw_crawler", "sporeling", "fungus_archer", "root_walker"]
const DEFAULT_HP := 36.0
const DEFAULT_DAMAGE := 10.0
const DEFAULT_SPEED := 92.0
const DEFAULT_COOLDOWN := 0.85

@export_group("Normal enemies")
@export var base_hp := 36.0
@export var base_damage := 10.0
@export var base_speed := 92.0
@export var base_attack_cooldown := 0.85
## Enemy type -> multiplier (missing = 1.0).
@export var type_hp_mult: Dictionary = {}
@export var type_damage_mult: Dictionary = {}
@export var type_speed_mult: Dictionary = {}

@export_group("Bosses")
@export var mini_boss_hp := 145.0
@export var mini_boss_damage := 14.0
@export var mini_boss_speed := 66.0
@export var mini_boss_attack_cooldown := 1.9
@export var final_boss_hp := 240.0
@export var final_boss_damage := 20.0
@export var final_boss_speed := 78.0
@export var final_boss_attack_cooldown := 1.55


func hp_factor(enemy_type: String) -> float:
	return base_hp / DEFAULT_HP * float(type_hp_mult.get(enemy_type, 1.0))


func damage_factor(enemy_type: String) -> float:
	return base_damage / DEFAULT_DAMAGE * float(type_damage_mult.get(enemy_type, 1.0))


func speed_factor(enemy_type: String) -> float:
	return base_speed / DEFAULT_SPEED * float(type_speed_mult.get(enemy_type, 1.0))


func cooldown_factor() -> float:
	return base_attack_cooldown / DEFAULT_COOLDOWN
