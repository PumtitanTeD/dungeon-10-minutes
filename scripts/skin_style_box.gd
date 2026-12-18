class_name SkinStyleBox
extends StyleBox
## v0.8.1 UI skin: a 9-slice frame drawn from 2x art at half size (art_scale 0.5).
## Godot's StyleBoxTexture has no draw scale (UI art is drawn at 2x the on-screen size, and
## canvas_items stretch would show it at 2x), so this box does the 9-slice itself:
## - corners keep their exact pixels at one uniform scale (never squashed);
## - edges and the centre TILE at 1:1 art pixels (not stretched) on axes with tile_* on;
## - if the box is smaller than its two corners, the whole frame scales down evenly.
## slices() returns exactly what _draw() draws, so tests can check it without a renderer.
## Settings come from data/ui_skin/ui_skin_map.tres through UiSkin.

@export var texture: Texture2D
## 9-slice margins in art pixels.
@export var margin_left := 0.0
@export var margin_top := 0.0
@export var margin_right := 0.0
@export var margin_bottom := 0.0
## On-screen size per art pixel (0.5 for 2x art).
@export var art_scale := 0.5
@export var tile_horizontal := true
@export var tile_vertical := true
## Art pixels drawn outside the box on every side (card glow).
@export var expand := 0.0
@export var draw_center := true
@export var modulate_color := Color.WHITE


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var rid := texture.get_rid()
	for piece in slices(rect):
		RenderingServer.canvas_item_add_texture_rect_region(to_canvas_item, piece[0], rid, piece[1], modulate_color, false, true)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(expand * art_scale)


## Uniform scale used for this size: art_scale, or smaller when the corners would not fit.
func effective_scale(size: Vector2) -> float:
	var scale := art_scale
	if margin_left + margin_right > 0.0:
		scale = minf(scale, size.x / (margin_left + margin_right))
	if margin_top + margin_bottom > 0.0:
		scale = minf(scale, size.y / (margin_top + margin_bottom))
	return maxf(scale, 0.0)


## [[dest Rect2 (UI px), src Rect2 (art px)], ...] for a box drawn at `rect`.
func slices(rect: Rect2) -> Array:
	var result: Array = []
	if texture == null:
		return result
	var area := rect.grow(expand * art_scale)
	var scale := effective_scale(area.size)
	if scale <= 0.0:
		return result
	var tex := texture.get_size()
	var src_x := [0.0, margin_left, tex.x - margin_right]
	var src_w := [margin_left, tex.x - margin_left - margin_right, margin_right]
	var src_y := [0.0, margin_top, tex.y - margin_bottom]
	var src_h := [margin_top, tex.y - margin_top - margin_bottom, margin_bottom]
	var dest_w := [margin_left * scale, area.size.x - (margin_left + margin_right) * scale, margin_right * scale]
	var dest_h := [margin_top * scale, area.size.y - (margin_top + margin_bottom) * scale, margin_bottom * scale]
	var dest_x := [area.position.x, area.position.x + dest_w[0], area.end.x - dest_w[2]]
	var dest_y := [area.position.y, area.position.y + dest_h[0], area.end.y - dest_h[2]]
	for row in range(3):
		for column in range(3):
			if row == 1 and column == 1 and not draw_center:
				continue
			if src_w[column] <= 0.0 or src_h[row] <= 0.0 or dest_w[column] <= 0.0 or dest_h[row] <= 0.0:
				continue
			var xs := _axis(dest_x[column], dest_w[column], src_x[column], src_w[column], scale, column == 1 and tile_horizontal)
			var ys := _axis(dest_y[row], dest_h[row], src_y[row], src_h[row], scale, row == 1 and tile_vertical)
			for x in xs:
				for y in ys:
					result.append([Rect2(x[0], y[0], x[1], y[1]), Rect2(x[2], y[2], x[3], y[3])])
	return result


## Pieces along one axis: [dest_pos, dest_len, src_pos, src_len]. Tiled: whole art tiles at
## `scale`, the last one cut short (its source is cut the same, so nothing stretches).
static func _axis(dest_pos: float, dest_len: float, src_pos: float, src_len: float, scale: float, tile: bool) -> Array:
	if not tile:
		return [[dest_pos, dest_len, src_pos, src_len]]
	var pieces: Array = []
	var step := src_len * scale
	if step <= 0.0:
		return pieces
	var offset := 0.0
	while dest_len - offset > 0.001:
		var length := minf(step, dest_len - offset)
		pieces.append([dest_pos + offset, length, src_pos, length / scale])
		offset += length
	return pieces
