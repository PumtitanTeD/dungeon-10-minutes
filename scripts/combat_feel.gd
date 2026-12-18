class_name CombatFeel
extends RefCounted
## v0.8 combat feel (Batch 6 art: vfx/dash_dust, vfx/player_hit). Timings live in RunConfig.
## The "Combat effects" setting (PixelVFX.effects_enabled) hides the dust, after-images,
## the hit burst, the screen shake and the red vignette. The white hit flash is always shown
## (Player), because it is essential feedback.

const FRAMES := {
	"dash_dust": preload("res://assets/pixel/vfx/dash_dust/dash_dust_frames.tres"),
	"player_hit": preload("res://assets/pixel/vfx/player_hit/player_hit_frames.tres"),
}
## 128 px art shown at 64 px (art is at most 2x its on-screen size).
const VFX_SCALE := 0.5
## Dust sits at the hero's feet (ground marker is ~33 px below the origin).
const DUST_OFFSET := Vector2(0, 22)
const HIT_OFFSET := Vector2(0, -6)
const HIT_NODE := "PlayerHitVFX"
const AFTERIMAGE_GROUP := "dash_afterimages"
## Canvas item shader: mixes the sprite toward white by `flash` (0..1). Alpha is kept.
## v0.8.5: the same material carries the hero colour skin (hue turn of the saturated parts;
## skin tones and greys are kept). skin_on = 0.0 leaves the painted colours untouched.
const FLASH_SHADER := "shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float skin_on = 0.0;
uniform float skin_hue = 0.0;
uniform float skin_sat = 1.0;
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	vec4 color = texture(TEXTURE, UV) * COLOR;
	if (skin_on > 0.5) {
		vec3 hsv = rgb2hsv(color.rgb);
		float skin = (1.0 - smoothstep(0.02, 0.05, abs(hsv.x - 0.07))) * (1.0 - smoothstep(0.55, 0.7, hsv.y)) * step(0.35, hsv.z);
		float mask = smoothstep(0.18, 0.35, hsv.y) * (1.0 - skin);
		vec3 turned = hsv2rgb(vec3(fract(hsv.x + skin_hue), clamp(hsv.y * skin_sat, 0.0, 1.0), hsv.z));
		color.rgb = mix(color.rgb, turned, mask);
	}
	COLOR = vec4(mix(color.rgb, vec3(1.0), flash), color.a);
}
"

static var _flash_shader: Shader


static func enabled() -> bool:
	return PixelVFX.effects_enabled


static func sprite(kind: String) -> AnimatedSprite2D:
	var result := AnimatedSprite2D.new()
	result.name = kind.to_pascal_case()
	result.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	result.sprite_frames = FRAMES[kind]
	result.animation = "default"
	result.scale = Vector2.ONE * VFX_SCALE
	return result


## Dust puff where the dash starts. Follows the setting.
static func spawn_dash_dust(world: Node, start: Vector2) -> AnimatedSprite2D:
	if world == null or not enabled():
		return null
	var result := sprite("dash_dust")
	result.add_to_group("room_effects")
	world.add_child(result)
	result.global_position = start + DUST_OFFSET
	result.animation_finished.connect(result.queue_free)
	result.play()
	return result


## Hit burst on the hero (one at a time). Follows the setting.
static func spawn_player_hit(target: Node2D) -> AnimatedSprite2D:
	if target == null or not enabled():
		return null
	var existing := target.get_node_or_null(HIT_NODE) as AnimatedSprite2D
	if existing != null and not existing.is_queued_for_deletion():
		existing.frame = 0
		existing.play()
		return existing
	var result := sprite("player_hit")
	result.name = HIT_NODE
	result.position = HIT_OFFSET
	result.z_index = 1
	target.add_child(result)
	result.animation_finished.connect(result.queue_free)
	result.play()
	return result


## Tinted copy of the hero's current frame that fades out. Follows the setting.
static func spawn_afterimage(world: Node, source: AnimatedSprite2D) -> Sprite2D:
	if world == null or source == null or not enabled() or source.sprite_frames == null:
		return null
	var config := GameData.run_config()
	var ghost := Sprite2D.new()
	ghost.name = "DashAfterimage"
	ghost.texture = source.sprite_frames.get_frame_texture(source.animation, source.frame)
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.centered = source.centered
	ghost.offset = source.offset
	ghost.flip_h = source.flip_h
	ghost.flip_v = source.flip_v
	ghost.modulate = config.dash_afterimage_tint
	ghost.add_to_group("room_effects")
	ghost.add_to_group(AFTERIMAGE_GROUP)
	world.add_child(ghost)
	# Same layer as the hero (a negative z_index would hide it under the floor tiles), drawn
	# just before the hero so the hero stays on top.
	var actor := source.get_parent()
	if actor != null and actor.get_parent() == world:
		world.move_child(ghost, actor.get_index())
	ghost.global_transform = source.global_transform
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, config.dash_afterimage_time)
	tween.tween_callback(ghost.queue_free)
	return ghost


## Small screen shake on the camera (offset only, never moves the world). Follows the setting
## and Reduce motion. pixels / seconds < 0: the hit values from RunConfig (boss kills pass more).
static func shake(camera: Camera2D, pixels := -1.0, seconds := -1.0) -> Tween:
	if camera == null or not enabled() or UiAnim.reduce_motion:
		return null
	var config := GameData.run_config()
	var power := config.hit_shake_pixels if pixels < 0.0 else pixels
	var time := config.hit_shake_time if seconds < 0.0 else seconds
	var tween := camera.create_tween()
	# Real time, so a shake during slow motion keeps its length.
	tween.set_ignore_time_scale(true)
	var steps := 4 if time <= 0.2 else 8
	for index in range(steps):
		var strength := power * (1.0 - float(index) / float(steps))
		tween.tween_property(camera, "offset", Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * strength, time / float(steps + 1))
	tween.tween_property(camera, "offset", Vector2.ZERO, time / float(steps + 1))
	return tween


## Shared material for the white hit flash (set once, so the shader compiles at run start).
static func flash_material() -> ShaderMaterial:
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = FLASH_SHADER
	var material := ShaderMaterial.new()
	material.shader = _flash_shader
	material.set_shader_parameter("flash", 0.0)
	return material


## v0.8.5: the hero colour skin on a flash material (on = false restores the painted colours).
static func set_skin(material: Material, on: bool, hue := 0.0, saturation := 1.0) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	shader_material.set_shader_parameter("skin_on", 1.0 if on else 0.0)
	shader_material.set_shader_parameter("skin_hue", hue)
	shader_material.set_shader_parameter("skin_sat", saturation)


## v0.8.2b soft screen-edge tint (Heart Frenzy and low HP): `tint` on the outer `edge`
## fraction of each side, fading to clear inside. Strength = the node's modulate alpha.
const EDGE_SHADER := "shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.85, 0.05, 0.05, 1.0);
uniform float edge = 0.15;
void fragment() {
	float d = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float a = 1.0 - smoothstep(0.0, max(edge, 0.001), d);
	COLOR = vec4(tint.rgb, a * a * COLOR.a);
}
"

static var _edge_shader: Shader


## Full-screen ColorRect with the edge tint (hidden, strength 0).
static func edge_tint(node_name: String, tint: Color, edge: float) -> ColorRect:
	if _edge_shader == null:
		_edge_shader = Shader.new()
		_edge_shader.code = EDGE_SHADER
	var rect := ColorRect.new()
	rect.name = node_name
	rect.color = Color.WHITE
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = _edge_shader
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("edge", edge)
	rect.material = material
	rect.modulate.a = 0.0
	rect.visible = false
	return rect


## Red edge vignette texture (transparent centre, red edges).
static func vignette_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(0.85, 0.05, 0.05, 0.0), Color(0.85, 0.05, 0.05, 0.0), Color(0.85, 0.05, 0.05, 0.9)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.95, 0.95)
	texture.width = 128
	texture.height = 72
	return texture
