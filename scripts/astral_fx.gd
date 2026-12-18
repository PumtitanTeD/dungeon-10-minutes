class_name AstralFx
extends RefCounted
## v0.8.2c Astral Blinker VFX (assets/pixel/vfx/astral, owner art, unchanged files).
## Blink vanish / reappear / trail, the star bolt and its impact, and the Astral Charge glow.
## Blink art always shows (it replaces the hero's body while hidden); impacts follow the
## combat-effects setting like the other weapon impacts.

const FOLDER := "res://assets/pixel/vfx/astral/"
const KINDS := {
	"blink_vanish": {"count": 6, "fps": 30.0, "scale": 0.3},
	"blink_reappear": {"count": 6, "fps": 30.0, "scale": 0.3},
	"star_bolt": {"count": 4, "fps": 16.0, "scale": 0.45, "loop": true},
	"star_bolt_impact": {"count": 5, "fps": 24.0, "scale": 0.5},
}
const TRAIL := preload("res://assets/pixel/vfx/astral/blink_trail_glow.png")
## Width of the trail art (px) and its on-screen thickness (UI px).
const TRAIL_ART_WIDTH := 256.0
const TRAIL_THICKNESS := 18.0
## The ring in star_bolt_impact frames 02-03 is ~100 art px wide.
const IMPACT_RING_ART := 100.0
## Floating crystal position per facing (node px, measured from the idle frames).
const CRYSTAL := {"down": Vector2(-18, 7), "left": Vector2(-17, 9), "right": Vector2(15, 9), "up": Vector2(15, 7)}
const CHARGED_TINT := Color(1.7, 1.7, 1.9, 1.0)

static var _frames: Dictionary = {}


## One SpriteFrames per kind ("default" animation), built once from the PNG files.
static func frames(kind: String) -> SpriteFrames:
	if _frames.has(kind):
		return _frames[kind]
	var info: Dictionary = KINDS[kind]
	var result := SpriteFrames.new()
	result.set_animation_speed("default", float(info.fps))
	result.set_animation_loop("default", bool(info.get("loop", false)))
	for index in range(int(info.count)):
		result.add_frame("default", RunWarmup.fetch(FOLDER + "%s_%02d.png" % [kind, index]) as Texture2D)
	_frames[kind] = result
	return result


## Plays a one-shot effect at a world point. scale_mult multiplies the kind's scale.
static func spawn(world: Node, kind: String, world_position: Vector2, scale_mult := 1.0, tint := Color.WHITE) -> AnimatedSprite2D:
	if world == null or not KINDS.has(kind):
		return null
	if kind == "star_bolt_impact" and not PixelVFX.effects_enabled:
		return null
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Astral_" + kind
	sprite.add_to_group("room_effects")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = frames(kind)
	sprite.scale = Vector2.ONE * float(KINDS[kind].scale) * scale_mult
	sprite.modulate = tint
	sprite.z_index = 5
	world.add_child(sprite)
	sprite.global_position = world_position
	sprite.animation_finished.connect(sprite.queue_free)
	sprite.play("default")
	return sprite


## Impact sized to a blast radius (the ring matches the blast circle). Charged = brighter, bigger.
static func spawn_impact(world: Node, world_position: Vector2, radius: float, charged := false, charged_scale := 1.35) -> AnimatedSprite2D:
	var base := float(KINDS.star_bolt_impact.scale)
	var mult := (radius * 2.0 / IMPACT_RING_ART) / base
	if charged:
		mult *= charged_scale
	return spawn(world, "star_bolt_impact", world_position, mult, CHARGED_TINT if charged else Color.WHITE)


## blink_trail_glow stretched between two points; fades out over `seconds`.
static func spawn_trail(world: Node, from: Vector2, to: Vector2, seconds: float) -> Sprite2D:
	if world == null:
		return null
	var trail := Sprite2D.new()
	trail.name = "Astral_blink_trail"
	trail.add_to_group("room_effects")
	trail.texture = TRAIL
	trail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	trail.z_index = 4
	world.add_child(trail)
	var length := maxf(8.0, from.distance_to(to))
	trail.global_position = (from + to) * 0.5
	trail.rotation = (to - from).angle() if from.distance_squared_to(to) > 0.01 else 0.0
	trail.scale = Vector2(length / TRAIL_ART_WIDTH, TRAIL_THICKNESS / float(TRAIL.get_height()))
	var fade := trail.create_tween()
	fade.tween_property(trail, "modulate:a", 0.0, maxf(0.05, seconds)).set_ease(Tween.EASE_IN)
	fade.tween_callback(trail.queue_free)
	return trail


## Astral Charge glow on the floating crystal: a soft additive halo with orbiting sparkles.
class ChargeGlow extends Node2D:
	const NODE_NAME := "AstralChargeGlow"
	var strength := 0.6
	var facing := "down"
	var _time := 0.0

	func _init() -> void:
		name = NODE_NAME
		z_index = 1
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
		visible = false

	func _process(delta: float) -> void:
		if not visible:
			return
		_time += delta
		position = CRYSTAL.get(facing, CRYSTAL.down)
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.75 + 0.25 * sin(_time * 9.0)
		var alpha := clampf(strength, 0.0, 1.0) * pulse
		draw_circle(Vector2.ZERO, 9.0, Color(0.35, 0.75, 1.0, 0.35 * alpha))
		draw_circle(Vector2.ZERO, 5.0, Color(0.6, 0.9, 1.0, 0.6 * alpha))
		for index in range(3):
			var angle := _time * 4.0 + TAU * index / 3.0
			var point := Vector2.RIGHT.rotated(angle) * 11.0
			draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), Color(1.0, 0.95, 0.7, alpha))


## The star bolt: flies from the hero to the blast point, then calls `arrived(point)`.
## Projectile art shows reach, so it ignores the combat-effects setting (like arrows).
class StarBolt extends Node2D:
	var target := Vector2.ZERO
	var speed := 900.0
	var owner_body: Node2D
	var arrived: Callable
	var _sprite: AnimatedSprite2D

	func _init() -> void:
		name = "StarBolt"
		add_to_group("room_effects")
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func launch(source: Node2D, start: Vector2, end: Vector2, shot_speed: float, on_arrive: Callable) -> void:
		owner_body = source
		global_position = start
		target = end
		speed = maxf(1.0, shot_speed)
		arrived = on_arrive
		_sprite = AnimatedSprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.sprite_frames = AstralFx.frames("star_bolt")
		_sprite.scale = Vector2.ONE * float(AstralFx.KINDS.star_bolt.scale)
		_sprite.rotation = (end - start).angle() if start.distance_squared_to(end) > 0.01 else 0.0
		add_child(_sprite)
		_sprite.play("default")
		if start.distance_squared_to(end) <= 0.01:
			_arrive()

	func _physics_process(delta: float) -> void:
		if owner_body == null or not is_instance_valid(owner_body) or (owner_body.has_method("is_combat_active") and not owner_body.is_combat_active()):
			queue_free()
			return
		var step := speed * delta
		if global_position.distance_to(target) <= step:
			global_position = target
			_arrive()
			return
		global_position += (target - global_position).normalized() * step

	func _arrive() -> void:
		if is_queued_for_deletion():
			return
		if arrived.is_valid():
			arrived.call(target)
		queue_free()
