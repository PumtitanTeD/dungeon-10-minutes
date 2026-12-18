class_name MapFloorGimmick
extends MapInteractable
## v0.8.4 floor gimmicks (spec B). One cell each unless stated; walkable.
##   crumbling_floor: cracks when stepped on, falls after map.crumble_delay s and is a pit for
##     map.crumble_pit_time s, then restores. Enemies on it die (bosses immune); the hero takes
##     map.crumble_player_damage and is moved to the nearest safe floor.
##   dart_plate: stepping on it shows a 0.4 s line telegraph, then darts fly from the nearest
##     wall along that row or column (map.dart_damage to anyone, enemies included).
##   steam_vent: off map.vent_off s -> warning map.vent_telegraph s -> burst map.vent_burst s.
##   conveyor: pushes the hero, enemies and pickups at map.conveyor_speed px/s along `dir`.
##   mana_pool (3x2 cells): +map.mana_attack_speed hero attack speed while standing in it.
##   teleport_pad: the hero appears on the paired pad; both wait map.teleport_cooldown s.
##   tall_grass: the hero inside is hidden (see MapRuntime / player.map_hidden).
##   healing_mushroom: heals the hero map.mushroom_heal HP, once.

var dir := Vector2i.RIGHT
var size := Vector2i.ONE
var pair: MapFloorGimmick
var variant := 1
var state := "idle"
var state_left := 0.0
var cooldown_left := 0.0
var used := false
## Dart line: start and end points (world) shown during the telegraph.
var dart_from := Vector2.ZERO
var dart_to := Vector2.ZERO
var _pit_body: StaticBody2D
var _vent_hit: Dictionary = {}
var _redraw_key := -1


func configure_extra(entry: Dictionary) -> void:
	dir = entry.get("dir", Vector2i.RIGHT)
	size = entry.get("size", Vector2i.ONE)
	variant = int(entry.get("variant", 1))
	if size != Vector2i.ONE:
		position = RoomLayout.ORIGIN + (Vector2(cell) + Vector2(size) * 0.5) * RoomLayout.CELL
	if kind == "steam_vent":
		state = "off"
		# Vents in a room start out of step.
		state_left = config().value("vent_off") * (0.3 + 0.7 * float(posmod(cell.x * 7 + cell.y * 3, 10)) / 10.0)
	# v0.8.5b Y-sorted world: flat floor gimmicks stay under actors; tall grass covers their feet.
	z_index = 1 if kind == "tall_grass" else -1


## Units standing on this gimmick's cells this frame.
func _here() -> Array:
	return runtime.units_in(cell, size) if runtime != null else []


func area_rect() -> Rect2:
	return Rect2(RoomLayout.ORIGIN + Vector2(cell) * RoomLayout.CELL, Vector2(size) * RoomLayout.CELL)


func contains(point: Vector2) -> bool:
	return area_rect().has_point(point)


func tick(delta: float) -> void:
	anim_time += delta
	cooldown_left = maxf(0.0, cooldown_left - delta)
	match kind:
		"crumbling_floor":
			_tick_crumble(delta)
		"dart_plate":
			_tick_dart(delta)
		"steam_vent":
			_tick_vent(delta)
		"conveyor":
			var offset := Vector2(dir) * config().value("conveyor_speed") * delta
			for unit in _here():
				if not MapInteractable.is_boss(unit):
					MapInteractable.push_unit(unit, offset)
			if runtime != null:
				for pickup in runtime.pickups:
					if is_instance_valid(pickup) and contains(pickup.global_position):
						pickup.global_position += offset
		"mana_pool":
			var player := hero()
			if player != null and contains(ActorFeet.ground(player)) and player.has_method("apply_map_attack_speed"):
				player.apply_map_attack_speed(config().value("mana_attack_speed"))
		"teleport_pad":
			_tick_pad()
		"healing_mushroom":
			var player := hero()
			if not used and player != null and contains(ActorFeet.ground(player)):
				var health: HealthComponent = player.get("health")
				if health != null and health.current_health < health.max_health:
					used = true
					health.heal(config().value("mushroom_heal"))
					queue_redraw()
	# Warnings stay at full brightness under the room darkening.
	MapLighting.keep_bright(self, state in ["telegraph", "warning", "burst", "cracking"])
	# Animated pieces redraw only when their frame changes.
	if kind in ["conveyor", "mana_pool", "teleport_pad", "tall_grass", "steam_vent"]:
		var key := int(anim_time * 10.0) if not UiAnim.reduce_motion else 0
		if key != _redraw_key:
			_redraw_key = key
			queue_redraw()


# --- crumbling floor ------------------------------------------------------------------------

func _tick_crumble(delta: float) -> void:
	match state:
		"idle":
			if not _here().is_empty():
				state = "cracking"
				state_left = config().value("crumble_delay")
				queue_redraw()
		"cracking":
			state_left -= delta
			queue_redraw()
			if state_left <= 0.0:
				_fall()
		"pit":
			state_left -= delta
			if state_left <= 0.0 and _here().is_empty():
				_restore()


func _fall() -> void:
	state = "pit"
	state_left = config().value("crumble_pit_time")
	for unit in _here().duplicate():
		if unit.is_in_group("player"):
			MapInteractable.hurt(unit, config().value("crumble_player_damage"))
			if runtime != null:
				unit.global_position = ActorFeet.place(unit, runtime.safe_floor_near(ActorFeet.ground(unit), [cell]))
		elif not MapInteractable.is_boss(unit):
			# Enemies fall and die (counts as a player kill).
			var health: HealthComponent = unit.get("health")
			MapInteractable.hurt(unit, health.max_health * 10.0 if health != null else 99999.0)
	_pit_body = StaticBody2D.new()
	_pit_body.collision_layer = RoomLayout.PIT_LAYER
	_pit_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(RoomLayout.CELL, RoomLayout.CELL)
	shape.shape = rect
	_pit_body.add_child(shape)
	add_child(_pit_body)
	if runtime != null:
		runtime.block([cell])
	queue_redraw()


func _restore() -> void:
	state = "idle"
	if _pit_body != null:
		_pit_body.queue_free()
		_pit_body = null
	if runtime != null:
		runtime.unblock([cell])
	queue_redraw()


# --- dart plate -----------------------------------------------------------------------------

func _tick_dart(delta: float) -> void:
	match state:
		"idle":
			if cooldown_left > 0.0:
				return
			if not _here().is_empty():
				_arm_darts()
		"telegraph":
			state_left -= delta
			queue_redraw()
			if state_left <= 0.0:
				state = "idle"
				cooldown_left = config().value("dart_cooldown")
				if runtime != null:
					runtime.spawn_dart(dart_from, (dart_to - dart_from).normalized(), dart_from.distance_to(dart_to), theme_id)
				queue_redraw()


## The darts come from the nearest wall in the 4 directions and fly across the plate.
func _arm_darts() -> void:
	var best_dir := Vector2i.LEFT
	var best_steps := 999
	for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var count := 0
		var probe: Vector2i = cell
		while runtime != null and runtime.layout != null and not runtime.layout.is_wall(probe + step) and count < 40:
			probe += step
			count += 1
		if count < best_steps:
			best_steps = count
			best_dir = step
	var source := cell + best_dir * best_steps
	var far := cell
	var guard := 0
	while runtime != null and not runtime.layout.is_wall(far - best_dir) and guard < 40:
		far -= best_dir
		guard += 1
	dart_from = RoomLayout.cell_center(source) + Vector2(best_dir) * RoomLayout.CELL * 0.5
	dart_to = RoomLayout.cell_center(far) - Vector2(best_dir) * RoomLayout.CELL * 0.5
	state = "telegraph"
	state_left = config().value("dart_telegraph")
	queue_redraw()


# --- steam vent -----------------------------------------------------------------------------

func _tick_vent(delta: float) -> void:
	state_left -= delta
	match state:
		"off":
			if state_left <= 0.0:
				state = "warning"
				state_left = config().value("vent_telegraph")
		"warning":
			if state_left <= 0.0:
				state = "burst"
				state_left = config().value("vent_burst")
				_vent_hit.clear()
		"burst":
			var map := config()
			var near: Array = runtime.units_in(cell - Vector2i.ONE, Vector2i(3, 3)) if runtime != null else []
			for unit in near:
				var offset: Vector2 = ActorFeet.ground(unit) - global_position
				if offset.length() > 24.0 or _vent_hit.has(unit.get_instance_id()):
					continue
				_vent_hit[unit.get_instance_id()] = true
				MapInteractable.hurt(unit, map.value("vent_damage"))
				if not MapInteractable.is_boss(unit) and runtime != null:
					runtime.knock(unit, (offset if offset.length() > 1.0 else Vector2.DOWN).normalized() * map.value("vent_knockback"), 0.25)
			if state_left <= 0.0:
				state = "off"
				state_left = map.value("vent_off")
	if state == "warning":
		queue_redraw()


# --- teleport pad ---------------------------------------------------------------------------

func _tick_pad() -> void:
	var player := hero()
	if player == null or pair == null or cooldown_left > 0.0 or pair.cooldown_left > 0.0:
		return
	if ActorFeet.ground(player).distance_to(global_position) <= 14.0:
		var cooldown := config().value("teleport_cooldown")
		cooldown_left = cooldown
		pair.cooldown_left = cooldown
		state_left = 0.4
		pair.state_left = 0.4
		player.global_position = ActorFeet.place(player, pair.global_position)
		if player is CharacterBody2D:
			(player as CharacterBody2D).velocity = Vector2.ZERO
		GameAudio.play_sfx("door")


# --- drawing --------------------------------------------------------------------------------

func _draw() -> void:
	var rect := Rect2(-Vector2(size) * 16.0, Vector2(size) * 32.0)
	match kind:
		"crumbling_floor":
			var frames := frames_of("crumbling_floor", "crumble")
			if frames.is_empty():
				draw_rect(rect, Color(0.3, 0.25, 0.2), true)
				return
			var index := 0
			if state == "cracking":
				var progress := 1.0 - state_left / maxf(config().value("crumble_delay"), 0.01)
				index = mini(frames.size() - 2, int(progress * (frames.size() - 1)))
			elif state == "pit":
				# v0.8.5b: a fallen tile reads as a real pit (the theme's pit art with its rim).
				draw_rect(rect, Color(0.02, 0.02, 0.03), true)
				var pit := MapKit.pit_set(theme_id)
				if pit != null:
					draw_texture_rect_region(pit, rect, MapKit.nine_rect(func(_dx: int, _dy: int) -> bool: return false))
				draw_rect(rect.grow(-1.0), Color(0.0, 0.0, 0.0, 0.85), false, 2.0)
				return
			draw_texture(frames[index], rect.position)
		"dart_plate":
			var frames := frames_of("dart_plate", "down" if state == "telegraph" else "up")
			if not frames.is_empty():
				draw_texture(frames[0], rect.position)
			if state == "telegraph":
				var progress := 1.0 - state_left / maxf(config().value("dart_telegraph"), 0.01)
				var a := to_local(dart_from)
				var b := to_local(dart_to)
				draw_line(a, b, Color(1.0, 0.25, 0.2, 0.35 + 0.5 * progress), 6.0)
				draw_line(a, a.lerp(b, progress), Color(1.0, 0.85, 0.3, 0.95), 2.0)
				draw_warning(18.0, progress)
		"steam_vent":
			var animation := "off"
			if state == "warning":
				animation = "warning"
			elif state == "burst":
				animation = "on"
			var frames := frames_of("steam_vent", animation)
			if state == "warning":
				var progress := 1.0 - state_left / maxf(config().value("vent_telegraph"), 0.01)
				draw_warning(24.0, progress)
			if not frames.is_empty():
				draw_texture(frames[loop_frame(frames.size(), 10.0)], rect.position)
			if state == "burst":
				draw_circle(Vector2.ZERO, 24.0, Color(0.9, 0.95, 1.0, 0.25))
		"conveyor":
			var frames := frames_of("conveyor", "loop")
			if frames.is_empty():
				draw_rect(rect, Color(0.35, 0.3, 0.25), true)
			else:
				# Art runs east; turn it to the belt direction.
				draw_set_transform(Vector2.ZERO, Vector2(dir).angle(), Vector2.ONE)
				draw_texture(frames[loop_frame(frames.size(), 8.0)], Vector2(-16, -16))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# Direction chevrons (readability on a small tile).
			var arrow := Vector2(dir) * 7.0
			var side := Vector2(-dir.y, dir.x) * 5.0
			draw_polyline(PackedVector2Array([-arrow + side, arrow * 0.3, -arrow - side]), Color(1.0, 0.8, 0.3, 0.7), 2.0)
		"mana_pool":
			var frames := frames_of("mana_pool", "loop")
			if not frames.is_empty():
				draw_texture_rect(frames[loop_frame(frames.size())], rect, false)
		"teleport_pad":
			var active := state_left > 0.0
			var frames := frames_of("teleport_pad", "activate" if active else "idle")
			if not frames.is_empty():
				var tint := Color(0.55, 0.55, 0.65) if cooldown_left > 0.0 and not active else Color.WHITE
				draw_texture(frames[loop_frame(frames.size(), 10.0)], Vector2(-32, -32), tint)
		"tall_grass":
			var frames := MapKit.interactable(theme_id, "tall_grass", "variant_%d" % variant)
			if not frames.is_empty():
				var phase := int(anim_time * 4.0 + cell.x + cell.y) % frames.size() if not UiAnim.reduce_motion else 0
				draw_texture(frames[phase], rect.position)
		"healing_mushroom":
			var frames := frames_of("healing_mushroom", "eaten" if used else "idle")
			if not frames.is_empty():
				draw_texture(frames[loop_frame(frames.size(), 2.0)], rect.position)


func _process(delta: float) -> void:
	# Telegraph progress lines are redrawn by tick(); state_left of a pad's flash decays here.
	if kind == "teleport_pad" and state_left > 0.0:
		state_left = maxf(0.0, state_left - delta)
