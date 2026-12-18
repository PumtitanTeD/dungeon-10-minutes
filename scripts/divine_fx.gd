class_name DivineFx
extends Control
## v0.8.2b Divine rarity effects (spec G), all code-drawn:
## - Card: slowly turning white-gold rays behind the card ("rays", drawn behind the parent),
##   rising sparkles and a shimmering gold edge ("edge", drawn over the frame).
## - Reveal / pickup: a gold-white burst (burst()) with a short chime ("divine").
## - In run: DivineFx.Aura on the hero (subtle white-gold glow) with sparkles on attacks.
## Combat effects off: only the static gold edge and the static aura stay (no rays, no
## sparkles, no burst). Reduce motion: nothing moves (static rays and edge, no sparkles).

const GOLD := Color("ffe08a")
const WHITE_GOLD := Color("fff6d8")
## Saturated gold for the rays (pale colours read grey on the dark modal).
const RAY_WARM := Color("ffc43d")
const RAY_COUNT := 12
const DIVINE := 6

var layer := "rays"
var _time := 0.0
var _sparkles: Array[Dictionary] = []
var _spawn_left := 0.0
var _rng := RandomNumberGenerator.new()


static func is_divine(rarity: int) -> bool:
	return rarity >= DIVINE


static func moving() -> bool:
	return CombatFeel.enabled() and not UiAnim.reduce_motion


## Adds the card effects to a card button (rays behind it, edge on top).
static func decorate_card(card: Control) -> void:
	if card == null or card.has_node("DivineRays"):
		return
	var rays := DivineFx.new()
	rays.name = "DivineRays"
	rays.layer = "rays"
	rays.show_behind_parent = true
	card.add_child(rays)
	card.move_child(rays, 0)
	var edge := DivineFx.new()
	edge.name = "DivineEdge"
	edge.layer = "edge"
	card.add_child(edge)


## Gold-white burst centred on `center` (screen position in `parent`), with a chime.
static func burst(parent: Control, center: Vector2) -> Control:
	GameAudio.play_sfx("divine")
	if parent == null or not CombatFeel.enabled():
		return null
	var fx := DivineFx.new()
	fx.name = "DivineBurst"
	fx.layer = "burst"
	parent.add_child(fx)
	fx.position = center - Vector2(160, 160)
	fx.size = Vector2(320, 320)
	return fx


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = get_instance_id()
	if layer in ["rays", "edge"]:
		anchor_right = 1.0
		anchor_bottom = 1.0
		if layer == "rays":
			offset_left = -26
			offset_top = -26
			offset_right = 26
			offset_bottom = 26


func _process(delta: float) -> void:
	_time += delta
	if layer == "burst":
		if _time >= 0.7:
			queue_free()
		queue_redraw()
		return
	if not moving():
		_sparkles.clear()
		queue_redraw()
		return
	if layer == "rays":
		_spawn_left -= delta
		var rate := GameData.feedback().divine_sparkle_rate
		while _spawn_left <= 0.0 and rate > 0.0:
			_spawn_left += 1.0 / rate
			_sparkles.append({"x": _rng.randf_range(0.15, 0.85), "y": _rng.randf_range(0.55, 0.95), "age": 0.0, "life": _rng.randf_range(0.7, 1.3)})
		for index in range(_sparkles.size() - 1, -1, -1):
			_sparkles[index].age = float(_sparkles[index].age) + delta
			if float(_sparkles[index].age) >= float(_sparkles[index].life):
				_sparkles.remove_at(index)
	queue_redraw()


func sparkle_count() -> int:
	return _sparkles.size()


func _draw() -> void:
	match layer:
		"rays":
			_draw_rays()
		"edge":
			_draw_edge()
		"burst":
			_draw_burst()


func _draw_rays() -> void:
	if not CombatFeel.enabled():
		return
	var center := size * 0.5
	var reach := size.length() * 0.62
	var turn := _time * TAU * GameData.feedback().divine_ray_speed if moving() else 0.0
	for index in range(RAY_COUNT):
		var angle := turn + TAU * index / RAY_COUNT
		var half := 0.09
		var tip_a := center + Vector2.RIGHT.rotated(angle - half) * reach
		var tip_b := center + Vector2.RIGHT.rotated(angle + half) * reach
		var color := RAY_WARM if index % 2 == 0 else GOLD
		draw_colored_polygon(PackedVector2Array([center, tip_a, tip_b]), Color(color, 0.24 if index % 2 == 0 else 0.18))
	draw_circle(center, minf(size.x, size.y) * 0.36, Color(RAY_WARM, 0.14))
	for sparkle in _sparkles:
		var t := float(sparkle.age) / float(sparkle.life)
		var point := Vector2(float(sparkle.x) * size.x, (float(sparkle.y) - t * 0.45) * size.y)
		var alpha := sin(t * PI)
		_draw_star(point, 2.0 + 2.5 * alpha, Color(WHITE_GOLD, alpha))


func _draw_edge() -> void:
	var rect := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	var shimmer := 0.5 + 0.5 * sin(_time * 3.0) if moving() else 0.75
	draw_rect(rect, Color(GOLD, 0.55 + 0.35 * shimmer), false, 3.0)
	if moving():
		# A bright glint travels round the edge.
		var perimeter := 2.0 * (rect.size.x + rect.size.y)
		var at := fmod(_time * 260.0, perimeter)
		var point := _edge_point(rect, at)
		_draw_star(point, 5.0, Color(WHITE_GOLD, 0.95))


func _edge_point(rect: Rect2, distance: float) -> Vector2:
	if distance < rect.size.x:
		return rect.position + Vector2(distance, 0)
	distance -= rect.size.x
	if distance < rect.size.y:
		return rect.position + Vector2(rect.size.x, distance)
	distance -= rect.size.y
	if distance < rect.size.x:
		return rect.end - Vector2(distance, 0)
	distance -= rect.size.x
	return rect.position + Vector2(0, rect.size.y - distance)


func _draw_burst() -> void:
	var t := clampf(_time / 0.7, 0.0, 1.0)
	var center := size * 0.5
	var alpha := 1.0 - t
	var radius := 30.0 + 130.0 * (1.0 - (1.0 - t) * (1.0 - t))
	draw_circle(center, radius * 0.6, Color(WHITE_GOLD, 0.25 * alpha))
	draw_arc(center, radius, 0.0, TAU, 48, Color(GOLD, 0.9 * alpha), 4.0)
	for index in range(RAY_COUNT):
		var angle := TAU * index / RAY_COUNT + (t * 0.6 if not UiAnim.reduce_motion else 0.0)
		draw_line(center + Vector2.RIGHT.rotated(angle) * radius * 0.35, center + Vector2.RIGHT.rotated(angle) * radius * 1.05, Color(WHITE_GOLD, 0.8 * alpha), 3.0)


func _draw_star(point: Vector2, radius: float, color: Color) -> void:
	draw_line(point - Vector2(radius, 0), point + Vector2(radius, 0), color, 1.5)
	draw_line(point - Vector2(0, radius), point + Vector2(0, radius), color, 1.5)
	draw_circle(point, radius * 0.35, color)


## In-run aura on the hero while a Divine weapon is held; sparkle() on its attacks.
class Aura extends Node2D:
	const NODE_NAME := "DivineAura"
	var _time := 0.0
	var _sparkles: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		name = NODE_NAME
		z_index = -1
		_rng.seed = 6

	func sparkle(at: Vector2) -> void:
		if not DivineFx.moving() or _rng.randf() > GameData.feedback().divine_attack_sparkle:
			return
		_sparkles.append({"pos": at + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-14, 4)), "age": 0.0})

	func sparkles() -> int:
		return _sparkles.size()

	func _process(delta: float) -> void:
		_time += delta
		for index in range(_sparkles.size() - 1, -1, -1):
			_sparkles[index].age = float(_sparkles[index].age) + delta
			if float(_sparkles[index].age) > 0.45:
				_sparkles.remove_at(index)
		queue_redraw()

	func _draw() -> void:
		if not CombatFeel.enabled():
			return
		var alpha := GameData.feedback().divine_aura_alpha
		var pulse := 0.0 if UiAnim.reduce_motion else 0.25 * sin(_time * 2.4)
		draw_circle(Vector2(0, 6), 26.0, Color(DivineFx.WHITE_GOLD, alpha * 0.45 * (1.0 + pulse)))
		draw_arc(Vector2(0, 6), 24.0, 0.0, TAU, 32, Color(DivineFx.GOLD, alpha * (1.0 + pulse)), 2.0)
		for sparkle in _sparkles:
			var t := float(sparkle.age) / 0.45
			var point: Vector2 = to_local(sparkle.pos) + Vector2(0, -10.0 * t)
			var c := Color(DivineFx.WHITE_GOLD, 1.0 - t)
			draw_line(point - Vector2(3, 0), point + Vector2(3, 0), c, 1.5)
			draw_line(point - Vector2(0, 3), point + Vector2(0, 3), c, 1.5)
