class_name MapCentrepiece
extends Node2D
## v0.8.4 boss arena (Batch M4): the animated centrepiece at top-centre (owner 0.8.4) on the "C"
## cells of the arena layout, plus the large floor decal under the fight. The "C" cells block
## movement and shots (wall layer), so Ultimates can use the centrepiece as cover.

var theme_id := "stone_ruins"
var footprint := Rect2i()
var _time := 0.0
var _frame := -1
var _decal: Sprite2D


func setup(theme_value: String, layout: RoomLayout) -> void:
	theme_id = theme_value
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var cells := layout.find_cells("C")
	if not cells.is_empty():
		var low := cells[0]
		var high := cells[0]
		for cell in cells:
			low = Vector2i(mini(low.x, cell.x), mini(low.y, cell.y))
			high = Vector2i(maxi(high.x, cell.x), maxi(high.y, cell.y))
		footprint = Rect2i(low, high - low + Vector2i.ONE)
	# v0.8.5b Y-sort: sorts at the top of its footprint (see Arena.SORT_LEAD); drawing unchanged.
	position = Vector2(0.0, world_rect().position.y - 4.0)
	# Floor decal under the fight (below actors and the floor gimmicks).
	_decal = Sprite2D.new()
	_decal.name = "ArenaDecal"
	_decal.texture = MapKit.arena_decal(theme_id)
	_decal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_decal.position = RoomLayout.ORIGIN + Vector2(RoomLayout.COLUMNS, RoomLayout.ROWS) * RoomLayout.CELL * 0.5 + Vector2(0, 24) - position
	_decal.z_index = -1
	_decal.scale = Vector2.ONE * 0.78
	_decal.modulate.a = GameData.map_config().value("arena_decal_alpha")
	_decal.show_behind_parent = true
	add_child(_decal)


## World rect of the blocking footprint.
func world_rect() -> Rect2:
	return RoomLayout.cell_rect_to_world(footprint)


## Bottom-centre of the art (feet of the centrepiece).
func base_point() -> Vector2:
	var rect := world_rect()
	return Vector2(rect.get_center().x, rect.end.y)


func _process(delta: float) -> void:
	_time += delta
	var frame := 0 if UiAnim.reduce_motion else int(_time * 5.0)
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	draw_set_transform(-position)
	var frames := MapKit.centrepiece(theme_id)
	var rect := world_rect()
	if frames.is_empty():
		draw_rect(rect, Color(0.4, 0.35, 0.3), true)
		return
	var texture: Texture2D = frames[_frame % frames.size()] if _frame >= 0 else frames[0]
	var scale_value := GameData.map_config().value("arena_centre_scale")
	var size := texture.get_size() * scale_value
	# The art's bottom 64 px (scaled) is its footprint; align that to the "C" cells' bottom.
	var at := Vector2(rect.get_center().x - size.x * 0.5, rect.end.y - size.y + 6.0)
	draw_texture_rect(texture, Rect2(at, size), false)
