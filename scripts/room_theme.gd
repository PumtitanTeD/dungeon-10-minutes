class_name RoomTheme
extends RefCounted

const IDS := [&"stone_ruins", &"arcane_ruins", &"forged_remnants", &"rootbound"]
const ATLASES := {
	"stone_ruins": preload("res://assets/environment/stone_ruins.png"),
	"arcane_ruins": preload("res://assets/environment/arcane_ruins.png"),
	"forged_remnants": preload("res://assets/environment/forged_remnants.png"),
	"rootbound": preload("res://assets/environment/rootbound.png"),
}
const LIGHTS := {
	"stone_ruins": Color("f8c66e"),
	"arcane_ruins": Color("69e8ee"),
	"forged_remnants": Color("ffab58"),
	"rootbound": Color("a4d69c"),
}
const NORMAL_ENEMIES := {
	"stone_ruins": ["stone_golem", "stone_sentinel", "stone_crawler"],
	"arcane_ruins": ["arcane_wisp", "arcane_caster", "arcane_drone"],
	"forged_remnants": ["scrap_walker", "flame_turret", "saw_crawler"],
	"rootbound": ["sporeling", "fungus_archer", "root_walker"],
}
const MINI_BOSSES := {
	"stone_ruins": "stone_guardian",
	"arcane_ruins": "arcane_bishop",
	"forged_remnants": "steam_juggernaut",
	"rootbound": "grove_warden",
}
const FINAL_BOSSES := {
	"stone_ruins": "temple_colossus",
	"arcane_ruins": "astral_nexus",
	"forged_remnants": "forge_lord",
	"rootbound": "elder_treant",
}


## Pit tiles (Batch 3), loaded directly instead of widening the approved atlases.
## Interior is seamless; the edge tile goes on pit cells whose upper neighbour is not a pit.
const PITS := {
	"stone_ruins": preload("res://assets/environment/pit_stone_ruins.png"),
	"arcane_ruins": preload("res://assets/environment/pit_arcane_ruins.png"),
	"forged_remnants": preload("res://assets/environment/pit_forged_remnants.png"),
	"rootbound": preload("res://assets/environment/pit_rootbound.png"),
}
const PIT_EDGES := {
	"stone_ruins": preload("res://assets/environment/pit_edge_stone_ruins.png"),
	"arcane_ruins": preload("res://assets/environment/pit_edge_arcane_ruins.png"),
	"forged_remnants": preload("res://assets/environment/pit_edge_forged_remnants.png"),
	"rootbound": preload("res://assets/environment/pit_edge_rootbound.png"),
}


static func atlas(theme_id: String) -> Texture2D:
	return ATLASES.get(theme_id, ATLASES["stone_ruins"])


static func pit_tile(theme_id: String, top_edge: bool) -> Texture2D:
	var source: Dictionary = PIT_EDGES if top_edge else PITS
	return source.get(theme_id, source["stone_ruins"])


static func light(theme_id: String) -> Color:
	return LIGHTS.get(theme_id, LIGHTS["stone_ruins"])


static func normal_enemy(theme_id: String, index: int) -> String:
	var roster: Array = NORMAL_ENEMIES.get(theme_id, NORMAL_ENEMIES["stone_ruins"])
	return String(roster[posmod(index, roster.size())])


static func boss(theme_id: String, is_final: bool) -> String:
	return String((FINAL_BOSSES if is_final else MINI_BOSSES).get(theme_id, "temple_colossus" if is_final else "stone_guardian"))
