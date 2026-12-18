class_name RoomVisualLayer
extends Node2D
## Draws one layer of the room from its RoomLayout grid (v0.8.4: the Batch M1 modular kit).
##   floor: 8 floor variants (seeded per room, flipped / turned where the art allows), decals,
##          2x2 ornaments, 9-piece pits and liquid (liquid centre animated over 4 frames).
##   walls: wall caps with edge and corner overlays picked from the 8 neighbours on an extended
##          grid (outside the room is wall), faces under walls with floor to the south (some
##          decorated), side pieces, pillar_2x2 on lone 2x2 blocks and decorative doors.
##   decor: small 1-cell props and large props (footprint = bottom cell row).
## The plan (RoomDecorator) comes from the Arena; without one the floor uses variant 0.

const BOUNDS := Rect2(80.0, 50.0, 800.0, 440.0)
const SIZE := Vector2(32, 32)
## Extended grid around the room (the outer walls): columns -3..27, rows -2..15.
const EXT_MIN := Vector2i(-3, -2)
const EXT_MAX := Vector2i(27, 15)
## Decorative doors (owner 0.8.4: the exit is the gate at E; doors are closed decoration).
const DOOR_COLUMN := 11

var layer_kind := "floor"
var template_id := "open"
var theme_id := "stone_ruins"
var visual_variant := 0
var layout: RoomLayout
var plan: Dictionary = {}
var _liquid: Node2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func configure(kind: String, template: String, theme: String, variant := 0, room_layout: RoomLayout = null) -> void:
	layer_kind = kind
	template_id = template
	theme_id = theme
	visual_variant = variant
	layout = room_layout if room_layout != null else RoomLayout.from_definition(GameData.layout(template), variant)
	if layer_kind == "floor":
		_ensure_liquid_layer()
	queue_redraw()


func _cell_pos(column: int, row: int) -> Vector2:
	return BOUNDS.position + Vector2(column * 32, row * 32)


func _in_room(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < RoomLayout.COLUMNS and cell.y < RoomLayout.ROWS


## Wall on the extended grid (outside the room is wall).
func is_wall_ext(cell: Vector2i) -> bool:
	return not _in_room(cell) or layout.is_wall(cell)


func _draw() -> void:
	if layout == null:
		return
	match layer_kind:
		"floor":
			_draw_floor()
		"walls":
			_draw_walls()
		"decor":
			_draw_decor()


# --- floor ----------------------------------------------------------------------------------

func floor_index(cell: Vector2i) -> int:
	var tiles: PackedInt32Array = plan.get("floor", PackedInt32Array())
	var index := cell.y * RoomLayout.COLUMNS + cell.x
	return tiles[index] if index < tiles.size() else 0


func _draw_floor() -> void:
	var tiles: PackedInt32Array = plan.get("floor", PackedInt32Array())
	var flips: PackedByteArray = plan.get("flip", PackedByteArray())
	for row in range(RoomLayout.ROWS):
		for column in range(RoomLayout.COLUMNS):
			var index := row * RoomLayout.COLUMNS + column
			var tile := tiles[index] if index < tiles.size() else 0
			var flags := flips[index] if index < flips.size() else 0
			var source: Array = MapKit.floor_tile(theme_id, tile)
			var at := _cell_pos(column, row)
			if source[0] == null:
				draw_rect(Rect2(at, SIZE), Color(0.2, 0.18, 0.16), true)
				continue
			var turn := float((flags >> 2) & 3) * PI * 0.5
			var flip := Vector2(-1.0 if flags & 1 else 1.0, -1.0 if flags & 2 else 1.0)
			if flags == 0:
				draw_texture_rect_region(source[0], Rect2(at, SIZE), source[1])
			else:
				draw_set_transform(at + SIZE * 0.5, turn, flip)
				draw_texture_rect_region(source[0], Rect2(-SIZE * 0.5, SIZE), source[1])
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ornament := MapKit.ornament(theme_id)
	if ornament != null:
		for entry: Dictionary in plan.get("ornaments", []):
			var base := _cell_pos(entry.cell.x, entry.cell.y)
			for quarter in range(4):
				var offset := Vector2(quarter % 2, quarter / 2) * 32.0
				draw_texture_rect_region(ornament, Rect2(base + offset, SIZE), Rect2((int(entry.set) * 4 + quarter) * 32, 0, 32, 32))
	var pit := MapKit.pit_set(theme_id)
	for row in range(RoomLayout.ROWS):
		for column in range(RoomLayout.COLUMNS):
			var cell := Vector2i(column, row)
			if layout.is_pit(cell):
				var rect := pit_rect_at(cell)
				if pit != null:
					draw_texture_rect_region(pit, Rect2(_cell_pos(column, row), SIZE), rect)
				else:
					draw_rect(Rect2(_cell_pos(column, row), SIZE), Color(0.02, 0.02, 0.03), true)


## 9-piece source rect of a pit cell (corners and edges where a neighbour is not a pit).
func pit_rect_at(cell: Vector2i) -> Rect2:
	return MapKit.nine_rect(func(dx: int, dy: int) -> bool: return layout.is_pit(cell + Vector2i(dx, dy)))


func liquid_rect_at(cell: Vector2i) -> Rect2:
	return MapKit.nine_rect(func(dx: int, dy: int) -> bool: return layout.is_liquid(cell + Vector2i(dx, dy)))


## Legacy (v0.7 Batch 3) pit tile kept for old callers; v0.8.4 draws the 9-piece pit set.
func pit_texture_at(cell: Vector2i) -> Texture2D:
	return RoomTheme.pit_tile(theme_id, not layout.is_pit(cell + Vector2i.UP))


func _ensure_liquid_layer() -> void:
	if _liquid == null:
		_liquid = LiquidLayer.new()
		_liquid.name = "Liquid"
		add_child(_liquid)
	_liquid.owner_layer = self
	_liquid.queue_redraw()


## Animated liquid (4 frames at MapKit.ANIM_FPS; frame 0 with Reduce motion).
class LiquidLayer:
	extends Node2D
	var owner_layer: RoomVisualLayer
	var _time := 0.0
	var _frame := -1

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_time += delta
		var frame := 0 if UiAnim.reduce_motion else int(_time * MapKit.ANIM_FPS) % MapKit.LIQUID_FRAMES
		if frame != _frame:
			_frame = frame
			queue_redraw()

	func _draw() -> void:
		if owner_layer == null or owner_layer.layout == null:
			return
		var layout := owner_layer.layout
		var texture := MapKit.liquid_set(owner_layer.theme_id, maxi(_frame, 0))
		for row in range(RoomLayout.ROWS):
			for column in range(RoomLayout.COLUMNS):
				var cell := Vector2i(column, row)
				if not layout.is_liquid(cell):
					continue
				var at := RoomLayout.ORIGIN + Vector2(cell) * RoomLayout.CELL
				if texture == null:
					draw_rect(Rect2(at, Vector2(32, 32)), Color(0.9, 0.4, 0.1), true)
				else:
					draw_texture_rect_region(texture, Rect2(at, Vector2(32, 32)), owner_layer.liquid_rect_at(cell))


# --- walls ----------------------------------------------------------------------------------

## Top-left cells of lone 2x2 wall blocks inside the room (drawn with pillar_2x2).
func pillar_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for row in range(RoomLayout.ROWS - 1):
		for column in range(RoomLayout.COLUMNS - 1):
			var cell := Vector2i(column, row)
			var block := [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]
			var solid := true
			for c in block:
				solid = solid and layout.is_wall(c)
			if not solid:
				continue
			var lone := true
			for dy in range(-1, 3):
				for dx in range(-1, 3):
					var near := cell + Vector2i(dx, dy)
					if near in block:
						continue
					lone = lone and _in_room(near) and not layout.is_wall(near)
			if lone:
				result.append(cell)
	return result


## Kit pieces for one wall cell: base piece then overlays (names in walls/<theme>/).
func wall_pieces(cell: Vector2i) -> Array[String]:
	var open_n := not is_wall_ext(cell + Vector2i.UP)
	var open_s := not is_wall_ext(cell + Vector2i.DOWN)
	var open_e := not is_wall_ext(cell + Vector2i.RIGHT)
	var open_w := not is_wall_ext(cell + Vector2i.LEFT)
	var pieces: Array[String] = []
	# Side pieces on the outer east / west walls next to the floor.
	if open_w and not _in_room(cell) and not open_n and not open_s:
		pieces.append("wall_side_E")
		open_w = false
	elif open_e and not _in_room(cell) and not open_n and not open_s:
		pieces.append("wall_side_W")
		open_e = false
	else:
		pieces.append("wall_top_fill")
	var used := {}
	for corner in [["NE", open_n, open_e], ["NW", open_n, open_w], ["SE", open_s, open_e], ["SW", open_s, open_w]]:
		if corner[1] and corner[2]:
			pieces.append("wall_top_corner_out_" + corner[0])
			used[corner[0][0]] = true
			used[corner[0][1]] = true
	for side in [["N", open_n], ["E", open_e], ["S", open_s], ["W", open_w]]:
		if side[1] and not used.has(side[0]):
			pieces.append("wall_top_edge_" + side[0])
	# Inner corners: both sides are wall but the diagonal is open.
	for corner in [["NE", Vector2i(1, -1)], ["NW", Vector2i(-1, -1)], ["SE", Vector2i(1, 1)], ["SW", Vector2i(-1, 1)]]:
		var d: Vector2i = corner[1]
		if is_wall_ext(cell + Vector2i(d.x, 0)) and is_wall_ext(cell + Vector2i(0, d.y)) and not is_wall_ext(cell + d):
			pieces.append("wall_top_corner_in_" + corner[0])
	return pieces


## A wall cell with open floor to the south shows a face (32x64, bottom on the cell's bottom).
func has_face(cell: Vector2i) -> bool:
	return is_wall_ext(cell) and _in_room(cell + Vector2i.DOWN) and not is_wall_ext(cell + Vector2i.DOWN)


## v0.8.5b: inner wall faces whose cell above is room floor (actors can stand behind them); the
## Arena draws them as Y-sorted sprites.
func sorted_faces() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var pillars := {}
	for cell in pillar_cells():
		for c in [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]:
			pillars[c] = true
	for row in range(RoomLayout.ROWS):
		for column in range(RoomLayout.COLUMNS):
			var cell := Vector2i(column, row)
			if not pillars.has(cell) and has_face(cell) and _in_room(cell + Vector2i.UP) and not is_wall_ext(cell + Vector2i.UP):
				result.append(cell)
	return result


func _draw_walls() -> void:
	var pillars := pillar_cells()
	var sorted := {}
	for cell in sorted_faces():
		sorted[cell] = true
	var pillar_skip := {}
	for cell in pillars:
		for c in [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]:
			pillar_skip[c] = true
	for row in range(EXT_MIN.y, EXT_MAX.y + 1):
		for column in range(EXT_MIN.x, EXT_MAX.x + 1):
			var cell := Vector2i(column, row)
			if not is_wall_ext(cell) or pillar_skip.has(cell):
				continue
			var at := _cell_pos(column, row)
			for piece in wall_pieces(cell):
				_wall_piece(piece, at)
	# Faces after caps (their top half overlaps the cap above).
	var face_deco: Dictionary = plan.get("face_deco", {})
	for row in range(EXT_MIN.y, RoomLayout.ROWS):
		for column in range(0, RoomLayout.COLUMNS):
			var cell := Vector2i(column, row)
			if pillar_skip.has(cell) or sorted.has(cell) or not has_face(cell):
				continue
			var piece := "wall_face"
			if face_deco.has(cell):
				piece = "wall_face_deco_%d" % int(face_deco[cell])
			var texture := MapKit.wall(theme_id, piece)
			if texture != null:
				draw_texture(texture, _cell_pos(column, row) + Vector2(0, -32))
	# Pillars are Y-sorted sprites in the Arena (v0.8.5b).
	# Decorative closed doors in the outer top and bottom walls (owner 0.8.4).
	var north := MapKit.wall(theme_id, "door_north")
	if north != null:
		draw_texture(north, _cell_pos(DOOR_COLUMN, 0) + Vector2(0, -64))
	var south := MapKit.wall(theme_id, "door_south")
	if south != null:
		draw_texture(south, _cell_pos(DOOR_COLUMN, RoomLayout.ROWS))


func _wall_piece(piece: String, at: Vector2) -> void:
	var texture := MapKit.wall(theme_id, piece)
	if texture != null:
		draw_texture(texture, at)
	elif piece == "wall_top_fill":
		draw_rect(Rect2(at, SIZE), Color(0.25, 0.23, 0.21), true)


# --- decor ----------------------------------------------------------------------------------

func _draw_decor() -> void:
	var small := MapKit.small_props(theme_id)
	if small != null:
		for entry: Dictionary in plan.get("small_props", []):
			draw_texture_rect_region(small, Rect2(_cell_pos(entry.cell.x, entry.cell.y), SIZE), Rect2(int(entry.index) * 32, 0, 32, 32))
	var props: Array = plan.get("props", []).duplicate()
	props.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cell.y < b.cell.y)
	for entry: Dictionary in props:
		# Blocking props are Y-sorted sprites in the Arena (v0.8.5b); flat ones stay here.
		if bool(entry.get("solid", true)):
			continue
		var texture := MapKit.prop(theme_id, String(entry.id))
		if texture == null:
			continue
		var size: Vector2i = entry.size
		var foot := _cell_pos(entry.cell.x, entry.cell.y + 1) + Vector2(size.x * 16.0, 0)
		draw_texture(texture, foot - Vector2(texture.get_width() * 0.5, texture.get_height()))
