class_name MetaUpgradeDefinition
extends Resource
## Main-menu UPGRADES item bought with persistent coins.

@export var id := "max_hp"
@export var display_name := "Max HP"
@export var description := ""
@export var max_level := 1
@export var base_price := 100
## Added per level already owned.
@export var price_step := 0
## stat: run bonus; card: unlocks a level-up passive; hero: unlocks a hero.
@export_enum("stat", "card", "hero") var kind := "stat"
## For card: passive id. For hero: hero id.
@export var unlocks := ""


func price_for_level(owned_level: int) -> int:
	return base_price + price_step * owned_level
