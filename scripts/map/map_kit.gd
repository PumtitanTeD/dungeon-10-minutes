class_name MapKit
extends RefCounted
## v0.8.4 map art (Batches M1-M4). Paths and a texture cache. Files are the approved production
## PNGs copied unchanged; missing files fall back to null and callers draw a code placeholder.
##   assets/environment/kit/<theme>/       M1 modular tileset (floors, walls, pit, liquid, props)
##   assets/pixel/map/interactables/<theme>/<object>/<anim>/NN.png   M2
##   assets/pixel/map/ambient/              M3 torches, exit gates, particles, glow, fog
##   assets/pixel/map/arena/<theme>/        M4 centrepiece, lit torches, arena decal

const KIT := "res://assets/environment/kit/"
const PIXEL := "res://assets/pixel/map/"
const SHORT := {"stone_ruins": "stone", "arcane_ruins": "arcane", "forged_remnants": "forged", "rootbound": "root"}
## Large props (M1 props/<theme>/). Footprint = the bottom cell row of the image (owner, 0.8.4).
const PROPS := {
	"stone": ["banner", "candelabra", "fallen_column", "shield", "skeleton_arm", "statue_head"],
	"arcane": ["book", "candelabra", "crystal_ball", "crystal_cluster", "orrery", "rune_tablet"],
	"forged": ["anvil_tools_block", "bucket", "chain_pile", "gauge", "gear", "piston"],
	"root": ["bush", "fallen_log", "gourd", "mushroom_cluster", "stump", "turtle_shell"],
}
## v0.8.5b (owner phone test): only these large props stop movement; the others are low, flat
## decor that actors walk over (skeleton_arm, fallen_log, chain_pile, turtle_shell, book,
## bucket, gourd, shield, gear).
const BLOCKING_PROPS := ["candelabra", "crystal_cluster", "crystal_ball", "rune_tablet", "orrery", "statue_head", "fallen_column", "banner", "anvil_tools_block", "gauge", "piston", "stump", "bush", "mushroom_cluster"]
## Small 1-cell decor (small_props.png): pieces 0-5 only. Pieces 6 and 7 of every sheet are dark
## floor fragments that read as tiny pits (owner phone test 0.8.5-alpha.1), so they are not used.
const SMALL_PROP_PIECES := 6
## Props that give off light (they take a light slot when placed).
const GLOWING_PROPS := ["candelabra", "crystal_cluster", "crystal_ball", "mushroom_cluster", "gauge"]
## Floor tiles that can be rotated by 90 degrees without breaking their baked lighting.
## Stone bricks and Forged plates keep a top light, so they only flip horizontally.
const FLOOR_ROTATES := {"stone": false, "arcane": true, "forged": false, "root": true}
## Batch M2 animation folders per theme (object/animation) and their frame counts
## (from M2_self_check.json; tests/v084_map_test.gd checks them against the files).
const INTERACTABLE_ANIMS := {
	"stone": {"urn/idle": 1, "urn/break": 4, "crumbling_floor/crumble": 5, "dart_plate/up": 1, "dart_plate/down": 1, "stone_dart/flight": 1, "rune_statue/idle": 1, "rune_statue/damaged": 2, "rune_statue/break": 5, "power_aura/loop": 4},
	"arcane": {"crystal_cluster/idle": 1, "crystal_cluster/break": 4, "teleport_pad/idle": 6, "teleport_pad/activate": 4, "mana_pool/loop": 4, "crystal_turret/idle": 4, "crystal_turret/fire": 3, "crystal_turret/break": 5, "turret_orb/loop": 4},
	"forged": {"crate/idle": 1, "crate/break": 4, "conveyor/loop": 4, "steam_vent/off": 1, "steam_vent/warning": 2, "steam_vent/on": 4, "explosive_barrel/idle": 1, "explosive_barrel/lit": 2, "barrel_explosion/burst": 6, "gear/spin": 8},
	"root": {"hollow_log/idle": 1, "hollow_log/break": 4, "healing_mushroom/idle": 2, "healing_mushroom/eaten": 1, "spore_pod/loop": 4, "spore_pod/burst": 6, "tall_grass/variant_1": 4, "tall_grass/variant_2": 4, "tall_grass/variant_3": 4},
}
## Batch M3 / M4 frame counts (torches, exit gates, particles, centrepieces, lit torches).
const AMBIENT_FRAMES := {"torch": 6, "exit_gate": 6, "particles": 4, "centrepiece": 4, "torch_lit": 6}
const WALL_PIECES := [
	"wall_top_fill", "wall_top_edge_N", "wall_top_edge_E", "wall_top_edge_S", "wall_top_edge_W",
	"wall_top_corner_out_NE", "wall_top_corner_out_NW", "wall_top_corner_out_SE", "wall_top_corner_out_SW",
	"wall_top_corner_in_NE", "wall_top_corner_in_NW", "wall_top_corner_in_SE", "wall_top_corner_in_SW",
	"wall_face", "wall_face_deco_1", "wall_face_deco_2", "wall_face_deco_3", "wall_face_deco_4", "wall_face_deco_5", "wall_face_deco_6",
	"wall_side_E", "wall_side_W", "door_north", "door_south", "pillar_2x2",
]
## Frame counts of animated pieces.
const LIQUID_FRAMES := 4
const ANIM_FPS := 6.0

static var _cache: Dictionary = {}


static func short(theme_id: String) -> String:
	return String(SHORT.get(theme_id, "stone"))


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	# RunWarmup.pump() fills this cache in the background before a room needs it.
	var texture: Texture2D = RunWarmup.map_texture(path) if ResourceLoader.exists(path) else null
	_cache[path] = texture
	return texture


static func is_loaded(path: String) -> bool:
	return _cache.has(path)


static func store(path: String, texture: Texture2D) -> void:
	_cache[path] = texture


## Every map art file a room of this theme can show (RunWarmup loads them in the background).
static func theme_paths(theme_id: String) -> Array[String]:
	var t := short(theme_id)
	var key := "paths:" + t
	if _cache.has(key):
		return _cache[key]
	var result: Array[String] = []
	var kit := KIT + t + "/"
	if t == "arcane":
		result.append_array([kit + "floor_variants.png", kit + "floor_decals.png"])
	else:
		result.append(kit + "floor_and_decals.png")
	result.append_array([kit + "ornaments_2x2.png", kit + "small_props.png", kit + "pit_set.png"])
	for index in range(LIQUID_FRAMES):
		result.append(kit + "liquid_set_%02d.png" % index)
	for piece in WALL_PIECES:
		result.append(kit + "walls/" + piece + ".png")
	for prop_id in PROPS.get(t, []):
		result.append(kit + "props/" + prop_id + ".png")
	# Folder -> frame count (no file probing: listing a theme costs almost nothing).
	var folders := {}
	var anims: Dictionary = INTERACTABLE_ANIMS.get(t, {})
	for anim_path in anims:
		folders[PIXEL + "interactables/%s/%s" % [t, anim_path]] = int(anims[anim_path])
	folders[PIXEL + "interactables/stone/power_aura/loop"] = 4
	folders[PIXEL + "ambient/torch/" + t] = AMBIENT_FRAMES.torch
	folders[PIXEL + "ambient/exit_gate/" + t] = AMBIENT_FRAMES.exit_gate
	folders[PIXEL + "arena/%s/centrepiece" % t] = AMBIENT_FRAMES.centrepiece
	folders[PIXEL + "arena/%s/torch_lit" % t] = AMBIENT_FRAMES.torch_lit
	var particle := {"stone": "dust", "arcane": "sparkle", "forged": "ember", "root": "firefly"}
	folders[PIXEL + "ambient/particles/" + String(particle.get(t, "dust"))] = AMBIENT_FRAMES.particles
	for folder in folders:
		for index in range(int(folders[folder])):
			result.append("%s/%02d.png" % [folder, index])
	result.append_array([PIXEL + "ambient/light_glow.png", PIXEL + "ambient/fog_tile_glow.png", PIXEL + "arena/%s/arena_decal_light.png" % t])
	_cache[key] = result
	return result


static func frames(path_dir: String, count: int) -> Array[Texture2D]:
	var result: Array[Texture2D] = []
	for index in range(count):
		var texture := tex("%s/%02d.png" % [path_dir, index])
		if texture != null:
			result.append(texture)
	return result


## Every frame in a folder (00.png, 01.png, ... until one is missing).
static func anim(path_dir: String) -> Array[Texture2D]:
	var key := "anim:" + path_dir
	if _cache.has(key):
		return _cache[key]
	var result: Array[Texture2D] = []
	var known := _known_count(path_dir)
	for index in range(known if known > 0 else 32):
		var path := "%s/%02d.png" % [path_dir, index]
		if known <= 0 and not ResourceLoader.exists(path):
			break
		var texture := tex(path)
		if texture != null:
			result.append(texture)
	_cache[key] = result
	return result


## Frame count of a known animation folder (0 when unknown).
static func _known_count(path_dir: String) -> int:
	var rest := path_dir.trim_prefix(PIXEL)
	var parts := rest.split("/")
	if parts.size() >= 4 and parts[0] == "interactables":
		return int(INTERACTABLE_ANIMS.get(parts[1], {}).get(parts[2] + "/" + parts[3], 0))
	if parts.size() >= 3 and parts[0] == "ambient":
		return int(AMBIENT_FRAMES.get(parts[1], 0))
	if parts.size() >= 3 and parts[0] == "arena":
		return int(AMBIENT_FRAMES.get(parts[2], 0))
	return 0


# --- M1 tileset ---------------------------------------------------------------------------

## Floor tile `index` (0..7 variants, 8..15 decals) as a texture and its source rect.
static func floor_tile(theme_id: String, index: int) -> Array:
	var t := short(theme_id)
	if t == "arcane":
		var file := "floor_variants.png" if index < 8 else "floor_decals.png"
		return [tex(KIT + "arcane/" + file), Rect2((index % 8) * 32, 0, 32, 32)]
	return [tex(KIT + t + "/floor_and_decals.png"), Rect2(index * 32, 0, 32, 32)]


## 2x2 ornament quarter: set 0 or 1, quarter 0 TL, 1 TR, 2 BL, 3 BR.
static func ornament(theme_id: String) -> Texture2D:
	return tex(KIT + short(theme_id) + "/ornaments_2x2.png")


static func small_props(theme_id: String) -> Texture2D:
	return tex(KIT + short(theme_id) + "/small_props.png")


static func wall(theme_id: String, piece: String) -> Texture2D:
	return tex(KIT + short(theme_id) + "/walls/" + piece + ".png")


static func pit_set(theme_id: String) -> Texture2D:
	return tex(KIT + short(theme_id) + "/pit_set.png")


static func liquid_set(theme_id: String, frame: int) -> Texture2D:
	return tex(KIT + short(theme_id) + "/liquid_set_%02d.png" % posmod(frame, LIQUID_FRAMES))


static func prop(theme_id: String, prop_id: String) -> Texture2D:
	return tex(KIT + short(theme_id) + "/props/" + prop_id + ".png")


## Footprint of a large prop in cells: image width / 32 by 1 row.
static func prop_footprint(theme_id: String, prop_id: String) -> Vector2i:
	var texture := prop(theme_id, prop_id)
	if texture == null:
		return Vector2i(2, 1)
	return Vector2i(maxi(1, roundi(texture.get_width() / 32.0)), 1)


## 9-piece source rect for a cell of a pit or liquid area: neighbours decide edge or corner.
## same(dx, dy) -> bool says whether the neighbour cell is part of the same area.
static func nine_rect(same: Callable) -> Rect2:
	var left := not bool(same.call(-1, 0))
	var right := not bool(same.call(1, 0))
	var up := not bool(same.call(0, -1))
	var down := not bool(same.call(0, 1))
	var column := 0 if left and not right else (2 if right and not left else 1)
	var row := 0 if up and not down else (2 if down and not up else 1)
	return Rect2(column * 32, row * 32, 32, 32)


# --- M2 interactables ---------------------------------------------------------------------

static func interactable(theme_id: String, object: String, animation: String) -> Array[Texture2D]:
	return anim(PIXEL + "interactables/%s/%s/%s" % [short(theme_id), object, animation])


# --- M3 ambient ---------------------------------------------------------------------------

static func torch(theme_id: String) -> Array[Texture2D]:
	return anim(PIXEL + "ambient/torch/" + short(theme_id))


static func exit_gate(theme_id: String) -> Array[Texture2D]:
	return anim(PIXEL + "ambient/exit_gate/" + short(theme_id))


static func particle(kind: String) -> Array[Texture2D]:
	return anim(PIXEL + "ambient/particles/" + kind)


static func light_glow() -> Texture2D:
	return tex(PIXEL + "ambient/light_glow.png")


static func fog() -> Texture2D:
	return tex(PIXEL + "ambient/fog_tile_glow.png")


# --- M4 arenas ----------------------------------------------------------------------------

static func centrepiece(theme_id: String) -> Array[Texture2D]:
	return anim(PIXEL + "arena/%s/centrepiece" % short(theme_id))


static func arena_torch(theme_id: String) -> Array[Texture2D]:
	return anim(PIXEL + "arena/%s/torch_lit" % short(theme_id))


static func arena_decal(theme_id: String) -> Texture2D:
	return tex(PIXEL + "arena/%s/arena_decal_light.png" % short(theme_id))
