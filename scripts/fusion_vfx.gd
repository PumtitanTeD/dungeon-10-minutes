class_name FusionVFX
extends RefCounted
## Batch 2 fusion and status art.
## Effects that show attack reach (projectiles, Chain Blade sweep, Thunder Lash lightning)
## ignore PixelVFX.effects_enabled, like arrows. Bursts and status effects follow the setting.

const FRAMES := {
	"vine_arrow": preload("res://assets/pixel/vinelash_bow/vine_arrow/vine_arrow_frames.tres"),
	"rune_wave": preload("res://assets/pixel/runeblade/rune_wave/rune_wave_frames.tres"),
	"energy_blade": preload("res://assets/pixel/storm_edge/energy_blade/energy_blade_frames.tres"),
	"rune_burst": preload("res://assets/pixel/runeblade/rune_burst/rune_burst_frames.tres"),
	"arcane_burst": preload("res://assets/pixel/arcane_barrage/arcane_burst/arcane_burst_frames.tres"),
	"sweep": preload("res://assets/pixel/chain_blade/sweep/sweep_frames.tres"),
	"lightning": preload("res://assets/pixel/thunder_lash/lightning/lightning_frames.tres"),
	"burn": preload("res://assets/pixel/status/burn/burn_frames.tres"),
	"heal": preload("res://assets/pixel/status/heal/heal_frames.tres"),
}
## EffectProjectile kind -> projectile art, and the burst it plays on explode.
const PROJECTILE_ART := {"wave": "rune_wave", "blade": "energy_blade"}
const EXPLODE_ART := {"wave": "rune_burst"}
## Radius of each burst's largest frame, in art pixels (measured from the files).
const BURST_ART_RADIUS := {"rune_burst": 57.0, "arcane_burst": 52.0}
## Sweep ring radius in the 256x256 file; scaled to attack_range.
const SWEEP_ART_RADIUS := 110.0
## Lightning file is 128 px long; stretched to the segment length.
const LIGHTNING_ART_LENGTH := 128.0
const LIGHTNING_THICKNESS := 0.6
## Same on-screen size as the archer arrow.
const PROJECTILE_SCALE := 0.33
const STATUS_SCALE := 0.5
const BURN_OFFSET := Vector2(0, -30)
const HEAL_OFFSET := Vector2(0, -10)
const HEAL_NODE := "HealVFX"
const CARDINAL_ANGLE := {"right": 0.0, "down": PI * 0.5, "left": PI, "up": -PI * 0.5}


static func sprite(kind: String, animation := "default") -> AnimatedSprite2D:
	var result := AnimatedSprite2D.new()
	result.name = kind.to_pascal_case()
	result.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	result.sprite_frames = FRAMES[kind]
	result.animation = animation
	return result


## Directional projectile art: nearest cardinal frames, rotated onto the exact direction.
static func directional(kind: String, direction: Vector2) -> AnimatedSprite2D:
	var facing := PixelAnimator.direction_name(direction)
	var result := sprite(kind, facing)
	result.scale = Vector2.ONE * PROJECTILE_SCALE
	result.rotation = wrapf(direction.angle() - float(CARDINAL_ANGLE[facing]), -PI, PI)
	result.play()
	return result


## Centered explosion scaled so its largest frame matches the blast radius. Follows the setting.
static func spawn_burst(world: Node, kind: String, center: Vector2, radius: float) -> AnimatedSprite2D:
	if world == null or not PixelVFX.effects_enabled or radius <= 0.0:
		return null
	var result := sprite(kind)
	result.add_to_group("room_effects")
	result.scale = Vector2.ONE * (radius / float(BURST_ART_RADIUS[kind]))
	world.add_child(result)
	result.global_position = center
	result.animation_finished.connect(result.queue_free)
	result.play()
	return result


## Chain Blade ring on the hero, ring radius = attack_range. Always visible (shows reach).
static func spawn_sweep(parent: Node2D, radius: float, duration: float) -> AnimatedSprite2D:
	var result := sprite("sweep")
	result.scale = Vector2.ONE * (radius / SWEEP_ART_RADIUS)
	result.speed_scale = _fit_speed(result, duration)
	parent.add_child(result)
	result.animation_finished.connect(result.queue_free)
	result.play()
	return result


## Lightning stretched between two world points. Always visible (shows the chain).
static func spawn_lightning(world: Node, from: Vector2, to: Vector2, duration: float) -> AnimatedSprite2D:
	if world == null or from.distance_to(to) < 1.0:
		return null
	var result := sprite("lightning")
	result.add_to_group("room_effects")
	result.scale = Vector2(from.distance_to(to) / LIGHTNING_ART_LENGTH, LIGHTNING_THICKNESS)
	result.rotation = (to - from).angle()
	world.add_child(result)
	result.global_position = (from + to) * 0.5
	result.play()
	result.get_tree().create_timer(duration).timeout.connect(result.queue_free)
	return result


## Heal sparkle on lifesteal and regen ticks. One at a time per target; follows the setting.
static func spawn_heal(target: Node2D) -> AnimatedSprite2D:
	if target == null or not PixelVFX.effects_enabled:
		return null
	var existing := target.get_node_or_null(HEAL_NODE) as AnimatedSprite2D
	if existing != null and not existing.is_queued_for_deletion():
		return existing
	var result := sprite("heal")
	result.name = HEAL_NODE
	result.scale = Vector2.ONE * STATUS_SCALE
	result.position = HEAL_OFFSET
	target.add_child(result)
	result.animation_finished.connect(result.queue_free)
	result.play()
	return result


static func _fit_speed(target: AnimatedSprite2D, duration: float) -> float:
	var frames := target.sprite_frames
	var count := float(frames.get_frame_count(target.animation))
	return count / maxf(frames.get_animation_speed(target.animation) * duration, 0.01)
