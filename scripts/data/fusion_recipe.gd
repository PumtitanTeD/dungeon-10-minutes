class_name FusionRecipe
extends Resource
## Two different Lv5 weapon types fuse into one unique weapon.

@export var id := ""
@export var display_name := ""
@export_enum("sword", "bow", "staff", "whip") var ingredient_a := "sword"
@export_enum("sword", "bow", "staff", "whip") var ingredient_b := "bow"
@export var description := ""
@export var base_damage := 10.0
@export var attacks_per_second := 1.0
@export var attack_range := 100.0
## Recipe-specific tuning extras (bounce counts, radii, ratios...).
@export var params: Dictionary = {}
@export var icon_color_a := Color("d4a55d")
@export var icon_color_b := Color("6fd18b")


func uses(weapon_type: String) -> bool:
	return weapon_type == ingredient_a or weapon_type == ingredient_b
