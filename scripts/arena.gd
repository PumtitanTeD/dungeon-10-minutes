extends Node2D
## Arena: outer walls plus a data-driven room layout (data/layouts). Walls and pillars stop
## bodies and projectiles; pits use their own physics layer so bodies stop but shots pass.

const INNER_BOUNDS := Rect2(80.0, 50.0, 800.0, 440.0)
const WALL_THICKNESS := 24.0
const VISUAL_LAYER := preload("res://scripts/room_visual_layer.gd")
## v0.8.5b Y-sort: a tall sprite sorts at the top of its blocking footprint minus this (px). An
## actor in front (feet on or below the footprint bottom) has its origin below that point and
## one behind (feet on or above the footprint top) above it, for every actor whose feet are
## SORT_LEAD..32 + SORT_LEAD px below its origin (heroes and enemies; bosses for 2-row blocks).
const SORT_LEAD := 4.0

var template_id := "open"
var theme_id := "stone_ruins"
var visual_variant := 0
var layout: RoomLayout
var _layers: Array[RoomVisualLayer] = []
var _inset_collisions: Node2D
var _pit_collisions: Node2D
## v0.8.4: liquid ("~", like pits) and the arena centrepiece ("C", like walls) and large props.
var _liquid_collisions: Node2D
var _centre_collisions: Node2D
var _prop_collisions: Node2D
## v0.8.4 decoration plan of the current room (RoomDecorator), map systems and lighting.
var plan: Dictionary = {}
var room_type := ""
var map_runtime: MapRuntime
var map_lighting: MapLighting
var _placeholder := false
var _ambient: Array[Sprite2D] = []
## v0.8.5b: pillars, blocking props and inner wall faces as Y-sorted sprites (actors walk behind
## their upper part and in front of their lower part).
var tall_sprites: Node2D
var _ambient_time := 0.0


func _ready() -> void:
	add_to_group("arena")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# v0.8.5b: the arena joins the world's Y-sort; the flat room layers stay under every actor.
	y_sort_enabled = true
	for kind in ["floor", "walls", "decor"]:
		var layer := VISUAL_LAYER.new() as RoomVisualLayer
		layer.name = kind.capitalize() + "Layer"
		layer.layer_kind = kind
		layer.z_index = -1
		add_child(layer)
		_layers.append(layer)
	tall_sprites = Node2D.new()
	tall_sprites.name = "TallSprites"
	tall_sprites.y_sort_enabled = true
	tall_sprites.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(tall_sprites)
	_inset_collisions = Node2D.new()
	_inset_collisions.name = "InsetCollisions"
	add_child(_inset_collisions)
	_pit_collisions = Node2D.new()
	_pit_collisions.name = "PitCollisions"
	add_child(_pit_collisions)
	for holder_name in ["LiquidCollisions", "CentrepieceCollisions", "PropCollisions"]:
		var holder := Node2D.new()
		holder.name = holder_name
		add_child(holder)
	_liquid_collisions = get_node("LiquidCollisions")
	_centre_collisions = get_node("CentrepieceCollisions")
	_prop_collisions = get_node("PropCollisions")
	map_runtime = MapRuntime.new()
	map_runtime.name = "MapRuntime"
	map_runtime.y_sort_enabled = true
	add_child(map_runtime)
	map_lighting = MapLighting.new()
	map_lighting.name = "MapLighting"
	add_child(map_lighting)
	_create_wall(Vector2(INNER_BOUNDS.position.x - WALL_THICKNESS * 0.5, INNER_BOUNDS.get_center().y), Vector2(WALL_THICKNESS, INNER_BOUNDS.size.y + WALL_THICKNESS * 2.0))
	_create_wall(Vector2(INNER_BOUNDS.end.x + WALL_THICKNESS * 0.5, INNER_BOUNDS.get_center().y), Vector2(WALL_THICKNESS, INNER_BOUNDS.size.y + WALL_THICKNESS * 2.0))
	_create_wall(Vector2(INNER_BOUNDS.get_center().x, INNER_BOUNDS.position.y - WALL_THICKNESS * 0.5), Vector2(INNER_BOUNDS.size.x, WALL_THICKNESS))
	_create_wall(Vector2(INNER_BOUNDS.get_center().x, INNER_BOUNDS.end.y + WALL_THICKNESS * 0.5), Vector2(INNER_BOUNDS.size.x, WALL_THICKNESS))
	for point in [Vector2(112, 112), Vector2(848, 112), Vector2(112, 432), Vector2(848, 432)]:
		var sprite := Sprite2D.new()
		sprite.position = point
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.z_index = -1
		sprite.modulate.a = 0.18
		add_child(sprite)
		_ambient.append(sprite)
	# Placeholder room until the controller applies a real one: no map art is drawn or loaded yet
	# (the run warm-up loads it in the background).
	_placeholder = true
	apply_room(template_id, theme_id)


func _process(delta: float) -> void:
	_ambient_time += delta
	for index in range(_ambient.size()):
		_ambient[index].modulate.a = 0.04 + 0.025 * sin(_ambient_time * 2.1 + index * 1.7)


func apply_template(value: String) -> void:
	apply_room(value, theme_id)


## room_type_value / seed_value (v0.8.4): the decoration pass. Combat-like rooms get breakables
## and gimmicks; "" (tests, menus) and Rest / Shop / Event get decor and lights only.
func apply_room(template: String, theme: String, variant := 0, room_type_value := "", seed_value := 0) -> void:
	var definition := GameData.layout(template)
	template_id = definition.id
	theme_id = theme if RoomTheme.ATLASES.has(theme) else "stone_ruins"
	visual_variant = posmod(variant, 3)
	room_type = room_type_value
	layout = RoomLayout.from_definition(definition, visual_variant)
	plan = RoomDecorator.decorate(layout, theme_id, room_type, seed_value if seed_value != 0 else hash([template_id, theme_id, visual_variant]))
	var placeholder := _placeholder
	_placeholder = false
	for layer in _layers:
		layer.plan = plan
		layer.visible = not placeholder
		layer.configure(layer.layer_kind, template_id, theme_id, visual_variant, layout)
	_rebuild_collisions(_inset_collisions, layout.merged_rects("#"), "InsetWall", 1)
	_rebuild_collisions(_pit_collisions, layout.merged_rects("o"), "Pit", RoomLayout.PIT_LAYER)
	_rebuild_collisions(_liquid_collisions, layout.merged_rects("~"), "Liquid", RoomLayout.PIT_LAYER)
	_rebuild_collisions(_centre_collisions, layout.merged_rects("C"), "Centrepiece", 1)
	var prop_rects: Array[Rect2i] = []
	for prop: Dictionary in plan.get("props", []):
		if bool(prop.get("solid", true)):
			prop_rects.append(Rect2i(prop.cell, prop.size))
	# Large props stop bodies on their footprint; shots pass (pit layer).
	_rebuild_collisions(_prop_collisions, prop_rects, "Prop", RoomLayout.PIT_LAYER)
	_rebuild_tall_sprites(placeholder)
	# Each theme uses its own exit gate art (the portal follows the room's theme).
	var portal := get_parent().get_node_or_null("ExitPortal") if get_parent() != null else null
	if portal != null and portal.has_method("set_theme"):
		portal.set_theme(theme_id)
	if placeholder:
		map_runtime.clear()
		map_lighting.clear()
		return
	map_runtime.build(layout, theme_id, room_type, plan)
	map_lighting.build(theme_id, light_sources(), int(plan.get("seed", 0)), template_id.begins_with("arena_"))
	for sprite in _ambient:
		var region := AtlasTexture.new()
		region.atlas = RoomTheme.atlas(theme_id)
		region.region = Rect2(14 * 32, 0, 32, 32)
		sprite.texture = region
		sprite.modulate = RoomTheme.light(theme_id)
		sprite.modulate.a = 0.04
		sprite.visible = layout.is_walkable(RoomLayout.world_to_cell(sprite.position))


func _rebuild_collisions(parent: Node2D, rects: Array[Rect2i], body_name: String, layer_bits: int) -> void:
	for body in parent.get_children():
		parent.remove_child(body)
		body.queue_free()
	for rect in rects:
		var world := RoomLayout.cell_rect_to_world(rect)
		var body := StaticBody2D.new()
		body.name = body_name
		body.collision_layer = layer_bits
		body.collision_mask = 0
		body.position = world.get_center()
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = world.size
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)


## v0.8.5b: one Sprite2D per pillar, blocking prop and inner wall face (a face whose cell above
## is room floor). Each is drawn exactly where the room layers drew it before; only its sort
## point moves (top of its footprint - SORT_LEAD).
func _rebuild_tall_sprites(placeholder: bool) -> void:
	for child in tall_sprites.get_children():
		tall_sprites.remove_child(child)
		child.queue_free()
	if placeholder or layout == null:
		return
	var walls: RoomVisualLayer = _layers[1]
	for cell in walls.pillar_cells():
		var at := RoomLayout.ORIGIN + Vector2(cell) * RoomLayout.CELL
		_add_tall("Pillar", MapKit.wall(theme_id, "pillar_2x2"), at + Vector2(0, -32), at.y, Vector2(64, 64), cell, Vector2i(2, 2))
	var face_deco: Dictionary = plan.get("face_deco", {})
	for cell in walls.sorted_faces():
		var piece := "wall_face_deco_%d" % int(face_deco[cell]) if face_deco.has(cell) else "wall_face"
		var at := RoomLayout.ORIGIN + Vector2(cell) * RoomLayout.CELL
		_add_tall("WallFace", MapKit.wall(theme_id, piece), at + Vector2(0, -32), at.y, Vector2(32, 32), cell, Vector2i.ONE)
	for prop: Dictionary in plan.get("props", []):
		if not bool(prop.get("solid", true)):
			continue
		var texture := MapKit.prop(theme_id, String(prop.id))
		if texture == null:
			continue
		var size: Vector2i = prop.size
		var top := RoomLayout.ORIGIN + Vector2(prop.cell) * RoomLayout.CELL
		var foot := top + Vector2(size.x * 16.0, 32.0)
		_add_tall("Prop_" + String(prop.id), texture, foot - Vector2(texture.get_width() * 0.5, texture.get_height()), top.y, Vector2(size) * 32.0, prop.cell, size)


func _add_tall(base_name: String, texture: Texture2D, draw_at: Vector2, footprint_top: float, fallback_size: Vector2, cell: Vector2i, footprint: Vector2i) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "%s_%d_%d" % [base_name, cell.x, cell.y]
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(draw_at.x, footprint_top - SORT_LEAD)
	sprite.offset = Vector2(0.0, draw_at.y - sprite.position.y)
	sprite.set_meta("cell", cell)
	sprite.set_meta("footprint", footprint)
	if texture != null:
		sprite.texture = texture
	else:
		var image := Image.create(int(fallback_size.x), int(fallback_size.y), false, Image.FORMAT_RGBA8)
		image.fill(Color(0.3, 0.28, 0.25))
		sprite.texture = ImageTexture.create_from_image(image)
		sprite.offset = Vector2(0.0, footprint_top - sprite.position.y)
	tall_sprites.add_child(sprite)


## Light sources in priority order (MapLighting keeps the first map.lights_cap - 1 after the hero).
func light_sources() -> Array:
	var sources: Array = []
	var exit_cells := layout.find_cells("E")
	if not exit_cells.is_empty():
		sources.append({"pos": RoomLayout.cell_center(exit_cells[0]) + Vector2(0, -16), "kind": "exit"})
	var torch_cells: Array = plan.get("torches", [])
	for index in range(torch_cells.size()):
		sources.append({"pos": MapTorches.torch_point(torch_cells[index]) + Vector2(0, -12), "kind": "torch", "torch_index": index})
	if template_id.begins_with("arena_") and map_runtime.centrepiece != null:
		sources.append({"pos": map_runtime.centrepiece.base_point() + Vector2(0, -40), "kind": "crystal" if theme_id == "arcane_ruins" else "torch", "scale": 1.4})
	for prop: Dictionary in plan.get("props", []):
		if String(prop.id) in MapKit.GLOWING_PROPS:
			var kind := "crystal" if theme_id == "arcane_ruins" else ("mushroom" if theme_id == "rootbound" else "torch")
			sources.append({"pos": RoomLayout.ORIGIN + (Vector2(prop.cell) + Vector2(prop.size.x * 0.5, 0.0)) * RoomLayout.CELL, "kind": kind})
	if theme_id == "forged_remnants":
		for rect in layout.merged_rects("~"):
			sources.append({"pos": RoomLayout.cell_rect_to_world(rect).get_center(), "kind": "lava", "scale": 1.2})
	for entry: Dictionary in plan.get("gimmicks", []):
		match String(entry.kind):
			"healing_mushroom":
				sources.append({"pos": RoomLayout.cell_center(entry.cell), "kind": "mushroom", "scale": 0.6})
			"crystal_turret", "mana_pool":
				sources.append({"pos": RoomLayout.cell_center(entry.cell), "kind": "crystal", "scale": 0.7})
	for entry: Dictionary in plan.get("destructibles", []):
		if String(entry.kind) == "crystal_cluster":
			sources.append({"pos": RoomLayout.cell_center(entry.cell), "kind": "crystal", "scale": 0.5})
	return sources


## Re-applies the lighting (Settings -> Lighting changed).
func refresh_lighting() -> void:
	if layout != null:
		map_lighting.build(theme_id, light_sources(), int(plan.get("seed", 0)), template_id.begins_with("arena_"))
		var torches := map_runtime.get_node_or_null("Torches") as MapTorches
		if torches != null:
			for index in range(torches.cells.size()):
				map_lighting.set_torch_lit(index, torches.is_lit(index))


func player_spawn() -> Vector2:
	return layout.player_spawn()


func exit_position() -> Vector2:
	return layout.exit_position()


func spawn_points() -> Array[Vector2]:
	return layout.spawn_points()


func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	return layout.find_path(from, to) if layout != null else PackedVector2Array()


func _create_wall(center: Vector2, wall_size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.name = "ArenaWall"
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = wall_size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
