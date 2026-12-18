class_name MapInteractable
extends Node2D
## v0.8.4 base for map gimmicks and breakable props. MapRuntime calls tick() once per physics
## frame for every interactable (one loop, so the map cost per frame can be measured).

var kind := ""
var theme_id := "stone_ruins"
var cell := Vector2i.ZERO
var runtime: MapRuntime
var anim_time := 0.0


func setup(owner_runtime: MapRuntime, kind_value: String, theme_value: String, cell_value: Vector2i) -> void:
	runtime = owner_runtime
	kind = kind_value
	theme_id = theme_value
	cell = cell_value
	position = RoomLayout.cell_center(cell)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("map_interactables")


func tick(_delta: float) -> void:
	pass


func config() -> MapConfig:
	return GameData.map_config()


func frames_of(object: String, animation: String) -> Array[Texture2D]:
	return MapKit.interactable(theme_id, object, animation)


## Current frame index of a looping animation (frame 0 with Reduce motion).
func loop_frame(count: int, fps := MapKit.ANIM_FPS) -> int:
	if count <= 1 or UiAnim.reduce_motion:
		return 0
	return int(anim_time * fps) % count


## Draws a frame with its bottom centre at `foot` (local).
func draw_bottom(texture: Texture2D, foot := Vector2(0, 16), tint := Color.WHITE) -> void:
	if texture == null:
		return
	var size := texture.get_size()
	draw_texture(texture, foot - Vector2(size.x * 0.5, size.y), tint)


func draw_centered(texture: Texture2D, at := Vector2.ZERO, tint := Color.WHITE, scale_value := 1.0) -> void:
	if texture == null:
		return
	var size := texture.get_size() * scale_value
	draw_texture_rect(texture, Rect2(at - size * 0.5, size), false, tint)


## True when a unit's feet are inside this node's cell.
func in_cell(point: Vector2, target_cell := cell) -> bool:
	return RoomLayout.world_to_cell(point) == target_cell


## The hero, when it is in play.
func hero() -> Node2D:
	return runtime.hero if runtime != null else null


## Units this hazard can hurt: the hero and every live enemy.
func units() -> Array[Node2D]:
	return runtime.units if runtime != null else []


static func is_enemy(unit: Node) -> bool:
	return unit != null and unit.is_in_group("enemies")


static func is_boss(unit: Node) -> bool:
	return unit is BossEnemy


static func unit_alive(unit: Node) -> bool:
	return unit != null and is_instance_valid(unit) and not (unit.has_method("is_dead") and unit.is_dead()) and not unit.is_queued_for_deletion()


## Hazard damage: the hero takes normal damage; enemies take effect damage (a kill counts as a
## player kill through the enemy's defeated signal).
static func hurt(unit: Node, amount: float) -> bool:
	if not unit_alive(unit) or amount <= 0.0:
		return false
	if unit.is_in_group("player"):
		return unit.take_damage(amount)
	if unit.has_method("take_effect_damage"):
		return unit.take_effect_damage(amount)
	return unit.take_damage(amount)


## Moves a body by `offset` with collision (conveyors, knock-back). Pickups just move.
static func push_unit(unit: Node2D, offset: Vector2) -> void:
	if unit is CharacterBody2D:
		(unit as CharacterBody2D).move_and_collide(offset)
	else:
		unit.position += offset


## Code-drawn warning ring (owner: small floor gimmicks get a telegraph before they fire).
func draw_warning(radius: float, progress: float, color := Color(1.0, 0.25, 0.2)) -> void:
	var pulse := 0.0 if UiAnim.reduce_motion else 0.15 * sin(anim_time * 18.0)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.22 + pulse))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(color, 0.95), 2.0)
	draw_arc(Vector2.ZERO, radius + 3.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(progress, 0.0, 1.0), 24, Color(1.0, 0.85, 0.3, 0.95), 2.0)
