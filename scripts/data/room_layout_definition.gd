class_name RoomLayoutDefinition
extends Resource
## A room shape on the 25 x 14 arena grid (32 px cells starting at (80, 50)).
## Cell codes: "." floor, "#" wall/pillar, "o" pit, "P" player spawn, "E" exit, "s" enemy spawn.
## v0.8.4: "~" liquid (stops bodies, shots pass, decor only), "h" hazard lane floor (the theme's
## lane gimmick), "C" boss arena centrepiece (stops bodies and shots).
## Each variant is 14 strings of 25 characters; old templates keep their 3 visual variants.

@export var id := "open"
@export var display_name := "Open"
@export var variants: Array[PackedStringArray] = []
## v0.8.4: themes this layout is used in (empty = every theme).
@export var themes := PackedStringArray()
## v0.8.4: gimmick-heavy layout (path cards show a small hazard hint).
@export var hazard := false


func allows_theme(theme_id: String) -> bool:
	return themes.is_empty() or themes.has(theme_id)


func grid(variant: int) -> PackedStringArray:
	if variants.is_empty():
		return PackedStringArray()
	return variants[posmod(variant, variants.size())]
