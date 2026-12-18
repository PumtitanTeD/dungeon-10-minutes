class_name MapBreakable
extends MapInteractable
## v0.8.4 breakable props and solid gimmicks. They block bodies and shots (wall layer) and take
## weapon hits through a hurtbox; every hit counts as 1 (props 1 hit, rune statue map.rune_hits,
## crystal turret map.turret_hits, barrel and spore pod 1).
##   urn / crystal_cluster / crate / hollow_log: map.gold_chance of map.gold_min..max gold. No heal.
##   rune_statue: +map.rune_bonus hero damage for map.rune_time s if the hero is within map.rune_radius.
##   crystal_turret: fires a slow orb at the nearest unit (hero or enemy) every map.turret_interval s.
##   explosive_barrel: lit by a hit, explodes after map.barrel_fuse s (chains to other barrels).
##   spore_pod: bursts when hit or touched, slowing everyone in map.spore_radius.

const WALL_LAYER := 1
const ART := {
	"urn": "urn", "crystal_cluster": "crystal_cluster", "crate": "crate", "hollow_log": "hollow_log",
	"rune_statue": "rune_statue", "crystal_turret": "crystal_turret", "explosive_barrel": "explosive_barrel", "spore_pod": "spore_pod",
}
const COMMON := ["urn", "crystal_cluster", "crate", "hollow_log"]

var size := Vector2i.ONE
var hits_left := 1
var broken := false
var lit := false
var fuse_left := 0.0
var fire_left := 0.0
var _break_time := -1.0
var _flash := 0.0
var _redraw_key := -1
var _body: StaticBody2D
var _hurtbox: DamageHurtbox


func configure(size_value: Vector2i) -> void:
	size = size_value
	# Centre of the footprint.
	position = RoomLayout.ORIGIN + (Vector2(cell) + Vector2(size) * 0.5) * RoomLayout.CELL
	# v0.8.5b Y-sorted world: breakables are low objects drawn under actors.
	z_index = -1
	var map := config()
	match kind:
		"rune_statue":
			hits_left = map.int_value("rune_hits")
		"crystal_turret":
			hits_left = map.int_value("turret_hits")
			fire_left = map.value("turret_interval")
		_:
			hits_left = 1
	add_to_group("map_breakables")
	_body = StaticBody2D.new()
	_body.name = "Body"
	_body.collision_layer = WALL_LAYER
	_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size) * RoomLayout.CELL - Vector2(4, 4)
	shape.shape = rect
	_body.add_child(shape)
	add_child(_body)
	_hurtbox = DamageHurtbox.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.collision_layer = 4
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	var hurt_shape := CollisionShape2D.new()
	hurt_shape.name = "CollisionShape2D"
	var hurt_rect := RectangleShape2D.new()
	hurt_rect.size = Vector2(size) * RoomLayout.CELL
	hurt_shape.shape = hurt_rect
	_hurtbox.add_child(hurt_shape)
	add_child(_hurtbox)


func body_rid() -> RID:
	return _body.get_rid()


func footprint() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy in range(size.y):
		for dx in range(size.x):
			cells.append(cell + Vector2i(dx, dy))
	return cells


# --- weapon target API (CombatQuery, arrows, melee) --------------------------------------

func take_damage(_amount: float) -> bool:
	return _hit()


func take_effect_damage(_amount: float) -> bool:
	return _hit()


func is_dead() -> bool:
	return broken


func _hit() -> bool:
	if broken:
		return false
	if kind == "explosive_barrel":
		light_fuse()
		return true
	hits_left -= 1
	_flash = 0.1
	queue_redraw()
	if hits_left <= 0:
		break_now()
	return true


func light_fuse() -> void:
	if broken or lit:
		return
	lit = true
	fuse_left = config().value("barrel_fuse")
	queue_redraw()


## Breaks the prop: frees its cells, then runs its effect.
func break_now() -> void:
	if broken:
		return
	broken = true
	_break_time = anim_time
	_body.collision_layer = 0
	_hurtbox.collision_layer = 0
	if runtime != null:
		runtime.unblock(footprint())
	var map := config()
	match kind:
		"rune_statue":
			var player := hero()
			if player != null and ActorFeet.ground(player).distance_to(global_position) <= map.value("rune_radius") and player.has_method("apply_map_damage_bonus"):
				player.apply_map_damage_bonus(map.value("rune_bonus"), map.value("rune_time"))
		"explosive_barrel":
			_explode()
		"spore_pod":
			_burst_spores()
		_:
			if kind in COMMON and runtime != null:
				runtime.roll_gold(global_position)
	GameAudio.play_sfx("damage")
	queue_redraw()


func _explode() -> void:
	var map := config()
	var radius := map.value("barrel_radius")
	for unit in units():
		if ActorFeet.ground(unit).distance_to(global_position) <= radius:
			MapInteractable.hurt(unit, map.value("barrel_player_damage") if unit.is_in_group("player") else map.value("barrel_enemy_damage"))
	# Chain: other barrels in the blast light up; other breakables break.
	for other in get_tree().get_nodes_in_group("map_breakables"):
		if other == self or other.broken or other.global_position.distance_to(global_position) > radius:
			continue
		if other.kind == "explosive_barrel":
			other.light_fuse()
		else:
			other.break_now()
	if runtime != null:
		runtime.spawn_burst(frames_of("barrel_explosion", "burst"), global_position, radius * 2.0, Color(1.0, 0.55, 0.2, 0.35))
		runtime.shake(5.0, 0.18)


func _burst_spores() -> void:
	var map := config()
	var radius := map.value("spore_radius")
	for unit in units():
		if ActorFeet.ground(unit).distance_to(global_position) <= radius:
			if unit.has_method("apply_slow"):
				unit.apply_slow(map.value("spore_slow"), map.value("spore_time"))
			elif unit.has_method("apply_hazard_slow"):
				unit.apply_hazard_slow(map.value("spore_slow"), map.value("spore_time"))
	if runtime != null:
		runtime.spawn_burst(frames_of("spore_pod", "burst"), global_position, radius * 2.0, Color(0.7, 1.0, 0.5, 0.3))


func tick(delta: float) -> void:
	anim_time += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
	if broken:
		if anim_time - _break_time > 1.0:
			queue_free()
		queue_redraw()
		return
	MapLighting.keep_bright(self, lit)
	match kind:
		"explosive_barrel":
			if lit:
				fuse_left -= delta
				if fuse_left <= 0.0:
					break_now()
		"crystal_turret":
			fire_left -= delta
			if fire_left <= 0.0:
				fire_left = config().value("turret_interval")
				_fire_orb()
		"spore_pod":
			var near: Array = runtime.units_in(cell - Vector2i.ONE, Vector2i(3, 3)) if runtime != null else []
			for unit in near:
				if ActorFeet.ground(unit).distance_to(global_position) <= 26.0:
					break_now()
					break
	var key := int(anim_time * 10.0) if not UiAnim.reduce_motion else 0
	if (kind in ["crystal_turret", "spore_pod", "explosive_barrel"] and key != _redraw_key) or _flash > 0.0:
		_redraw_key = key
		queue_redraw()


func _fire_orb() -> void:
	var best: Node2D = null
	var best_distance := config().value("turret_range")
	for unit in units():
		var distance := ActorFeet.ground(unit).distance_to(global_position)
		if distance < best_distance:
			best_distance = distance
			best = unit
	if best == null or runtime == null:
		return
	var origin := global_position + Vector2(0, -30)
	runtime.spawn_orb(origin, (best.global_position - origin).normalized(), theme_id, self)
	fire_left = config().value("turret_interval")


func _draw() -> void:
	var art := String(ART.get(kind, kind))
	var foot := Vector2(0, size.y * RoomLayout.CELL * 0.5)
	var tint := Color(1.6, 1.6, 1.6) if _flash > 0.0 else Color.WHITE
	if broken:
		var frames := frames_of(art, "break")
		if frames.is_empty():
			return
		var index := mini(frames.size() - 1, int((anim_time - _break_time) * 10.0))
		draw_bottom(frames[index], foot)
		return
	var frames: Array[Texture2D] = []
	match kind:
		"rune_statue":
			var max_hits := config().int_value("rune_hits")
			if hits_left < max_hits:
				frames = frames_of(art, "damaged")
				if not frames.is_empty():
					draw_bottom(frames[mini(frames.size() - 1, max_hits - hits_left - 1)], foot, tint)
					return
			frames = frames_of(art, "idle")
		"crystal_turret":
			frames = frames_of(art, "fire") if fire_left < 0.3 else frames_of(art, "idle")
		"explosive_barrel":
			frames = frames_of(art, "lit") if lit else frames_of(art, "idle")
			if lit:
				# Fuse warning ring (telegraph) at the blast radius.
				var progress := 1.0 - fuse_left / maxf(config().value("barrel_fuse"), 0.01)
				draw_arc(Vector2.ZERO, config().value("barrel_radius"), 0.0, TAU, 32, Color(1.0, 0.35, 0.2, 0.8), 2.0)
				draw_circle(Vector2.ZERO, config().value("barrel_radius") * progress, Color(1.0, 0.35, 0.2, 0.18))
		"spore_pod":
			frames = frames_of(art, "loop")
		_:
			frames = frames_of(art, "idle")
	if frames.is_empty():
		draw_rect(Rect2(-Vector2(size) * 14.0, Vector2(size) * 28.0), Color(0.6, 0.45, 0.3), true)
		return
	draw_bottom(frames[loop_frame(frames.size())], foot, tint)
