class_name BossFx
extends RefCounted
## v0.8.3 boss skill VFX (owner Batches B1-B4, assets/pixel/vfx/boss/<theme>/<effect>/NN.png,
## unchanged files). Frame counts are listed here (exported builds cannot list PNG folders).
## Owner review notes applied in code:
## - steam_cloud_glow and spore_cloud_glow draw at CLOUD_ALPHA so floor telegraphs stay visible;
## - prayer_beam, laser, chain_link and fire_wave tile left-right (Strip);
## - pillar_fall is moved down in code so the pillar lands on frame 03 (PillarFall);
## - Mirror Images clones are the boss sprite tinted cyan (BossKit), clone_shimmer is sparkle.

const FOLDER := "res://assets/pixel/vfx/boss/"
const CLOUD_ALPHA := 0.65
## kind -> [frame count, fps, loop]
const KINDS := {
	"stone/ceiling_debris": [6, 18.0, false], "stone/hammer_slam": [6, 18.0, false],
	"stone/pillar_dust": [5, 16.0, false], "stone/pillar_fall": [5, 12.0, false],
	"stone/rune_circle_erupt": [6, 18.0, false], "stone/rune_cleave": [6, 22.0, false],
	"stone/shield_charge_trail": [4, 16.0, false], "stone/shockwave_ring": [6, 14.0, false],
	"stone/stone_spike": [5, 18.0, false],
	"arcane/arcane_orb": [4, 12.0, true], "arcane/blink": [6, 20.0, false],
	"arcane/clone_shimmer": [4, 10.0, true], "arcane/gravity_burst": [6, 18.0, false],
	"arcane/gravity_well": [8, 12.0, true], "arcane/laser": [4, 16.0, true],
	"arcane/meteor": [4, 14.0, true], "arcane/meteor_impact": [6, 18.0, false],
	"arcane/prayer_beam": [4, 12.0, true], "arcane/star_orb": [4, 12.0, true],
	"forged/chain_hook_head": [1, 1.0, true], "forged/chain_link": [1, 1.0, true],
	"forged/fire_wave": [4, 12.0, true], "forged/furnace_pulse": [6, 18.0, false],
	"forged/lava_pool": [4, 8.0, true], "forged/piston_impact": [5, 18.0, false],
	"forged/slag_ball": [4, 12.0, true], "forged/steam_cloud_glow": [4, 8.0, true],
	"forged/steam_column": [6, 16.0, false],
	"root/branch_sweep": [6, 20.0, false], "root/heart_blossom": [4, 8.0, true],
	"root/heart_blossom_burst": [6, 18.0, false], "root/root_snare": [6, 16.0, false],
	"root/root_spike": [5, 18.0, false], "root/seed": [1, 1.0, true],
	"root/spore_cloud_glow": [4, 8.0, true], "root/thorn_bush": [3, 6.0, true],
	"root/thorn_bush_break": [4, 16.0, false], "root/thorn_lance": [5, 20.0, false],
	"root/vine_ring": [6, 12.0, true],
}

static var _frames: Dictionary = {}


static func texture(kind: String, index := 0) -> Texture2D:
	return RunWarmup.fetch(FOLDER + "%s/%02d.png" % [kind, index]) as Texture2D


static func frames(kind: String) -> SpriteFrames:
	if _frames.has(kind):
		return _frames[kind]
	var info: Array = KINDS[kind]
	var result := SpriteFrames.new()
	result.set_animation_speed("default", float(info[1]))
	result.set_animation_loop("default", bool(info[2]))
	for index in range(int(info[0])):
		result.add_frame("default", texture(kind, index))
	_frames[kind] = result
	return result


static func art_size(kind: String) -> Vector2:
	return texture(kind).get_size()


## Plays an effect at a world point, `width` px wide on screen (height keeps the art ratio).
## One-shot kinds free themselves; looping kinds live until `life` (0 = until freed).
static func spawn(world: Node, kind: String, at: Vector2, width: float, angle := 0.0, alpha := 1.0, life := 0.0, z := 2) -> AnimatedSprite2D:
	if world == null or not KINDS.has(kind):
		return null
	var sprite := AnimatedSprite2D.new()
	sprite.name = "BossFx_" + kind.get_file()
	sprite.add_to_group("room_effects")
	sprite.add_to_group("boss_fx")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = frames(kind)
	sprite.scale = Vector2.ONE * (width / maxf(1.0, art_size(kind).x))
	sprite.rotation = angle
	sprite.modulate.a = alpha
	sprite.z_index = z
	world.add_child(sprite)
	sprite.global_position = at
	sprite.play("default")
	if not bool(KINDS[kind][2]):
		sprite.animation_finished.connect(sprite.queue_free)
	elif life > 0.0:
		var fade := sprite.create_tween()
		fade.tween_interval(maxf(0.0, life - 0.25))
		fade.tween_property(sprite, "modulate:a", 0.0, 0.25)
		fade.tween_callback(sprite.queue_free)
	return sprite


## A tiled strip (beams, lasers, chains, fire waves): the art repeats left-right from `from`
## toward `to`, `thickness` px tall on screen. Animated kinds cycle their frames. Drawn by a
## Sprite2D with a repeating region (custom _draw texture calls rendered white in the run scene).
class Strip extends Node2D:
	var kind := ""
	var length := 100.0
	var thickness := 24.0
	var alpha := 1.0
	var _time := 0.0
	var _sprite: Sprite2D
	var _frame := -1

	func setup(world: Node, strip_kind: String, from: Vector2, to: Vector2, strip_thickness: float, life := 0.0, strip_alpha := 1.0) -> Strip:
		kind = strip_kind
		name = "BossStrip_" + kind.get_file()
		add_to_group("room_effects")
		add_to_group("boss_fx")
		z_index = 3
		thickness = strip_thickness
		alpha = strip_alpha
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_sprite.centered = false
		_sprite.region_enabled = true
		_sprite.modulate.a = alpha
		add_child(_sprite)
		_set_frame(0)
		world.add_child(self)
		place(from, to)
		if life > 0.0:
			var fade := create_tween()
			fade.tween_interval(maxf(0.0, life - 0.2))
			fade.tween_property(self, "modulate:a", 0.0, 0.2)
			fade.tween_callback(queue_free)
		return self

	func _set_frame(index: int) -> void:
		if index == _frame:
			return
		_frame = index
		_sprite.texture = BossFx.texture(kind, index)

	func place(from: Vector2, to: Vector2) -> void:
		global_position = from
		length = maxf(1.0, from.distance_to(to))
		rotation = (to - from).angle() if from.distance_squared_to(to) > 0.01 else rotation
		var art := _sprite.texture.get_size()
		var scale_value := thickness / maxf(1.0, art.y)
		_sprite.scale = Vector2.ONE * scale_value
		_sprite.position = Vector2(0.0, -thickness * 0.5)
		_sprite.region_rect = Rect2(0.0, 0.0, length / scale_value, art.y)

	func _process(delta: float) -> void:
		_time += delta
		var info: Array = BossFx.KINDS[kind]
		if int(info[0]) > 1:
			_set_frame(int(_time * float(info[1])) % int(info[0]))


## pillar_fall: the art barely moves inside its frames, so the pillar drops in code and lands
## on frame 03 (the impact frame); frame 04 then holds while it stands as an obstacle.
class PillarFall extends Node2D:
	const LAND_FRAME := 3
	var drop := 120.0
	var _sprite: Sprite2D
	var _time := 0.0
	var _fps := 12.0
	var landed := false

	func setup(world: Node, at: Vector2, width: float) -> PillarFall:
		name = "BossPillarFall"
		add_to_group("room_effects")
		add_to_group("boss_fx")
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = 3
		_fps = float(BossFx.KINDS["stone/pillar_fall"][1])
		_sprite = Sprite2D.new()
		_sprite.texture = BossFx.texture("stone/pillar_fall", 0)
		var scale_value := width / maxf(1.0, _sprite.texture.get_width())
		_sprite.scale = Vector2.ONE * scale_value
		# Feet of the pillar at the node origin.
		_sprite.offset = Vector2(0.0, -_sprite.texture.get_height() * 0.5)
		add_child(_sprite)
		world.add_child(self)
		global_position = at
		_apply()
		return self

	## Seconds until the pillar lands (frame 03).
	func land_time() -> float:
		return float(LAND_FRAME) / _fps

	func _process(delta: float) -> void:
		if landed:
			return
		_time += delta
		_apply()

	func _apply() -> void:
		var frame := mini(int(_time * _fps), 4)
		_sprite.texture = BossFx.texture("stone/pillar_fall", frame)
		var t := clampf(_time / land_time(), 0.0, 1.0)
		_sprite.position.y = -drop * (1.0 - t * t)
		if frame >= 4:
			landed = true
			_sprite.position.y = 0.0
