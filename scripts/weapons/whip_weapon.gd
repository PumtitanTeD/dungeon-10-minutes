class_name WhipWeapon
extends WeaponBase
## Vine Whip: a straight strip in the attack direction that hits every enemy on it.
## Strike art: res://assets/pixel/whip/whip_strike (handle at frame centre, tip at the edge).

const STRIKE_FRAMES := preload("res://assets/pixel/whip/whip_strike/whip_strike_frames.tres")
## Distance in art pixels from the handle (frame centre) to the vine tip.
const ART_REACH := 128.0
const STRIKE_FRAME_COUNT := 4.0
const CARDINALS := {"down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP}

@export var line_width := 24.0
## Length of the strike animation in seconds.
@export var flash_time := 0.16
## Lv5: strike front and back at once (set by WeaponRig).
var front_back := false

var _directions: Array[Vector2] = []
var _last_hit_count := 0
var _last_targets: Array[Node2D] = []
var _strikes: Array[AnimatedSprite2D] = []


func _perform_attack(direction: Vector2) -> void:
	GameAudio.play_sfx("sword")
	_directions = [direction]
	if front_back:
		_directions.append(-direction)
	_clear_strikes()
	for strike_direction in _directions:
		_spawn_strike(strike_direction)
	strike(_directions)


## Applies one whip strike along each direction. Returns every enemy hit.
func strike(directions: Array[Vector2]) -> Array[Node2D]:
	_last_hit_count = 0
	_last_targets.clear()
	var combat_owner := get_parent()
	if combat_owner == null or (combat_owner.has_method("is_combat_active") and not combat_owner.is_combat_active()):
		return _last_targets
	var seen := {}
	for strike_direction in directions:
		for target in CombatQuery.line(get_world_2d(), global_position, strike_direction, attack_range, line_width):
			if seen.has(target.get_instance_id()):
				continue
			seen[target.get_instance_id()] = true
			var applied := false
			if combat_owner.has_method("apply_weapon_damage"):
				applied = combat_owner.apply_weapon_damage(target, damage, weapon_type if weapon_type != "" else "whip", lifesteal, self, _attack_count)
			else:
				applied = target.take_damage(damage)
			if applied:
				_last_hit_count += 1
				_last_targets.append(target)
	return _last_targets


## Strike sprites currently playing (one per direction).
func active_strikes() -> Array[AnimatedSprite2D]:
	var live: Array[AnimatedSprite2D] = []
	for sprite in _strikes:
		if is_instance_valid(sprite) and not sprite.is_queued_for_deletion():
			live.append(sprite)
	_strikes = live
	return _strikes


## Plays the strike art at the handle. The nearest cardinal frame set is used and
## rotated by the remaining angle, so the vine lies on the hit line. Scale makes the
## tip reach attack_range.
## Deliberately ignores PixelVFX.effects_enabled: the strike shows the whip's reach
## (like arrows for the bow), so it stays visible when combat effects are off.
func _spawn_strike(direction: Vector2) -> void:
	var facing := PixelAnimator.direction_name(direction)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "WhipStrike"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = STRIKE_FRAMES
	sprite.animation = facing
	sprite.rotation = wrapf(direction.angle() - (CARDINALS[facing] as Vector2).angle(), -PI, PI)
	sprite.scale = Vector2.ONE * (attack_range / ART_REACH)
	var fps := STRIKE_FRAMES.get_animation_speed(facing)
	sprite.speed_scale = STRIKE_FRAME_COUNT / maxf(fps * flash_time, 0.01)
	sprite.animation_finished.connect(sprite.queue_free)
	add_child(sprite)
	sprite.play()
	_strikes.append(sprite)


func _clear_strikes() -> void:
	for sprite in _strikes:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_strikes.clear()


func reset_weapon() -> void:
	super.reset_weapon()
	_clear_strikes()
