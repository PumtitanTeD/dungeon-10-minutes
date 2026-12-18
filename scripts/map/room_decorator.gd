class_name RoomDecorator
extends RefCounted
## v0.8.4 decoration pass (spec A, B): a seeded, pure-data plan for one room. It never changes
## the layout grid; things that block movement go into plan.blocked (RoomLayout.blocked).
## Rules: nothing on P, E or s cells; no hazard (or breakable) within map.safe_cells cells of P;
## blockers stay off the P->E and P->s paths, keep every floor cell reachable and keep the
## 3-cell corridor rule; projectile blockers stay off rows 5-7 (the P->E lane, owner 0.8.4).
## Rest, Shop and Event rooms get decor and lights only; boss arenas get no hazards.

const FIGHT_ROOMS := ["combat", "elite", "challenge", "treasure"]
const DECOR_ONLY := ["rest", "shop", "event"]
const BOSS_ROOMS := ["mini_boss", "final_boss"]
const LANE_ROWS := [5, 6, 7]
const DESTRUCTIBLE := {"stone": "urn", "arcane": "crystal_cluster", "forged": "crate", "root": "hollow_log"}
const GIMMICKS := {
	"stone": ["crumbling_floor", "dart_plate", "rune_statue"],
	"arcane": ["teleport_pad", "mana_pool", "crystal_turret"],
	"forged": ["conveyor", "steam_vent", "explosive_barrel"],
	"root": ["tall_grass", "healing_mushroom", "spore_pod"],
}
## Gimmicks that block movement and shots (wall layer) until broken.
const SOLID_GIMMICKS := ["rune_statue", "crystal_turret", "explosive_barrel", "spore_pod"]
## Footprint (cells) of solid gimmicks; rune statue art is 64 px wide.
const SOLID_SIZE := {"rune_statue": Vector2i(2, 1)}
## What an "h" layout cell becomes per theme (lane gimmick).
const LANE_GIMMICK := {"stone": "dart_plate", "arcane": "teleport_pad", "forged": "conveyor", "root": "tall_grass"}
const DIRS4 := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var layout: RoomLayout
var theme := "stone"
var theme_id := "stone_ruins"
var room_type := "combat"
var rng := RandomNumberGenerator.new()
var config: MapConfig
var plan := {}
## Cells that must stay free of everything placed (P, E, s, exit gate area).
var _reserved := {}
## Cells on the P->E and P->s paths.
var _path := {}
## Cells taken by any placement (floor gimmicks, props, ornaments...).
var _taken := {}
var _p := Vector2i.ZERO


static func decorate(room_layout: RoomLayout, theme_value: String, type_value: String, seed_value: int) -> Dictionary:
	var decorator := RoomDecorator.new()
	return decorator.build(room_layout, theme_value, type_value, seed_value)


func build(room_layout: RoomLayout, theme_value: String, type_value: String, seed_value: int) -> Dictionary:
	layout = room_layout
	theme_id = theme_value
	theme = MapKit.short(theme_value)
	room_type = type_value
	rng.seed = seed_value
	config = GameData.map_config()
	plan = {
		"seed": seed_value, "theme": theme_id, "room_type": room_type,
		"floor": PackedInt32Array(), "flip": PackedByteArray(),
		"ornaments": [], "small_props": [], "props": [], "destructibles": [], "gimmicks": [],
		"torches": [], "face_deco": {}, "blocked": {}, "hazard_cells": {},
	}
	var p_cells := layout.find_cells("P")
	_p = p_cells[0] if not p_cells.is_empty() else Vector2i(1, 6)
	for marker in ["P", "E", "s"]:
		for cell in layout.find_cells(marker):
			_reserved[cell] = true
	for cell in layout.find_cells("E"):
		# The exit gate art covers 3x3 cells around E.
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				_reserved[cell + Vector2i(dx, dy)] = true
	_init_grids()
	for cell in _reserved:
		_set_flag(cell, 1)
	_compute_paths()
	_floor()
	_wall_faces()
	var arena := layout.id.begins_with("arena_")
	_ornaments(0 if arena else config.int_value("ornaments_max"))
	_small_props(config.int_value("small_props_max") / (2 if arena else 1))
	# Rooms built without a type (tests, menus, review tools) get no blocking props.
	if not arena and room_type != "":
		_props(config.int_value("props_max") if room_type not in BOSS_ROOMS else 0)
	if room_type in FIGHT_ROOMS and not arena:
		_lane_gimmicks()
		_destructibles()
		_gimmicks()
	return plan


# --- helpers -----------------------------------------------------------------------------
# The checks run on packed grids (open cells, flags) so a room decorates in a few ms.

const W := RoomLayout.COLUMNS
const H := RoomLayout.ROWS
## 1 = walkable and not blocked by a placement.
var _open := PackedByteArray()
## Bit flags per cell: 1 reserved (P, E, s, exit gate), 2 path, 4 taken.
var _flags := PackedByteArray()
## Every cell index in a seeded order (shuffled once per room).
var _order := PackedInt32Array()
var _safe_reach := 3


func _init_grids() -> void:
	_open.resize(W * H)
	_flags.resize(W * H)
	_order.resize(W * H)
	for index in range(W * H):
		_open[index] = 1 if layout.is_walkable(Vector2i(index % W, index / W)) else 0
		_flags[index] = 0
		_order[index] = index
	for index in range(W * H - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var temp := _order[index]
		_order[index] = _order[other]
		_order[other] = temp
	_safe_reach = config.int_value("safe_cells")


static func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < W and cell.y < H


func _flag(cell: Vector2i, bit: int) -> bool:
	return _inside(cell) and (_flags[cell.y * W + cell.x] & bit) != 0


func _set_flag(cell: Vector2i, bit: int) -> void:
	if _inside(cell):
		_flags[cell.y * W + cell.x] |= bit


func _take(cell: Vector2i) -> void:
	_set_flag(cell, 4)
	_taken[cell] = true


func _floorish(cell: Vector2i) -> bool:
	return layout.is_walkable(cell)


func _free(cell: Vector2i) -> bool:
	if not _inside(cell):
		return false
	var index := cell.y * W + cell.x
	return _open[index] == 1 and (_flags[index] & 5) == 0


func _near_p(cell: Vector2i) -> bool:
	return absi(cell.x - _p.x) <= _safe_reach and absi(cell.y - _p.y) <= _safe_reach


func _walkable_now(cell: Vector2i) -> bool:
	return _inside(cell) and _open[cell.y * W + cell.x] == 1


func _compute_paths() -> void:
	var parent := {_p: _p}
	var queue: Array[Vector2i] = [_p]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for step in DIRS4:
			var next: Vector2i = cell + step
			if not parent.has(next) and layout.is_walkable(next):
				parent[next] = cell
				queue.append(next)
	var goals: Array[Vector2i] = layout.find_cells("E")
	goals.append_array(layout.find_cells("s"))
	for goal in goals:
		var cell: Vector2i = goal
		while parent.has(cell) and cell != _p:
			_path[cell] = true
			_set_flag(cell, 2)
			cell = parent[cell]
		_path[_p] = true
		_set_flag(_p, 2)


## Every walkable cell near `cells` still sits inside a 3x3 open block (corridor rule) and every
## open cell is reachable from P. Blockers are tested before they are committed.
func _can_block(cells: Array) -> bool:
	for cell in cells:
		if not _free(cell) or _flag(cell, 2):
			return false
	for cell in cells:
		_open[cell.y * W + cell.x] = 0
	var ok := _corridors_ok(cells) and _reachable_ok()
	if ok:
		for cell in cells:
			plan.blocked[cell] = true
	else:
		for cell in cells:
			_open[cell.y * W + cell.x] = 1
	return ok


func _corridors_ok(cells: Array) -> bool:
	var checked := {}
	for cell in cells:
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var near: Vector2i = cell + Vector2i(dx, dy)
				if checked.has(near) or not _walkable_now(near):
					continue
				checked[near] = true
				if not covered(near):
					return false
	return true


## True when `cell` lies in some 3x3 block of open cells (same rule as tests/v07_phaseB_test.gd).
func covered(cell: Vector2i) -> bool:
	for y0 in range(cell.y - 2, cell.y + 1):
		if y0 < 0 or y0 + 2 >= H:
			continue
		for x0 in range(cell.x - 2, cell.x + 1):
			if x0 < 0 or x0 + 2 >= W:
				continue
			var base := y0 * W + x0
			if _open[base] + _open[base + 1] + _open[base + 2] + _open[base + W] + _open[base + W + 1] + _open[base + W + 2] + _open[base + 2 * W] + _open[base + 2 * W + 1] + _open[base + 2 * W + 2] == 9:
				return true
	return false


func _reachable_ok() -> bool:
	var seen := PackedByteArray()
	seen.resize(W * H)
	var queue := PackedInt32Array()
	queue.resize(W * H)
	var start := _p.y * W + _p.x
	seen[start] = 1
	queue[0] = start
	var head := 0
	var tail := 1
	var reached := 1
	while head < tail:
		var index := queue[head]
		head += 1
		var x := index % W
		var y := index / W
		for next in [index - 1 if x > 0 else -1, index + 1 if x < W - 1 else -1, index - W if y > 0 else -1, index + W if y < H - 1 else -1]:
			if next >= 0 and seen[next] == 0 and _open[next] == 1:
				seen[next] = 1
				queue[tail] = next
				tail += 1
				reached += 1
	var open_total := 0
	for value in _open:
		open_total += value
	return reached == open_total


## Cells passing `filter`, in this room's seeded order from a random starting point.
func _random_cells(filter: Callable) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var total := _order.size()
	var offset := rng.randi_range(0, total - 1)
	for step in range(total):
		var index := _order[(offset + step) % total]
		var cell := Vector2i(index % W, index / W)
		if filter.call(cell):
			result.append(cell)
	return result


# --- look ----------------------------------------------------------------------------------

## Floor: 8 variants with a fixed seed per room, random flips (and 90 degree turns where the
## art allows it), plus map.decals_min..max decal tiles on non-path cells.
func _floor() -> void:
	var total := RoomLayout.COLUMNS * RoomLayout.ROWS
	var floor_tiles := PackedInt32Array()
	floor_tiles.resize(total)
	var flips := PackedByteArray()
	flips.resize(total)
	var rotates := bool(MapKit.FLOOR_ROTATES.get(theme, false))
	for index in range(total):
		# Variant 0 is the plain base; the others add detail.
		floor_tiles[index] = 0 if rng.randf() < 0.35 else rng.randi_range(1, 7)
		var flags := 1 if rng.randf() < 0.5 else 0
		if rotates:
			flags |= (rng.randi_range(0, 3) << 2) | (2 if rng.randf() < 0.5 else 0)
		flips[index] = flags
	var decals := rng.randi_range(config.int_value("decals_min"), maxi(config.int_value("decals_min"), config.int_value("decals_max")))
	for cell in _random_cells(func(c: Vector2i) -> bool: return _floorish(c) and not _path.has(c) and not _reserved.has(c)):
		if decals <= 0:
			break
		floor_tiles[cell.y * RoomLayout.COLUMNS + cell.x] = 8 + rng.randi_range(0, 7)
		decals -= 1
	plan.floor = floor_tiles
	plan.flip = flips


## Wall faces with floor to the south: some decorated, map.torches of them with a torch.
## Face cells use the extended grid (row -1 is the outer top wall).
func _wall_faces() -> void:
	var faces: Array[Vector2i] = []
	for row in range(-1, RoomLayout.ROWS):
		for column in range(0, RoomLayout.COLUMNS):
			var cell := Vector2i(column, row)
			if is_wall_ext(cell) and not is_wall_ext(cell + Vector2i.DOWN) and _in_room(cell + Vector2i.DOWN):
				faces.append(cell)
	var chance := config.value("face_deco_chance")
	for cell in faces:
		if rng.randf() < chance:
			plan.face_deco[cell] = rng.randi_range(1, 6)
	# Torches: spread along the faces (at least 4 columns apart), outer top wall first.
	var wanted := config.int_value("torches")
	var candidates := faces.duplicate()
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var picked: Array[Vector2i] = []
	if wanted > 0 and not candidates.is_empty():
		var top: Array[Vector2i] = []
		for cell in candidates:
			if cell.y == -1 and cell.x >= 2 and cell.x <= RoomLayout.COLUMNS - 3 and absi(cell.x - 12) > 1:
				top.append(cell)
		var step := maxf(1.0, float(top.size()) / float(wanted))
		var offset := rng.randf_range(0.0, step * 0.5)
		for index in range(wanted):
			var at := int(offset + index * step)
			if at < top.size():
				picked.append(top[at])
	for cell in picked:
		plan.torches.append(cell)
		plan.face_deco.erase(cell)


static func _in_room(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < RoomLayout.COLUMNS and cell.y < RoomLayout.ROWS


## Wall test on the extended grid: everything outside the room is wall.
func is_wall_ext(cell: Vector2i) -> bool:
	return not _in_room(cell) or layout.is_wall(cell)


func _ornaments(count: int) -> void:
	if count <= 0:
		return
	var placed := 0
	for cell in _random_cells(func(c: Vector2i) -> bool: return _free(c)):
		if placed >= count:
			break
		var cells := [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]
		var ok := true
		for c in cells:
			ok = ok and _free(c) and not layout.is_pit(c)
		if not ok:
			continue
		for c in cells:
			_take(c)
		plan.ornaments.append({"cell": cell, "set": rng.randi_range(0, 1)})
		placed += 1


func _small_props(count: int) -> void:
	var placed := 0
	for cell in _random_cells(func(c: Vector2i) -> bool: return _free(c) and not _path.has(c)):
		if placed >= count:
			break
		# Prefer cells next to a wall.
		var near_wall := false
		for step in DIRS4:
			near_wall = near_wall or is_wall_ext(cell + step)
		if not near_wall and rng.randf() < 0.7:
			continue
		_take(cell)
		plan.small_props.append({"cell": cell, "index": rng.randi_range(0, MapKit.SMALL_PROP_PIECES - 1)})
		placed += 1


## Large props: blocking ones (MapKit.BLOCKING_PROPS) stop movement on their footprint (bottom
## cell row of the image); flat ones (v0.8.5b) are walked over and only keep the cells free.
func _props(count: int) -> void:
	if count <= 0:
		return
	var ids: Array = MapKit.PROPS.get(theme, [])
	var placed := 0
	for cell in _random_cells(func(c: Vector2i) -> bool: return _free(c) and not _path.has(c) and not _near_p(c)):
		if placed >= count:
			break
		var prop_id := String(ids[rng.randi_range(0, ids.size() - 1)])
		var size := MapKit.prop_footprint(theme_id, prop_id)
		var cells := []
		for dx in range(size.x):
			cells.append(cell + Vector2i(dx, 0))
		var solid := prop_id in MapKit.BLOCKING_PROPS
		if solid and not _can_block(cells):
			continue
		var cells_free := true
		for c in cells:
			cells_free = cells_free and _free(c)
		if not cells_free:
			continue
		for c in cells:
			_take(c)
		plan.props.append({"id": prop_id, "cell": cell, "size": size, "solid": solid})
		placed += 1


# --- interactables -------------------------------------------------------------------------

## "h" layout cells: the theme's lane gimmick (never within map.safe_cells of P).
func _lane_gimmicks() -> void:
	var lane := String(LANE_GIMMICK.get(theme, ""))
	var cells := layout.find_cells("h")
	if cells.is_empty():
		return
	match lane:
		"teleport_pad":
			# Pads at the two ends of each row run of "h" cells.
			var runs := _row_runs(cells)
			for run: Array in runs:
				var a: Vector2i = run[0]
				var b: Vector2i = run[run.size() - 1]
				if run.size() >= 6 and _free(a) and _free(b) and not _near_p(a) and not _near_p(b):
					_take(a)
					_take(b)
					var pair: int = plan.gimmicks.size()
					plan.gimmicks.append({"kind": "teleport_pad", "cell": a, "pair": pair + 1})
					plan.gimmicks.append({"kind": "teleport_pad", "cell": b, "pair": pair})
		_:
			for cell in cells:
				if not _free(cell) or _near_p(cell):
					continue
				_take(cell)
				var entry := {"kind": lane, "cell": cell}
				if lane == "conveyor":
					entry["dir"] = _loop_dir(cell, cells)
				plan.gimmicks.append(entry)
				plan.hazard_cells[cell] = true


func _row_runs(cells: Array[Vector2i]) -> Array:
	var lookup := {}
	for cell in cells:
		lookup[cell] = true
	var runs := []
	var sorted := cells.duplicate()
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var current := []
	for cell in sorted:
		if not current.is_empty() and (cell.y != current[-1].y or cell.x != current[-1].x + 1):
			runs.append(current)
			current = []
		current.append(cell)
	if not current.is_empty():
		runs.append(current)
	return runs


## Conveyor direction: belts circulate clockwise around the room centre (lanes above the
## centre push east, below push west; vertical belts right of centre push south).
func _loop_dir(cell: Vector2i, cells: Array[Vector2i]) -> Vector2i:
	var horizontal := cells.has(cell + Vector2i.LEFT) or cells.has(cell + Vector2i.RIGHT)
	var vertical := cells.has(cell + Vector2i.UP) or cells.has(cell + Vector2i.DOWN)
	var centre := Vector2(RoomLayout.COLUMNS - 1, RoomLayout.ROWS - 1) * 0.5
	if horizontal and not vertical:
		return Vector2i.RIGHT if cell.y < centre.y else Vector2i.LEFT
	if vertical and not horizontal:
		return Vector2i.DOWN if cell.x > centre.x else Vector2i.UP
	# Corner of a loop: turn the way the loop goes.
	var dx := float(cell.x) - centre.x
	var dy := float(cell.y) - centre.y
	if dy < 0 and dx > 0:
		return Vector2i.DOWN
	if dy > 0 and dx < 0:
		return Vector2i.UP
	return Vector2i.RIGHT if dy < 0 else Vector2i.LEFT


## Breakable props: map.destructible_min..max, off rows 5-7, off paths, never closing a corridor.
func _destructibles() -> void:
	var wanted := rng.randi_range(config.int_value("destructible_min"), maxi(config.int_value("destructible_min"), config.int_value("destructible_max")))
	var kind := String(DESTRUCTIBLE.get(theme, "urn"))
	for cell in _random_cells(func(c: Vector2i) -> bool: return _free(c) and not _path.has(c) and not _near_p(c) and c.y not in LANE_ROWS):
		if plan.destructibles.size() >= wanted:
			break
		if _can_block([cell]):
			_take(cell)
			plan.destructibles.append({"kind": kind, "cell": cell})


## map.gimmick_min..max theme gimmicks on top of the lane cells.
func _gimmicks() -> void:
	var wanted := rng.randi_range(config.int_value("gimmick_min"), maxi(config.int_value("gimmick_min"), config.int_value("gimmick_max")))
	var kinds: Array = GIMMICKS.get(theme, [])
	var attempts := 0
	var placed := 0
	while placed < wanted and attempts < wanted * 6:
		attempts += 1
		var kind := String(kinds[rng.randi_range(0, kinds.size() - 1)])
		if _place_gimmick(kind):
			placed += 1


func _hazard_ok(cell: Vector2i) -> bool:
	return _free(cell) and not _near_p(cell) and not _flag(cell, 2)


func _place_gimmick(kind: String) -> bool:
	match kind:
		"teleport_pad":
			var first := Vector2i(-1, -1)
			for cell in _random_cells(_hazard_ok):
				if first.x < 0:
					first = cell
					continue
				if absi(cell.x - first.x) + absi(cell.y - first.y) >= 10:
					_take(first)
					_take(cell)
					var pair: int = plan.gimmicks.size()
					plan.gimmicks.append({"kind": kind, "cell": first, "pair": pair + 1})
					plan.gimmicks.append({"kind": kind, "cell": cell, "pair": pair})
					return true
			return false
		"mana_pool":
			for cell in _random_cells(_hazard_ok):
				var cells := []
				for dy in range(2):
					for dx in range(3):
						cells.append(cell + Vector2i(dx, dy))
				var ok := true
				for c in cells:
					ok = ok and _hazard_ok(c)
				if ok:
					for c in cells:
						_take(c)
					plan.gimmicks.append({"kind": kind, "cell": cell, "size": Vector2i(3, 2)})
					return true
			return false
		"tall_grass":
			return _grass_patch()
		"conveyor":
			for cell in _random_cells(_hazard_ok):
				var dir: Vector2i = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP][rng.randi_range(0, 3)]
				var length := rng.randi_range(3, 5)
				var cells := []
				for index in range(length):
					cells.append(cell + dir * index)
				var ok := true
				for c in cells:
					ok = ok and _hazard_ok(c)
				if ok:
					for c in cells:
						_take(c)
						plan.gimmicks.append({"kind": kind, "cell": c, "dir": dir})
						plan.hazard_cells[c] = true
					return true
			return false
		_:
			if kind in SOLID_GIMMICKS:
				var size: Vector2i = SOLID_SIZE.get(kind, Vector2i.ONE)
				for cell in _random_cells(func(c: Vector2i) -> bool: return _hazard_ok(c) and c.y not in LANE_ROWS):
					var cells := []
					for dx in range(size.x):
						cells.append(cell + Vector2i(dx, 0))
					if _can_block(cells):
						for c in cells:
							_take(c)
						plan.gimmicks.append({"kind": kind, "cell": cell, "size": size})
						return true
				return false
			# One-cell floor gimmicks: crumbling floor, dart plate, steam vent, healing mushroom.
			for cell in _random_cells(_hazard_ok):
				_take(cell)
				var entry := {"kind": kind, "cell": cell}
				plan.gimmicks.append(entry)
				plan.hazard_cells[cell] = true
				return true
			return false


## A patch of map.grass_patch_min..max connected cells.
func _grass_patch() -> bool:
	var size := rng.randi_range(config.int_value("grass_patch_min"), maxi(config.int_value("grass_patch_min"), config.int_value("grass_patch_max")))
	for start in _random_cells(_hazard_ok):
		var patch: Array[Vector2i] = [start]
		var guard := 0
		while patch.size() < size and guard < 40:
			guard += 1
			var from: Vector2i = patch[rng.randi_range(0, patch.size() - 1)]
			var next: Vector2i = from + DIRS4[rng.randi_range(0, 3)]
			if not patch.has(next) and _hazard_ok(next):
				patch.append(next)
		if patch.size() < mini(size, 3):
			continue
		for cell in patch:
			_take(cell)
			plan.gimmicks.append({"kind": "tall_grass", "cell": cell, "variant": rng.randi_range(1, 3)})
		return true
	return false
