class_name MapRuntime
extends Node2D
## v0.8.4 per-room map systems: builds the decoration plan's interactables, torches and the boss
## arena centrepiece, and ticks every gimmick in one physics loop (timed in max_tick_usec for the
## 4 ms budget). Child of the Arena; rebuilt on every room.

const BREAKABLE_KINDS := ["urn", "crystal_cluster", "crate", "hollow_log"]

var layout: RoomLayout
var theme_id := "stone_ruins"
var room_type := "combat"
var plan: Dictionary = {}
var hero: Node2D
var units: Array[Node2D] = []
## Units by cell this frame (one lookup per frame; gimmicks only check their own cells).
var unit_cells: Dictionary = {}
## Room pickups this frame (only collected when the room has conveyors).
var pickups: Array[Node2D] = []
var _has_conveyors := false
var rng := RandomNumberGenerator.new()
## Map cost of the last physics frame and the worst one since the room started (usec).
var last_tick_usec := 0
var max_tick_usec := 0
## Gold dropped by breakables in this room (tests).
var gold_dropped := 0
var _items: Array[MapInteractable] = []
var _grass_cells: Dictionary = {}
var _knocks: Array = []
var _hidden_time := 0.0
var centrepiece: MapCentrepiece


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("map_runtime")


## Clears the previous room and builds this one.
func build(room_layout: RoomLayout, theme_value: String, type_value: String, plan_value: Dictionary) -> void:
	clear()
	layout = room_layout
	theme_id = theme_value
	room_type = type_value
	plan = plan_value
	rng.seed = int(plan.get("seed", 0)) ^ 0x5eed
	max_tick_usec = 0
	gold_dropped = 0
	for entry: Dictionary in plan.get("destructibles", []):
		_add_breakable(String(entry.kind), entry.cell, Vector2i.ONE)
	var pads := {}
	for index in range(plan.get("gimmicks", []).size()):
		var entry: Dictionary = plan.gimmicks[index]
		var kind := String(entry.kind)
		if kind in RoomDecorator.SOLID_GIMMICKS:
			_add_breakable(kind, entry.cell, entry.get("size", Vector2i.ONE))
			continue
		var gimmick := MapFloorGimmick.new()
		gimmick.setup(self, kind, theme_id, entry.cell)
		gimmick.configure_extra(entry)
		gimmick.name = "%s_%d" % [kind, index]
		add_child(gimmick)
		_items.append(gimmick)
		if kind == "tall_grass":
			_grass_cells[entry.cell] = true
		if kind == "conveyor":
			_has_conveyors = true
		if kind == "teleport_pad":
			pads[index] = gimmick
	for index in pads:
		var pair_index := int(plan.gimmicks[index].get("pair", -1))
		if pads.has(pair_index):
			pads[index].pair = pads[pair_index]
	for cell in plan.get("blocked", {}):
		layout.set_blocked(cell, true)
	var torches := MapTorches.new()
	torches.name = "Torches"
	torches.setup(theme_id, plan.get("torches", []), layout.id.begins_with("arena_"))
	add_child(torches)
	if layout.id.begins_with("arena_"):
		centrepiece = MapCentrepiece.new()
		centrepiece.name = "Centrepiece"
		centrepiece.setup(theme_id, layout)
		add_child(centrepiece)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_items.clear()
	_grass_cells.clear()
	_has_conveyors = false
	_knocks.clear()
	_hidden_time = 0.0
	centrepiece = null
	if hero != null and is_instance_valid(hero) and hero.has_method("set_map_hidden"):
		hero.set_map_hidden(false, 0.0)


func _add_breakable(kind: String, cell: Vector2i, size: Vector2i) -> void:
	var item := MapBreakable.new()
	item.setup(self, kind, theme_id, cell)
	item.name = "%s_%d_%d" % [kind, cell.x, cell.y]
	item.configure(size)
	add_child(item)
	_items.append(item)


func items() -> Array[MapInteractable]:
	var result: Array[MapInteractable] = []
	for item in _items:
		if is_instance_valid(item):
			result.append(item)
	return result


func items_of(kind: String) -> Array[MapInteractable]:
	var result: Array[MapInteractable] = []
	for item in items():
		if item.kind == kind:
			result.append(item)
	return result


func _physics_process(delta: float) -> void:
	var start := Time.get_ticks_usec()
	_collect_units()
	var alive: Array[MapInteractable] = []
	for item in _items:
		if is_instance_valid(item) and not item.is_queued_for_deletion():
			item.tick(delta)
			alive.append(item)
	_items = alive
	_process_knocks(delta)
	_process_grass(delta)
	last_tick_usec = Time.get_ticks_usec() - start
	max_tick_usec = maxi(max_tick_usec, last_tick_usec)


func _collect_units() -> void:
	units.clear()
	if hero == null or not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group("player") as Node2D
	if hero != null and hero.visible and (not hero.has_method("is_combat_active") or hero.is_combat_active()):
		units.append(hero)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.is_inside_tree() and MapInteractable.unit_alive(enemy):
			units.append(enemy)
	unit_cells.clear()
	for unit in units:
		var cell := RoomLayout.world_to_cell(ActorFeet.ground(unit))
		if unit_cells.has(cell):
			unit_cells[cell].append(unit)
		else:
			unit_cells[cell] = [unit]
	pickups.clear()
	if _has_conveyors:
		for pickup in get_tree().get_nodes_in_group("room_pickups"):
			if pickup is Node2D:
				pickups.append(pickup)


## Units whose position is inside the cell rect (from the per-frame lookup).
func units_in(cell: Vector2i, size := Vector2i.ONE) -> Array:
	if size == Vector2i.ONE:
		return unit_cells.get(cell, [])
	var result := []
	for dy in range(size.y):
		for dx in range(size.x):
			result.append_array(unit_cells.get(cell + Vector2i(dx, dy), []))
	return result


## Tall grass: the hero inside any grass cell is hidden (semi-transparent); enemies lose track
## after map.grass_lose_time s. Attacking reveals the hero (player.gd).
func _process_grass(delta: float) -> void:
	if hero == null or not is_instance_valid(hero) or not hero.has_method("set_map_hidden"):
		return
	var inside := not _grass_cells.is_empty() and _grass_cells.has(RoomLayout.world_to_cell(ActorFeet.ground(hero)))
	_hidden_time = _hidden_time + delta if inside else 0.0
	hero.set_map_hidden(inside, _hidden_time)


## Knock-back: pushes a body for `seconds` (steam vents). Walls stop it.
func knock(unit: Node2D, velocity: Vector2, seconds: float) -> void:
	_knocks.append({"unit": unit, "velocity": velocity, "left": seconds})


func _process_knocks(delta: float) -> void:
	var keep := []
	for knock_entry in _knocks:
		var unit: Node2D = knock_entry.unit
		if not is_instance_valid(unit):
			continue
		MapInteractable.push_unit(unit, knock_entry.velocity * delta)
		knock_entry.left -= delta
		if knock_entry.left > 0.0:
			keep.append(knock_entry)
	_knocks = keep


## Cells that stop movement for a while (crumbled floor) or for good (props until broken).
func block(cells: Array) -> void:
	for cell in cells:
		layout.set_blocked(cell, true)


func unblock(cells: Array) -> void:
	for cell in cells:
		layout.set_blocked(cell, false)


## Breakable gold: map.gold_chance of map.gold_min..max gold (Gold rush applies). No heal.
func roll_gold(at: Vector2) -> int:
	var map := GameData.map_config()
	if rng.randf() >= map.value("gold_chance"):
		return 0
	var amount := rng.randi_range(map.int_value("gold_min"), maxi(map.int_value("gold_min"), map.int_value("gold_max")))
	var controller := get_tree().get_first_node_in_group("combat_controller")
	var earned := amount
	if controller != null and controller.get("progression") != null:
		earned = controller.progression.earn_gold(amount)
		if controller.get("m3_interface") != null:
			controller.m3_interface.float_gain(at, earned)
	gold_dropped += earned
	return earned


func spawn_dart(origin: Vector2, direction: Vector2, distance: float, theme_value: String) -> void:
	var shot := MapShot.new()
	shot.setup(self, "dart", theme_value, RoomLayout.world_to_cell(origin))
	shot.launch("dart", origin, direction, distance + 32.0)
	add_child(shot)
	_items.append(shot)


func spawn_orb(origin: Vector2, direction: Vector2, theme_value: String, source: MapBreakable = null) -> void:
	var shot := MapShot.new()
	shot.setup(self, "orb", theme_value, RoomLayout.world_to_cell(origin))
	shot.launch("orb", origin, direction, 0.0)
	if source != null:
		shot.exclude.append(source.body_rid())
	add_child(shot)
	_items.append(shot)


func spawn_burst(frames: Array[Texture2D], at: Vector2, diameter: float, flash: Color) -> void:
	var burst := MapShot.Burst.new()
	burst.frames = frames
	burst.diameter = diameter
	burst.flash = flash
	burst.position = at
	add_child(burst)


func shake(pixels: float, seconds: float) -> void:
	var controller := get_tree().get_first_node_in_group("combat_controller")
	if controller != null and controller.get("camera") != null:
		CombatFeel.shake(controller.camera, pixels, seconds)


## The nearest open floor cell centre to `point`, skipping `exclude` cells.
func safe_floor_near(point: Vector2, exclude: Array) -> Vector2:
	var start := RoomLayout.world_to_cell(point)
	for radius in range(1, 6):
		var best := Vector2.INF
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var cell := start + Vector2i(dx, dy)
				if cell in exclude or not layout.is_walkable(cell):
					continue
				var center := RoomLayout.cell_center(cell)
				if best == Vector2.INF or center.distance_to(point) < best.distance_to(point):
					best = center
		if best != Vector2.INF:
			return best
	return layout.player_spawn()
