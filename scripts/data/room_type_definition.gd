class_name RoomTypeDefinition
extends Resource
## One room type on the path. Gold replaces the old flat room_gold; coins persist between runs.

@export var id := "combat"
@export var display_name := "Combat"
## Path-card icon is assets/ui/icons/room_<id>.png (UiIcons.room_name).
@export var color := Color("d76b70")
## Path-card weight (0 = never rolled; bosses are fixed slots).
@export var weight := 0
@export_range(0, 3) var skulls := 1
@export var fights := true
@export var gold := 0
@export var coins := 0
## Challenge fail values.
@export var fail_gold := 0
@export var fail_coins := 0
## upgrade, weapon, choose_upgrades, chest, shop, rest, event, boss_weapon, victory
@export var reward_kind := "upgrade"
@export var reward_text := ""
## Path-card reward icon name in assets/ui/icons ("" = none).
@export var reward_icon := ""
