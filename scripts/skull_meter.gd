class_name SkullMeter
extends Control
## v0.8.2b difficulty skulls (spec F): always 5 slots, filled skulls for the rating and dim
## empty outlines for the rest. Skulls are drawn SKULL_PX UI px tall (at least 20), coloured
## by level: 1-2 pale, 3 orange, 4-5 red. Mystery cards show "?" in every slot.
## The "Difficulty" label sits next to it (built by M3Interface._skull_row).

const SLOTS := 5
## Drawn skull size (UI px) and the gap between slots.
const SKULL_PX := 22.0
const GAP := 3.0
## skull.png: the skull's opaque pixels are x 14..52, y 10..54 (44 px tall), centred here.
const SOURCE_REGION := Rect2(11, 10, 44, 44)
const PALE := Color("eadcc0")
const ORANGE := Color("f2a03d")
const RED := Color("ef5248")
const EMPTY := Color(0.62, 0.66, 0.72, 0.28)

var rating := 0
var mystery := false


static func level_color(value: int) -> Color:
	if value >= 4:
		return RED
	if value == 3:
		return ORANGE
	return PALE


static func width() -> float:
	return SLOTS * SKULL_PX + (SLOTS - 1) * GAP


func setup(value: int, is_mystery: bool) -> void:
	rating = clampi(value, 0, SLOTS)
	mystery = is_mystery
	custom_minimum_size = Vector2(width(), SKULL_PX)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text = ""
	queue_redraw()


## Filled slots shown (0 for a mystery card).
func filled() -> int:
	return 0 if mystery else rating


func _draw() -> void:
	var texture := UiIcons.texture(UiIcons.SKULL)
	var font := get_theme_default_font()
	var top := (size.y - SKULL_PX) * 0.5
	for index in range(SLOTS):
		var rect := Rect2(Vector2(index * (SKULL_PX + GAP), top), Vector2(SKULL_PX, SKULL_PX))
		if mystery:
			draw_rect(rect.grow(-1.0), Color(EMPTY, 0.5), false, 1.5)
			var text_size := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			draw_string(font, rect.position + Vector2((SKULL_PX - text_size.x) * 0.5, SKULL_PX * 0.5 + 6.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, M55UiKit.MUTED)
			continue
		var filled_slot := index < rating
		if texture == null:
			if filled_slot:
				draw_circle(rect.get_center(), SKULL_PX * 0.45, level_color(rating))
			else:
				draw_arc(rect.get_center(), SKULL_PX * 0.42, 0.0, TAU, 20, EMPTY, 1.5)
			continue
		if filled_slot:
			draw_texture_rect_region(texture, rect, SOURCE_REGION, level_color(rating))
		else:
			draw_texture_rect_region(texture, rect, SOURCE_REGION, EMPTY)
