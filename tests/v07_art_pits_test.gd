extends SceneTree
## v0.7 art import Batch 3: pit interior and pit top-edge tiles for all four themes.

const THEMES := ["stone_ruins", "arcane_ruins", "forged_remnants", "rootbound"]

var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func _run() -> void:
	for theme in THEMES:
		var interior := RoomTheme.pit_tile(theme, false)
		var edge := RoomTheme.pit_tile(theme, true)
		check(interior != null and interior.resource_path == "res://assets/environment/pit_%s.png" % theme and interior.get_size() == Vector2(32, 32), "%s pit interior is 32x32" % theme)
		check(edge != null and edge.resource_path == "res://assets/environment/pit_edge_%s.png" % theme and edge.get_size() == Vector2(32, 32), "%s pit edge is 32x32" % theme)
		var interior_image := interior.get_image()
		var edge_image := edge.get_image()
		check(not interior_image.detect_alpha() and not edge_image.detect_alpha(), "%s pit tiles are fully opaque" % theme)
		var seam := true
		for x in range(32):
			seam = seam and edge_image.get_pixel(x, 31).is_equal_approx(interior_image.get_pixel(x, 0))
		check(seam, "%s edge bottom row matches the interior top row" % theme)
	check(RoomTheme.pit_tile("unknown", false) == RoomTheme.pit_tile("stone_ruins", false), "unknown theme falls back to stone ruins pits")
	var source := FileAccess.get_file_as_string("res://scripts/room_visual_layer.gd")
	check(not source.contains("PIT_COLOR") and not source.contains("PIT_TILE"), "dark placeholder pit and atlas slot 16 are removed")

	# Edge on pit cells whose upper neighbour is not a pit (including the top row); interior elsewhere.
	var layer := RoomVisualLayer.new()
	root.add_child(layer)
	for theme in THEMES:
		layer.configure("floor", "pit", theme, 0)
		var layout: RoomLayout = layer.layout
		var pits := 0
		var correct := true
		var edges := 0
		for row in range(RoomLayout.ROWS):
			for column in range(RoomLayout.COLUMNS):
				var cell := Vector2i(column, row)
				if not layout.is_pit(cell):
					continue
				pits += 1
				var top_edge := not layout.is_pit(cell + Vector2i.UP)
				if top_edge:
					edges += 1
				correct = correct and layer.pit_texture_at(cell) == RoomTheme.pit_tile(theme, top_edge)
		check(pits > 0 and edges > 0 and edges < pits and correct, "%s: edge tile on %d top cells, interior on %d others" % [theme, edges, pits - edges])
	layer.queue_free()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)
