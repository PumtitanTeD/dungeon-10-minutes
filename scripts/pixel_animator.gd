class_name PixelAnimator
extends AnimatedSprite2D

const FRAME_SIZE := Vector2i(32, 32)
const DIRECTIONS := ["down", "left", "right", "up"]
const STATES := ["idle", "walk", "attack", "hurt", "dash", "death"]
const STATE_FPS := {"idle": 5.0, "walk": 9.0, "attack": 16.0, "hurt": 18.0, "dash": 18.0, "death": 8.0}
## Approved source art (editor, tools and tests only; excluded from the APK since v0.8.3b).
const SOURCE_FRAMES := {
	"warrior": "res://assets/pixel/m58/warrior/warrior_sprite_frames.tres",
	"archer": "res://assets/pixel/m58/archer/archer_sprite_frames.tres",
	"vine_warden": "res://assets/pixel/m58/vine_warden/vine_warden_sprite_frames.tres",
	"astral_blinker": "res://assets/pixel/m58/astral_blinker/astral_blinker_sprite_frames.tres",
	"sporeling": "res://assets/pixel/m57/spore_puff/animations.tres",
	"stone_golem": "res://assets/pixel/m57/shard_stalker/shard_stalker_sprite_frames.tres",
	"stone_sentinel": "res://assets/pixel/m57/stone_juggernaut/stone_juggernaut_sprite_frames.tres",
	"stone_crawler": "res://assets/pixel/m57/crystal_beetle/crystal_beetle_sprite_frames.tres",
	"stone_guardian": "res://assets/pixel/m57/runic_knight/runic_knight_sprite_frames.tres",
	"temple_colossus": "res://assets/pixel/m57/cathedral_devourer/cathedral_devourer_sprite_frames.tres",
	"arcane_wisp": "res://assets/pixel/m57/drone_wisp/drone_wisp_sprite_frames.tres",
	"arcane_caster": "res://assets/pixel/m57/abyssal_mage/abyssal_mage_sprite_frames.tres",
	"arcane_drone": "res://assets/pixel/m57/crystal_spear/crystal_spear_sprite_frames.tres",
	"arcane_bishop": "res://assets/pixel/m57/aether_pontiff/aether_pontiff_sprite_frames.tres",
	"astral_nexus": "res://assets/pixel/m57/astral_leviathan/astral_leviathan_sprite_frames.tres",
	"scrap_walker": "res://assets/pixel/m57/scrap_walker/scrap_walker_sprite_frames.tres",
	"flame_turret": "res://assets/pixel/m57/flame_turret/flame_turret_sprite_frames.tres",
	"saw_crawler": "res://assets/pixel/m57/saw_crawler_quad/saw_crawler_quad_sprite_frames.tres",
	"steam_juggernaut": "res://assets/pixel/m57/steam_juggernaut_hammer/steam_juggernaut_hammer_sprite_frames.tres",
	"forge_lord": "res://assets/pixel/m57/molten_forge_lord/molten_forge_lord_sprite_frames.tres",
	"fungus_archer": "res://assets/pixel/m57/mushroom_ranger/mushroom_ranger_aligned_sprite_frames.tres",
	"root_walker": "res://assets/pixel/m57/hollow_treant/hollow_treant_aligned_sprite_frames.tres",
	"grove_warden": "res://assets/pixel/m57/verdant_paladin/verdant_paladin_aligned_sprite_frames.tres",
	"elder_treant": "res://assets/pixel/m57/heart_of_the_forest/heart_of_the_forest_aligned_sprite_frames.tres",
}
## Runtime frames used by the game: cropped, atlas-packed copies of SOURCE_FRAMES, heroes and
## enemies downscaled to about 2x their on-screen size (tools/v083b_build_runtime_frames.py).
## The factor is the SpriteFrames metadata "frame_scale"; art_scale keeps the tuned on-screen size.
const PRODUCTION_FRAMES := {
	"warrior": "res://assets/pixel/runtime/warrior/frames.tres",
	"archer": "res://assets/pixel/runtime/archer/frames.tres",
	"vine_warden": "res://assets/pixel/runtime/vine_warden/frames.tres",
	"astral_blinker": "res://assets/pixel/runtime/astral_blinker/frames.tres",
	"sporeling": "res://assets/pixel/m57/spore_puff/animations.tres",
	"stone_golem": "res://assets/pixel/runtime/stone_golem/frames.tres",
	"stone_sentinel": "res://assets/pixel/runtime/stone_sentinel/frames.tres",
	"stone_crawler": "res://assets/pixel/runtime/stone_crawler/frames.tres",
	"stone_guardian": "res://assets/pixel/runtime/stone_guardian/frames.tres",
	"temple_colossus": "res://assets/pixel/runtime/temple_colossus/frames.tres",
	"arcane_wisp": "res://assets/pixel/runtime/arcane_wisp/frames.tres",
	"arcane_caster": "res://assets/pixel/runtime/arcane_caster/frames.tres",
	"arcane_drone": "res://assets/pixel/runtime/arcane_drone/frames.tres",
	"arcane_bishop": "res://assets/pixel/runtime/arcane_bishop/frames.tres",
	"astral_nexus": "res://assets/pixel/runtime/astral_nexus/frames.tres",
	"scrap_walker": "res://assets/pixel/runtime/scrap_walker/frames.tres",
	"flame_turret": "res://assets/pixel/runtime/flame_turret/frames.tres",
	"saw_crawler": "res://assets/pixel/runtime/saw_crawler/frames.tres",
	"steam_juggernaut": "res://assets/pixel/runtime/steam_juggernaut/frames.tres",
	"forge_lord": "res://assets/pixel/runtime/forge_lord/frames.tres",
	"fungus_archer": "res://assets/pixel/runtime/fungus_archer/frames.tres",
	"root_walker": "res://assets/pixel/runtime/root_walker/frames.tres",
	"grove_warden": "res://assets/pixel/runtime/grove_warden/frames.tres",
	"elder_treant": "res://assets/pixel/runtime/elder_treant/frames.tres",
}
static var _frames_cache: Dictionary = {}

@export var actor_id := "warrior"

## Tuned on-screen scale in source-art pixels (PRODUCTION_SCALES, player.tscn). The node scale is
## art_scale / frame_scale, so downscaled runtime frames keep the same size, pivot and feet line.
var art_scale := Vector2.ONE
var frame_scale := 1.0
var _art_scale_set := false
var visual_state := "idle"
var facing := "down"
var _transient_remaining := 0.0
var _death_locked := false


func _ready() -> void:
	if not _art_scale_set:
		art_scale = scale
		_art_scale_set = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame_changed.connect(_sync_frame_flip)
	configure(actor_id)


func configure(new_actor_id: String) -> bool:
	var image_path := "res://assets/pixel/%s.png" % new_actor_id
	if not _frames_cache.has(new_actor_id):
		if PRODUCTION_FRAMES.has(new_actor_id):
			var resource_path: String = PRODUCTION_FRAMES[new_actor_id]
			var full_frames: SpriteFrames
			if ResourceLoader.load_threaded_get_status(resource_path) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_IN_PROGRESS]:
				full_frames = ResourceLoader.load_threaded_get(resource_path) as SpriteFrames
			else:
				full_frames = load(resource_path) as SpriteFrames
			var expected_animations := 24 if new_actor_id in ["warrior", "archer", "vine_warden", "astral_blinker"] else 20
			if full_frames == null or full_frames.get_animation_names().size() != expected_animations:
				push_error("Invalid production animation resource: " + resource_path)
				return false
			_frames_cache[new_actor_id] = full_frames
		else:
			var sheet := load(image_path) as Texture2D
			if sheet == null or sheet.get_size() != Vector2(128, 768):
				push_error("Invalid 32x32 animation sheet: " + image_path)
				return false
			var frames := SpriteFrames.new()
			if frames.has_animation("default"):
				frames.remove_animation("default")
			for state_index in range(STATES.size()):
				for direction_index in range(DIRECTIONS.size()):
					var animation_name: String = STATES[state_index] + "_" + DIRECTIONS[direction_index]
					frames.add_animation(animation_name)
					frames.set_animation_speed(animation_name, STATE_FPS[STATES[state_index]])
					frames.set_animation_loop(animation_name, STATES[state_index] in ["idle", "walk", "dash"])
					for frame_index in range(4):
						var atlas := AtlasTexture.new()
						atlas.atlas = sheet
						atlas.region = Rect2i(frame_index * 32, (state_index * 4 + direction_index) * 32, 32, 32)
						frames.add_frame(animation_name, atlas)
			_frames_cache[new_actor_id] = frames
	actor_id = new_actor_id
	sprite_frames = _frames_cache[new_actor_id]
	frame_scale = frames_scale(sprite_frames)
	_apply_scale()
	_death_locked = false
	_transient_remaining = 0.0
	visual_state = "idle"
	facing = "down"
	flip_h = false
	play("idle_down")
	return true


## Sets the tuned on-screen scale (source-art pixels); use this instead of writing scale.
func set_art_scale(value: float) -> void:
	art_scale = Vector2.ONE * value
	_art_scale_set = true
	_apply_scale()


func _apply_scale() -> void:
	if _art_scale_set:
		scale = art_scale / frame_scale


## Runtime frames store their downscale factor as metadata; source art is 1.0.
static func frames_scale(frames: SpriteFrames) -> float:
	if frames == null:
		return 1.0
	return float(frames.get_meta("frame_scale", 1.0))


## Background-loads every frame set in `actor_ids` (ResourceLoader threaded loading). Returns the
## paths that were requested and are not cached yet.
static func request_preload(actor_ids: Array) -> Array[String]:
	var started: Array[String] = []
	for id in actor_ids:
		var key := String(id)
		if _frames_cache.has(key) or not PRODUCTION_FRAMES.has(key):
			continue
		var path: String = PRODUCTION_FRAMES[key]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path, "SpriteFrames", true)
		started.append(path)
	return started


## True when the actor's frames are cached or finished loading (then it caches them). Never blocks.
static func is_preloaded(actor: String) -> bool:
	if _frames_cache.has(actor):
		return true
	if not PRODUCTION_FRAMES.has(actor):
		return true
	var path: String = PRODUCTION_FRAMES[actor]
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_frames_cache[actor] = ResourceLoader.load_threaded_get(path)
		return true
	# Failed or never requested: nothing to wait for (configure() loads it the normal way).
	return status != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## A texture showing `source_rect` (in source-art pixels) of one frame, for UI portraits.
static func frame_region(frames: SpriteFrames, animation: String, index: int, source_rect: Rect2) -> Texture2D:
	var texture := frames.get_frame_texture(animation, index)
	var factor := frames_scale(frames)
	var want := Rect2(source_rect.position * factor, source_rect.size * factor)
	var result := AtlasTexture.new()
	if texture is AtlasTexture:
		var source := texture as AtlasTexture
		var content := Rect2(source.margin.position, source.region.size)
		var inside := want.intersection(content)
		result.atlas = source.atlas
		result.region = Rect2(source.region.position + inside.position - content.position, inside.size)
		result.margin = Rect2(inside.position - want.position, want.size - inside.size)
	else:
		result.atlas = texture
		result.region = want
	return result


func set_motion(state: String, direction: Vector2) -> void:
	if _death_locked:
		return
	if _transient_remaining > 0.0:
		return
	visual_state = state
	facing = direction_name(direction)
	var next_animation := _animation_for(state, facing)
	if not sprite_frames.has_animation(next_animation):
		next_animation = "walk_" + facing
	if animation != next_animation or not is_playing():
		play(next_animation)
	_sync_frame_flip()


func trigger(state: String, direction: Vector2, duration: float) -> void:
	if _death_locked:
		return
	visual_state = state
	facing = direction_name(direction)
	_transient_remaining = duration
	if state == "death":
		_death_locked = true
	play(_animation_for(state, facing))
	_sync_frame_flip()


func _process(delta: float) -> void:
	_transient_remaining = maxf(0.0, _transient_remaining - delta)


func _animation_for(state: String, direction: String) -> String:
	# Two approved attack sequences contain effects facing opposite their label.
	# Reuse the genuine opposite-side frames with a pixel-perfect render flip.
	if state == "attack" and actor_id == "astral_nexus" and direction == "right":
		return "attack_left"
	if state == "attack" and actor_id == "fungus_archer" and direction == "left":
		return "attack_right"
	return state + "_" + direction


func _sync_frame_flip() -> void:
	var mirrored_attack := visual_state == "attack" and ((actor_id == "astral_nexus" and facing == "right") or (actor_id == "fungus_archer" and facing == "left"))
	var paladin_frame := actor_id == "grove_warden" and visual_state == "attack" and ((facing == "left" and frame == 1) or (facing == "right" and frame == 2))
	flip_h = mirrored_attack or paladin_frame


static func direction_name(value: Vector2) -> String:
	if absf(value.x) > absf(value.y):
		return "right" if value.x >= 0.0 else "left"
	return "down" if value.y >= 0.0 else "up"


# Enemies use this to avoid switching sides while a target crosses their centre.
# Keep the last cardinal direction until the target is clearly on another side.
static func stable_enemy_facing(target_offset: Vector2, previous: Vector2) -> Vector2:
	const TURN_DISTANCE := 14.0
	const AXIS_MARGIN := 1.2
	var current := direction_name(previous)
	var horizontal := absf(target_offset.x)
	var vertical := absf(target_offset.y)
	if horizontal < TURN_DISTANCE and vertical < TURN_DISTANCE:
		return previous
	if current in ["left", "right"]:
		if vertical > maxf(TURN_DISTANCE, horizontal * AXIS_MARGIN):
			return Vector2.DOWN if target_offset.y > 0.0 else Vector2.UP
		if horizontal >= TURN_DISTANCE:
			return Vector2.RIGHT if target_offset.x > 0.0 else Vector2.LEFT
	else:
		if horizontal > maxf(TURN_DISTANCE, vertical * AXIS_MARGIN):
			return Vector2.RIGHT if target_offset.x > 0.0 else Vector2.LEFT
		if vertical >= TURN_DISTANCE:
			return Vector2.DOWN if target_offset.y > 0.0 else Vector2.UP
	return previous
