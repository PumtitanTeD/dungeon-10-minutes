class_name RoomLayout
extends RefCounted
## Parsed room grid: collision rectangles, spawn points and the A* grid used by enemies.

const COLUMNS := 25
const ROWS := 14
const CELL := 32
const ORIGIN := Vector2(80.0, 50.0)
const WALKABLE := [".", "P", "E", "s", "h"]
## Physics layer bit for pits: bodies collide with it, projectiles never query it.
const PIT_LAYER := 8

var id := "open"
var variant := 0
var cells: Array[String] = []
## v0.8.4: cells blocked by map objects (props, breakables until broken, a crumbled floor).
var blocked: Dictionary = {}
## Bumped whenever `blocked` changes (enemy flow field and A* rebuild).
var revision := 0
var _astar: AStarGrid2D


static func from_definition(definition: RoomLayoutDefinition, variant_index := 0) -> RoomLayout:
	var layout := RoomLayout.new()
	layout.id = definition.id if definition != null else "open"
	layout.variant = variant_index
	var rows := definition.grid(variant_index) if definition != null else PackedStringArray()
	for row in range(ROWS):
		var text := String(rows[row]) if row < rows.size() else ""
		for column in range(COLUMNS):
			layout.cells.append(text[column] if column < text.length() else ".")
	return layout


func code(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= COLUMNS or cell.y >= ROWS:
		return "#"
	return cells[cell.y * COLUMNS + cell.x]


func is_walkable(cell: Vector2i) -> bool:
	return code(cell) in WALKABLE and not blocked.has(cell)


## v0.8.4: blocks or frees a cell for movement and pathing.
func set_blocked(cell: Vector2i, value: bool) -> void:
	if value == blocked.has(cell):
		return
	if value:
		blocked[cell] = true
	else:
		blocked.erase(cell)
	revision += 1
	_astar = null


func is_wall(cell: Vector2i) -> bool:
	return code(cell) == "#"


func is_pit(cell: Vector2i) -> bool:
	return code(cell) == "o"


func is_liquid(cell: Vector2i) -> bool:
	return code(cell) == "~"


func is_centrepiece(cell: Vector2i) -> bool:
	return code(cell) == "C"


static func world_to_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - ORIGIN.x) / CELL), floori((point.y - ORIGIN.y) / CELL))


static func cell_center(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell) * CELL + Vector2.ONE * CELL * 0.5


func find_cells(marker: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for index in range(cells.size()):
		if cells[index] == marker:
			result.append(Vector2i(index % COLUMNS, index / COLUMNS))
	return result


func player_spawn() -> Vector2:
	var found := find_cells("P")
	return cell_center(found[0]) if not found.is_empty() else Vector2(130, 270)


func exit_position() -> Vector2:
	var found := find_cells("E")
	return cell_center(found[0]) if not found.is_empty() else Vector2(834, 270)


func spawn_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for cell in find_cells("s"):
		result.append(cell_center(cell))
	return result


## Greedy merge of matching cells into as few rectangles as practical (rows first, then down).
func merged_rects(marker: String) -> Array[Rect2i]:
	var used := {}
	var rects: Array[Rect2i] = []
	for row in range(ROWS):
		for column in range(COLUMNS):
			var start := Vector2i(column, row)
			if used.has(start) or code(start) != marker:
				continue
			var width := 1
			while column + width < COLUMNS and code(Vector2i(column + width, row)) == marker and not used.has(Vector2i(column + width, row)):
				width += 1
			var height := 1
			var can_grow := true
			while can_grow and row + height < ROWS:
				for x in range(column, column + width):
					var cell := Vector2i(x, row + height)
					if code(cell) != marker or used.has(cell):
						can_grow = false
						break
				if can_grow:
					height += 1
			for y in range(row, row + height):
				for x in range(column, column + width):
					used[Vector2i(x, y)] = true
			rects.append(Rect2i(column, row, width, height))
	return rects


static func cell_rect_to_world(rect: Rect2i) -> Rect2:
	return Rect2(ORIGIN + Vector2(rect.position) * CELL, Vector2(rect.size) * CELL)


func astar() -> AStarGrid2D:
	if _astar == null:
		_astar = AStarGrid2D.new()
		_astar.region = Rect2i(0, 0, COLUMNS, ROWS)
		_astar.cell_size = Vector2(CELL, CELL)
		_astar.offset = ORIGIN + Vector2.ONE * CELL * 0.5
		# Diagonal steps only when both side cells are open.
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_astar.update()
		for row in range(ROWS):
			for column in range(COLUMNS):
				var cell := Vector2i(column, row)
				_astar.set_point_solid(cell, not is_walkable(cell))
	return _astar


## World-space path between two points (walls and pits are solid). Empty when unreachable.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var grid := astar()
	var start := _nearest_walkable(world_to_cell(from))
	var goal := _nearest_walkable(world_to_cell(to))
	if start.x < 0 or goal.x < 0:
		return PackedVector2Array()
	return grid.get_point_path(start, goal)


func _nearest_walkable(cell: Vector2i) -> Vector2i:
	cell = Vector2i(clampi(cell.x, 0, COLUMNS - 1), clampi(cell.y, 0, ROWS - 1))
	if is_walkable(cell):
		return cell
	for radius in range(1, 4):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var candidate := cell + Vector2i(dx, dy)
				if is_walkable(candidate):
					return candidate
	return Vector2i(-1, -1)
