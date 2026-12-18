class_name MapTorches
extends Node2D
## v0.8.4 wall torches (Batch M3) on wall faces. In boss arenas they start unlit and light one
## after another (Batch M4 torch_lit ignite frames, then the M3 flame loop): light_up().

signal all_lit

var theme_id := "stone_ruins"
var cells: Array = []
var arena := false
## Seconds since each torch was lit (-1 = unlit).
var lit_time: Array[float] = []
var _time := 0.0
var _frame := -1


func setup(theme_value: String, torch_cells: Array, is_arena: bool) -> void:
	theme_id = theme_value
	cells = torch_cells
	arena = is_arena
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 2
	lit_time.clear()
	for _cell in cells:
		lit_time.append(-1.0 if arena else 0.0)


## Torch position (world): the middle of the face of a wall cell (extended grid).
static func torch_point(cell: Vector2i) -> Vector2:
	return RoomLayout.ORIGIN + Vector2(cell.x * RoomLayout.CELL + 16.0, cell.y * RoomLayout.CELL + 2.0)


func points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for cell in cells:
		result.append(torch_point(cell))
	return result


func is_lit(index: int) -> bool:
	return index >= 0 and index < lit_time.size() and lit_time[index] >= 0.0


func lit_count() -> int:
	var count := 0
	for value in lit_time:
		count += int(value >= 0.0)
	return count


## Lights every torch, `step` seconds apart (arena entry). Emits all_lit at the end.
func light_up(step: float) -> void:
	for index in range(lit_time.size()):
		if step > 0.0 and is_inside_tree():
			await get_tree().create_timer(step, false).timeout
		if not is_instance_valid(self):
			return
		lit_time[index] = 0.0
		var lighting := get_tree().get_first_node_in_group("map_lighting") if is_inside_tree() else null
		if lighting != null:
			lighting.set_torch_lit(index, true)
		queue_redraw()
	all_lit.emit()


func _process(delta: float) -> void:
	_time += delta
	for index in range(lit_time.size()):
		if lit_time[index] >= 0.0:
			lit_time[index] += delta
	var frame := 0 if UiAnim.reduce_motion else int(_time * MapKit.ANIM_FPS)
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	var loop := MapKit.torch(theme_id)
	var ignite := MapKit.arena_torch(theme_id)
	for index in range(cells.size()):
		var at := torch_point(cells[index])
		var texture: Texture2D = null
		if lit_time[index] < 0.0:
			texture = ignite[0] if not ignite.is_empty() else null
		elif arena and lit_time[index] < ignite.size() / 12.0 and not ignite.is_empty():
			texture = ignite[mini(ignite.size() - 1, int(lit_time[index] * 12.0))]
		elif not loop.is_empty():
			texture = loop[(_frame + index * 2) % loop.size()] if not UiAnim.reduce_motion else loop[0]
		if texture != null:
			draw_texture(texture, at - Vector2(16, 40))
