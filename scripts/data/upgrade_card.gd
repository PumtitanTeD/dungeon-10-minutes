class_name UpgradeCard
extends Resource
## One weapon-type level step (Lv2..Lv5). Bonuses of the same stat add together.

@export_enum("sword", "bow", "staff", "whip") var weapon_type := "sword"
@export_range(2, 5) var level := 2
## damage, attack_speed, area, reach, projectiles, lifesteal, pierce, double_swing, burn, front_back
@export var stat := "damage"
@export var amount := 0.2
@export var title := ""
@export var description := ""
## Tuning extras for specials, e.g. {"spread_deg": 10.0} or {"duration": 2.0, "tick": 0.5}.
@export var params: Dictionary = {}
