class_name ActorFeet
extends RefCounted
## v0.8.5b: actors move on their feet. The sprite is centred on the body origin, so the drawn
## feet sit below the origin (about one cell for the hero). Before 0.8.5b the movement collider
## was centred on the origin, so walls, pillars and props stopped the hero about one cell early
## (phone test 0.8.5-alpha.1). Now the movement collider is a small box whose bottom is the
## drawn feet line; the origin stays where it was, so aim, weapons, hits and effects keep their
## old place. Cell lookups (flow field, floor gimmicks, grass) use ground() and anything that
## places an actor on a cell uses place().

## Movement box size per kind (px): width x height, bottom on the feet line.
const BOX := {"hero": Vector2(24, 14), "enemy": Vector2(22, 12), "boss": Vector2(44, 18)}


## Feet line below the body origin (px), from the animator's first idle frame: the bottom of
## the opaque art (AtlasTexture margin + region) on the centred canvas, x the node scale.
static func feet_y(animator: AnimatedSprite2D) -> float:
	if animator == null or animator.sprite_frames == null:
		return 0.0
	var frames := animator.sprite_frames
	var animation := "idle_down" if frames.has_animation("idle_down") else String(animator.animation)
	if not frames.has_animation(animation) or frames.get_frame_count(animation) == 0:
		return 0.0
	var texture := frames.get_frame_texture(animation, 0)
	if texture == null:
		return 0.0
	var canvas := texture.get_size()
	var bottom := canvas.y
	if texture is AtlasTexture:
		var atlas := texture as AtlasTexture
		bottom = atlas.margin.position.y + atlas.region.size.y
	var local := bottom - canvas.y * 0.5 + animator.offset.y
	return animator.position.y + local * animator.scale.y


## Puts the body's movement collider on its drawn feet and stores the ground offset on the body
## (property foot_offset = the collider centre). Each body gets its own shape.
static func apply(body: CollisionObject2D, shape_node: CollisionShape2D, animator: AnimatedSprite2D, kind: String) -> Vector2:
	var box: Vector2 = BOX.get(kind, BOX.enemy)
	var feet := feet_y(animator)
	if feet <= box.y * 0.5:
		feet = box.y * 0.5
	var shape := RectangleShape2D.new()
	shape.size = box
	shape_node.shape = shape
	shape_node.position = Vector2(0.0, feet - box.y * 0.5)
	body.set("foot_offset", shape_node.position)
	return shape_node.position


## The point an actor stands on (its movement collider centre); the origin for other nodes.
static func ground(unit: Node2D) -> Vector2:
	if unit == null:
		return Vector2.ZERO
	var offset: Variant = unit.get("foot_offset")
	return unit.global_position + (offset as Vector2 if offset is Vector2 else Vector2.ZERO)


## Body origin that puts the actor's feet on `point` (a cell centre, a spawn marker).
static func place(unit: Node2D, point: Vector2) -> Vector2:
	var offset: Variant = unit.get("foot_offset") if unit != null else null
	return point - (offset as Vector2 if offset is Vector2 else Vector2.ZERO)
