extends CharacterBody2D

signal defeated(enemy: Node)

@export var move_speed := 92.0
@export var detection_range := 560.0
@export var attack_range := 46.0
@export var attack_damage := 10.0
@export var attack_cooldown := 0.85
@export_enum("bone_knight", "ember_slime", "arcane_sentinel", "stone_golem", "stone_sentinel", "stone_crawler", "arcane_wisp", "arcane_caster", "arcane_drone", "scrap_walker", "flame_turret", "saw_crawler", "sporeling", "fungus_archer", "root_walker") var visual_type := "bone_knight"

## Elite rooms: set before the enemy enters the tree (values from RunConfig).
var elite := false
var elite_hp_mult := 2.5
var elite_damage_mult := 1.5
var elite_tint := Color(1.0, 0.55, 0.5, 1.0)
## v0.8 mode and Endless tier multipliers, set by the controller before the enemy enters the tree.
var hp_mult := 1.0
var damage_mult := 1.0
## v0.8.2 archetype ("" = the theme's melee enemy): kiter, flanker, shield, trapper.
## Placeholder look: the theme sprite with an archetype tint and a drawn marker (art: Batch E1).
var archetype := ""
## Flankers come in pairs: +1 goes to the player's left, -1 to the right.
var flank_side := 1.0
## v0.8.2b Bounty twist: the marked enemy (HP x twist.bounty.hp_mult, glowing mark).
var bounty := false
## v0.8.2 soft separation push, set every physics frame by the EnemyDirector.
var separation := Vector2.ZERO
## Fallback steering (A*) when no EnemyDirector is present (old tests, menus).
var navigator := EnemyNavigator.new()
var _attack_cooldown_remaining := 0.0
var _special_cooldown := 0.0
var _dead := false
var _hit_flash_remaining := 0.0
var _target: CharacterBody2D
var _facing := Vector2.DOWN
var _attack_generation := 0
## Telegraph in progress: seconds left, what fires at the end, and its locked direction/point.
var _telegraph_left := 0.0
var _telegraph_kind := ""
var _telegraph_dir := Vector2.ZERO
var _telegraph_point := Vector2.ZERO
var _lunge_left := 0.0
var _lunge_hit := false
var _token_release_at := -1.0
var _token_since := -1.0
var _shield_facing := Vector2.DOWN
var _block_flash := 0.0
var _flank_angle := 120.0
## Scene stats captured on the first _ready, restored when a pooled enemy is reused.
var _base: Dictionary = {}
## v0.8.4 map effects: spore slow (fraction, seconds left) and the wander goal while the hero is
## hidden in tall grass.
var _hazard_slow := 0.0
var _hazard_slow_left := 0.0
var _wander_dir := Vector2.ZERO
var _wander_left := 0.0

const ARCHETYPES := ["kiter", "flanker", "shield", "trapper"]
const ARCHETYPE_TINT := {"kiter": Color(0.62, 0.95, 1.0), "flanker": Color(0.86, 0.66, 1.0), "shield": Color(0.78, 0.82, 0.9), "trapper": Color(0.7, 1.0, 0.62)}
const TELEGRAPH_COLOR := Color(1.0, 0.42, 0.28, 0.85)
const PRODUCTION_SCALES := {"stone_golem": 0.145, "stone_sentinel": 0.32, "stone_crawler": 0.175, "sporeling": 0.72, "arcane_wisp": 0.26, "arcane_caster": 0.16, "arcane_drone": 0.16, "scrap_walker": 0.18, "flame_turret": 0.18, "saw_crawler": 0.17, "fungus_archer": 0.28, "root_walker": 0.25}
const PRODUCTION_OFFSETS := {"stone_golem": 6.0, "stone_sentinel": 3.0, "stone_crawler": 3.0, "arcane_caster": 4.0, "arcane_drone": 3.0, "scrap_walker": 3.0, "flame_turret": 5.0, "saw_crawler": 6.0, "root_walker": 6.0}
const DELAYED_HIT_ACTORS := ["stone_golem", "stone_sentinel", "stone_crawler", "arcane_wisp", "arcane_caster", "arcane_drone", "scrap_walker", "flame_turret", "saw_crawler"]
const TRAP_SCRIPT := preload("res://scripts/slow_trap.gd")

@onready var health: HealthComponent = $Health
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
## v0.8.5b: centre of the movement collider (on the drawn feet), from the origin (ActorFeet).
var foot_offset := Vector2.ZERO
@onready var hurtbox: DamageHurtbox = $Hurtbox
@onready var pixel_animator: PixelAnimator = $PixelAnimator


func _ready() -> void:
	if not health.damaged.is_connected(_on_damaged):
		health.damaged.connect(_on_damaged)
		health.died.connect(_on_died)
	if _base.is_empty():
		_base = {"move_speed": move_speed, "attack_damage": attack_damage, "attack_cooldown": attack_cooldown, "max_health": health.max_health}
	else:
		move_speed = _base.move_speed
		attack_damage = _base.attack_damage
		attack_cooldown = _base.attack_cooldown
		health.max_health = _base.max_health
		health.reset_health()
	collision_mask |= RoomLayout.PIT_LAYER
	_target = get_tree().get_first_node_in_group("player") as CharacterBody2D
	pixel_animator.set_art_scale(float(PRODUCTION_SCALES.get(visual_type, 1.5)))
	pixel_animator.position.y = float(PRODUCTION_OFFSETS.get(visual_type, 0.0))
	pixel_animator.configure(visual_type)
	ActorFeet.apply(self, collision_shape, pixel_animator, "enemy")
	hurtbox.configure_actor(visual_type)
	# v0.8.1 tuning (config/tuning.csv): every factor is 1.0 with the default values.
	var tuning := GameData.enemy_tuning()
	if not is_equal_approx(tuning.hp_factor(visual_type), 1.0):
		health.max_health *= tuning.hp_factor(visual_type)
		health.reset_health()
	attack_damage *= tuning.damage_factor(visual_type)
	move_speed *= tuning.speed_factor(visual_type)
	attack_cooldown *= tuning.cooldown_factor()
	var tint := Color.WHITE
	if archetype in ARCHETYPE_TINT:
		tint = ARCHETYPE_TINT[archetype]
		var difficulty := GameData.difficulty()
		if archetype == "shield":
			move_speed *= difficulty.ai_shield_speed_mult
		elif archetype == "flanker":
			_flank_angle = lerpf(difficulty.ai_flanker_angle_min, difficulty.ai_flanker_angle_max, float(get_instance_id() % 100) / 99.0)
		# Specials wait a moment after spawning so a room does not open with a volley.
		_special_cooldown = 1.0 + float(get_instance_id() % 7) * 0.15
	if elite:
		health.max_health *= elite_hp_mult
		health.reset_health()
		attack_damage *= elite_damage_mult
		tint *= elite_tint
	pixel_animator.self_modulate = tint
	if not is_equal_approx(hp_mult, 1.0) or not is_equal_approx(damage_mult, 1.0):
		health.max_health *= hp_mult
		health.reset_health()
		attack_damage *= damage_mult
	if bounty:
		health.max_health *= GameData.feedback().bounty_hp_mult
		health.reset_health()
	if visual_type in ["scrap_walker", "flame_turret", "saw_crawler", "fungus_archer", "root_walker"]:
		hurtbox.position.y = pixel_animator.position.y
	queue_redraw()


func _process(delta: float) -> void:
	if has_meta("mark_until"):
		if float(get_meta("mark_until")) <= Time.get_ticks_msec() / 1000.0:
			remove_meta("mark_until")
		queue_redraw()
	if _hit_flash_remaining > 0.0:
		_hit_flash_remaining = maxf(0.0, _hit_flash_remaining - delta)
		queue_redraw()
	if _block_flash > 0.0:
		_block_flash = maxf(0.0, _block_flash - delta)
		queue_redraw()
	if _telegraph_left > 0.0 or archetype == "shield" or bounty:
		queue_redraw()


func director() -> EnemyDirector:
	return EnemyDirector.find(get_tree()) if is_inside_tree() else null


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _physics_process(delta: float) -> void:
	_hazard_slow_left = maxf(0.0, _hazard_slow_left - delta)
	_attack_cooldown_remaining = maxf(0.0, _attack_cooldown_remaining - delta)
	_special_cooldown = maxf(0.0, _special_cooldown - delta)
	if _dead:
		velocity = Vector2.ZERO
		return
	_update_token()
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if _target == null or (_target.has_method("is_combat_active") and not _target.is_combat_active()):
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
		return
	var offset := _target.global_position - global_position
	if offset.length_squared() > 0.001:
		_facing = PixelAnimator.stable_enemy_facing(offset, _facing)
	if archetype == "shield":
		_turn_shield(offset, delta)
	var distance := offset.length()
	if _lunge_left > 0.0:
		_process_lunge(delta)
		return
	if _telegraph_left > 0.0:
		_process_telegraph(delta)
		return
	# v0.8.4: the hero is hidden in tall grass; enemies lose track and wander.
	if _target.has_method("is_hidden_from_enemies") and _target.is_hidden_from_enemies():
		_wander(delta)
		return
	# v0.8.2c: a blinking Astral Blinker is gone; no new attack starts (telegraphs above land).
	if _target.has_method("is_untargetable") and _target.is_untargetable():
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
		return
	if distance > detection_range:
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
		return
	match archetype:
		"kiter":
			_think_kiter(offset, distance)
		"flanker":
			_think_flanker(offset, distance)
		"trapper":
			_think_trapper(offset, distance)
		_:
			_think_melee(offset, distance, delta)


# --- movement helpers ---------------------------------------------------------------------

func _chase_direction(delta: float) -> Vector2:
	var brain := director()
	if brain != null:
		return brain.steer(self)
	return navigator.steer(self, _target, delta)


## v0.8.4 spore pod: slows the enemy by `amount` (0.4 = 40%) for `seconds`.
func apply_slow(amount: float, seconds: float) -> void:
	_hazard_slow = clampf(amount, 0.0, 0.95)
	_hazard_slow_left = maxf(_hazard_slow_left, seconds)


func is_slowed() -> bool:
	return _hazard_slow_left > 0.0


## v0.8.4: lost the hero (tall grass): walk a random way at half speed, a new way every 1.2 s.
func _wander(delta: float) -> void:
	_release_token()
	_wander_left -= delta
	if _wander_left <= 0.0 or _wander_dir == Vector2.ZERO:
		_wander_left = 1.2
		_wander_dir = Vector2.RIGHT.rotated(randf() * TAU)
	_move(_wander_dir, 0.5)
	if get_slide_collision_count() > 0:
		_wander_left = 0.0


func is_wandering() -> bool:
	return is_instance_valid(_target) and _target.has_method("is_hidden_from_enemies") and _target.is_hidden_from_enemies()


func _move(direction: Vector2, speed_scale := 1.0) -> void:
	if _hazard_slow_left > 0.0:
		speed_scale *= 1.0 - _hazard_slow
	var steering := direction + separation
	velocity = steering.limit_length(1.0) * move_speed * speed_scale if steering.length_squared() > 0.0001 else Vector2.ZERO
	move_and_slide()
	pixel_animator.set_motion("walk" if velocity.length_squared() > 1.0 else "idle", _facing)


## No token: circle at ai.hold_min..hold_max tiles from the player (back off when closer).
func _hold(offset: Vector2, distance: float) -> void:
	var difficulty := GameData.difficulty()
	var near := difficulty.ai_hold_min_tiles * RoomLayout.CELL
	var far := difficulty.ai_hold_max_tiles * RoomLayout.CELL
	var radial := Vector2.ZERO
	if distance < near:
		radial = -offset.normalized()
	elif distance > far:
		radial = offset.normalized()
	var circle_sign := 1.0 if get_instance_id() % 2 == 0 else -1.0
	var tangent := offset.orthogonal().normalized() * circle_sign * 0.6
	_move((radial + tangent).normalized(), 0.7)


func _hold_band_far() -> float:
	return GameData.difficulty().ai_hold_max_tiles * RoomLayout.CELL


# --- attack tokens ------------------------------------------------------------------------

func _take_token() -> bool:
	var brain := director()
	if brain == null:
		return true
	if brain.request_token(self):
		if _token_since < 0.0:
			_token_since = _now()
		return true
	return false


func _has_token() -> bool:
	var brain := director()
	return brain == null or brain.has_token(self)


func _release_token() -> void:
	var brain := director()
	if brain != null:
		brain.release_token(self)
	_token_release_at = -1.0
	_token_since = -1.0


func _release_token_after(seconds: float) -> void:
	_token_release_at = _now() + seconds


## Gives the token back after an attack ends, or when it was held 2 s without attacking.
func _update_token() -> void:
	if _token_release_at >= 0.0 and _now() >= _token_release_at:
		_release_token()
	elif _token_since >= 0.0 and _token_release_at < 0.0 and _telegraph_left <= 0.0 and _lunge_left <= 0.0 and _now() - _token_since > 2.0:
		_release_token()


# --- melee (theme enemies and the shield bearer) ---------------------------------------------

func _think_melee(offset: Vector2, distance: float, delta: float) -> void:
	if distance > attack_range:
		# Close to the player: only token holders go in; the others circle.
		if distance <= _hold_band_far() + 8.0 and not _has_token() and not (_attack_cooldown_remaining <= 0.0 and _take_token()):
			_hold(offset, distance)
			return
		_move(_chase_direction(delta))
		return
	if not _has_token() and not _take_token():
		_hold(offset, distance)
		return
	velocity = Vector2.ZERO
	pixel_animator.set_motion("idle", _facing)
	if _attack_cooldown_remaining > 0.0:
		return
	_attack_cooldown_remaining = attack_cooldown
	pixel_animator.trigger("attack", _facing, 0.26)
	_release_token_after(0.3)
	if visual_type in DELAYED_HIT_ACTORS:
		_attack_generation += 1
		var windup := 0.16 if visual_type == "arcane_wisp" else (0.13 if visual_type in ["arcane_caster", "arcane_drone", "scrap_walker", "flame_turret", "saw_crawler"] else 0.125)
		_apply_production_hit_after_windup(_attack_generation, _target, windup)
	else:
		_target.take_damage(attack_damage)


func _apply_production_hit_after_windup(generation: int, target: CharacterBody2D, duration: float) -> void:
	await get_tree().create_timer(duration, false).timeout
	if generation != _attack_generation or _dead or not is_instance_valid(target):
		return
	if target.has_method("is_combat_active") and not target.is_combat_active():
		return
	if global_position.distance_to(target.global_position) <= attack_range:
		target.take_damage(attack_damage)


func _turn_shield(offset: Vector2, delta: float) -> void:
	var wanted := offset.angle()
	var current := _shield_facing.angle()
	var step := deg_to_rad(GameData.difficulty().ai_shield_turn_speed) * delta
	_shield_facing = Vector2.RIGHT.rotated(current + clampf(wrapf(wanted - current, -PI, PI), -step, step))


## Shield bearer: hits coming from inside the front arc are blocked (direction from the
## player, which fires every weapon). Side and back hits go through.
func blocks_hit_from(source: Vector2) -> bool:
	if archetype != "shield" or _dead:
		return false
	var incoming := source - global_position
	if incoming.length_squared() < 0.01:
		return false
	return absf(rad_to_deg(_shield_facing.angle_to(incoming))) <= GameData.difficulty().ai_shield_arc * 0.5


# --- telegraphed specials ---------------------------------------------------------------------

func _start_telegraph(kind: String, seconds: float, direction: Vector2, point := Vector2.ZERO) -> void:
	_telegraph_kind = kind
	_telegraph_left = maxf(seconds, GameData.difficulty().ai_min_telegraph)
	set_meta("telegraph_time", _telegraph_left)
	_telegraph_dir = direction.normalized()
	_telegraph_point = point
	velocity = Vector2.ZERO
	pixel_animator.trigger("attack", _facing, _telegraph_left)
	queue_redraw()


func _process_telegraph(delta: float) -> void:
	velocity = Vector2.ZERO
	_telegraph_left -= delta
	if _telegraph_left > 0.0:
		return
	_telegraph_left = 0.0
	match _telegraph_kind:
		"bolt":
			_fire_bolt()
		"lunge":
			_lunge_left = GameData.difficulty().ai_flanker_lunge_distance
			_lunge_hit = false
			return
		"trap":
			_place_trap()
	_telegraph_kind = ""
	_release_token_after(0.1)
	queue_redraw()


func _think_kiter(offset: Vector2, distance: float) -> void:
	var difficulty := GameData.difficulty()
	if distance < difficulty.ai_kiter_range_min:
		_move(-offset.normalized(), 1.0)
	elif distance > difficulty.ai_kiter_range_max:
		_move(_chase_direction(get_physics_process_delta_time()))
	else:
		var circle_sign := 1.0 if get_instance_id() % 2 == 0 else -1.0
		_move(offset.orthogonal().normalized() * circle_sign * 0.5, 0.6)
	if _special_cooldown <= 0.0 and distance <= difficulty.ai_kiter_range_max + 40.0 and _clear_line_to(_target.global_position) and _take_token():
		_special_cooldown = difficulty.ai_kiter_cooldown
		_start_telegraph("bolt", difficulty.ai_kiter_telegraph, offset)


func _fire_bolt() -> void:
	var bolt := EnemyBolt.take()
	get_parent().add_child(bolt)
	bolt.global_position = global_position
	bolt.launch(_telegraph_dir, GameData.difficulty().ai_kiter_bolt_speed, attack_damage)


func _think_flanker(offset: Vector2, distance: float) -> void:
	var difficulty := GameData.difficulty()
	var facing: Vector2 = _target.facing() if _target.has_method("facing") else Vector2.DOWN
	var goal := _target.global_position + facing.rotated(deg_to_rad(_flank_angle) * flank_side) * 96.0
	var to_goal := goal - global_position
	if to_goal.length() > 28.0:
		# Circle round the player (radius 96) toward the goal's side instead of walking through.
		var from_player := global_position - _target.global_position
		var turn := wrapf((goal - _target.global_position).angle() - from_player.angle(), -PI, PI)
		var aim := goal
		if absf(turn) > 0.35:
			aim = _target.global_position + Vector2.RIGHT.rotated(from_player.angle() + signf(turn) * 0.6) * 96.0
		var direction := (aim - global_position).normalized() if _clear_line_to(aim) else _chase_direction(get_physics_process_delta_time())
		_move(direction, 1.1)
	else:
		_move(Vector2.ZERO)
	if _special_cooldown <= 0.0 and to_goal.length() <= 60.0 and distance <= difficulty.ai_flanker_lunge_distance + 30.0 and _take_token():
		_special_cooldown = difficulty.ai_flanker_cooldown
		_start_telegraph("lunge", difficulty.ai_flanker_telegraph, offset)


func _process_lunge(delta: float) -> void:
	var difficulty := GameData.difficulty()
	var step := minf(difficulty.ai_flanker_lunge_speed * delta, _lunge_left)
	velocity = _telegraph_dir * step / maxf(delta, 0.0001)
	_lunge_left -= step
	move_and_slide()
	pixel_animator.set_motion("walk", _facing)
	if not _lunge_hit and is_instance_valid(_target) and global_position.distance_to(_target.global_position) <= attack_range:
		_lunge_hit = true
		_target.take_damage(attack_damage)
	if get_slide_collision_count() > 0 or _lunge_left <= 0.0:
		_lunge_left = 0.0
		_telegraph_kind = ""
		_release_token_after(0.1)


func _think_trapper(offset: Vector2, distance: float) -> void:
	var difficulty := GameData.difficulty()
	if distance < difficulty.ai_trapper_range - 40.0:
		_move(-offset.normalized(), 1.0)
	elif distance > difficulty.ai_trapper_range + 60.0:
		_move(_chase_direction(get_physics_process_delta_time()))
	else:
		_move(Vector2.ZERO)
	var brain := director()
	var placed := brain.traps_of(get_instance_id()) if brain != null else 0
	if _special_cooldown <= 0.0 and placed < difficulty.ai_trap_max and _take_token():
		_special_cooldown = difficulty.ai_trapper_cooldown
		_start_telegraph("trap", difficulty.ai_min_telegraph, offset, _predicted_point())


## Where the player will be in ai.trap_predict seconds, kept on the room floor.
func _predicted_point() -> Vector2:
	var ahead: Vector2 = ActorFeet.ground(_target) + _target.velocity * GameData.difficulty().ai_trap_predict
	var room := Rect2(RoomLayout.ORIGIN, Vector2(RoomLayout.COLUMNS, RoomLayout.ROWS) * RoomLayout.CELL).grow(-24.0)
	ahead = Vector2(clampf(ahead.x, room.position.x, room.end.x), clampf(ahead.y, room.position.y, room.end.y))
	var arena := get_tree().get_first_node_in_group("arena")
	if arena != null and "layout" in arena and arena.layout != null and not arena.layout.is_walkable(RoomLayout.world_to_cell(ahead)):
		return _target.global_position
	return ahead


func _place_trap() -> void:
	var brain := director()
	var difficulty := GameData.difficulty()
	if brain != null and brain.traps_of(get_instance_id()) >= difficulty.ai_trap_max:
		return
	var trap: Node2D = TRAP_SCRIPT.new()
	trap.set_meta("owner_id", get_instance_id())
	trap.global_position = _telegraph_point
	get_parent().add_child(trap)


func _clear_line_to(point: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(_target):
		exclude.append(_target.get_rid())
	var query := PhysicsRayQueryParameters2D.create(global_position, point, 1 | RoomLayout.PIT_LAYER, exclude)
	return space.intersect_ray(query).is_empty()


# --- damage and death -----------------------------------------------------------------------------

func take_damage(amount: float) -> bool:
	if is_instance_valid(_target) and blocks_hit_from(_target.global_position):
		_block_flash = 0.18
		queue_redraw()
		return false
	return health.take_damage(amount)


func take_effect_damage(amount: float) -> bool:
	return health.take_effect_damage(amount)


func is_dead() -> bool:
	return _dead


func _on_damaged(_amount: float) -> void:
	CombatNumbers.report(self, _amount, has_meta("crit_next"))
	if visual_type in DELAYED_HIT_ACTORS:
		_attack_generation += 1
	GameAudio.play_sfx("damage")
	_hit_flash_remaining = 0.12
	pixel_animator.trigger("hurt", _facing, 0.16)
	queue_redraw()


func _on_died() -> void:
	_dead = true
	_attack_generation += 1
	_telegraph_left = 0.0
	_lunge_left = 0.0
	_release_token()
	velocity = Vector2.ZERO
	pixel_animator.trigger("death", _facing, 0.4)
	collision_shape.set_deferred("disabled", true)
	hurtbox.collision_shape.set_deferred("disabled", true)
	defeated.emit(self)
	queue_redraw()
	var death_time := 0.48
	if visual_type in ["fungus_archer", "root_walker"]:
		death_time = float(pixel_animator.sprite_frames.get_frame_count(pixel_animator.animation)) / pixel_animator.sprite_frames.get_animation_speed(pixel_animator.animation) + 0.03
	await get_tree().create_timer(death_time).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	# v0.8.2: the run scene keeps dead enemies for reuse (NodePool); elsewhere they are freed.
	if get_parent().has_method("recycle_enemy"):
		get_parent().recycle_enemy(self)
	else:
		queue_free()


## Clears every run-time flag so a pooled enemy can be spawned again (_ready runs again).
func prepare_reuse() -> void:
	_dead = false
	elite = false
	hp_mult = 1.0
	damage_mult = 1.0
	archetype = ""
	bounty = false
	flank_side = 1.0
	separation = Vector2.ZERO
	velocity = Vector2.ZERO
	_attack_cooldown_remaining = 0.0
	_special_cooldown = 0.0
	_hit_flash_remaining = 0.0
	_telegraph_left = 0.0
	_telegraph_kind = ""
	_lunge_left = 0.0
	_token_release_at = -1.0
	_token_since = -1.0
	_block_flash = 0.0
	_hazard_slow_left = 0.0
	_wander_left = 0.0
	_attack_generation += 1
	for meta in ["mark_until", "telegraph_time", "crit_next"]:
		if has_meta(meta):
			remove_meta(meta)
	collision_shape.disabled = false
	hurtbox.collision_shape.disabled = false
	pixel_animator.self_modulate = Color.WHITE
	modulate = Color.WHITE
	request_ready()


func _draw() -> void:
	if not _dead:
		var ground_y := 23.0 if visual_type in ["stone_golem", "stone_crawler"] else (25.0 if visual_type in ["arcane_caster", "arcane_drone", "arcane_wisp", "scrap_walker", "flame_turret", "saw_crawler"] else 28.0)
		draw_rect(Rect2(-10, ground_y, 20, 3), Color(0.025, 0.04, 0.06, 0.8))
		draw_rect(Rect2(-9, ground_y + 1.0, 3, 3), Color("8a9394"))
		draw_rect(Rect2(6, ground_y + 1.0, 3, 3), Color("8a9394"))
		_draw_archetype()
	if has_meta("mark_until"):
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 24, Color("ffe45e"), 3.0)
	if bounty and not _dead:
		_draw_bounty_mark()
	if not _dead:
		var ratio := health.current_health / maxf(health.max_health, 1.0)
		draw_rect(Rect2(-18.0, -34.0, 36.0, 4.0), Color("2a1420"), true)
		draw_rect(Rect2(-18.0, -34.0, 36.0 * ratio, 4.0), Color("72e38d"), true)


## v0.8.2b Bounty: a glowing gold ring at the feet and a coin mark above the HP bar.
func _draw_bounty_mark() -> void:
	var pulse := 0.0 if UiAnim.reduce_motion else 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 6.0)
	var gold := Color("ffd35e")
	draw_arc(Vector2(0, 26), 22.0 + 2.0 * pulse, 0.0, TAU, 28, Color(gold, 0.45 + 0.35 * pulse), 3.0)
	draw_circle(Vector2(0, -46), 7.0 + pulse, Color(gold, 0.35))
	draw_circle(Vector2(0, -46), 5.0, gold)
	draw_rect(Rect2(-1, -50, 2, 8), Color("8a5a1e"))


## Placeholder archetype markers (until Batch E1 art) and the telegraphs.
func _draw_archetype() -> void:
	if archetype == "":
		return
	var tint: Color = ARCHETYPE_TINT.get(archetype, Color.WHITE)
	match archetype:
		"shield":
			var angle := _shield_facing.angle()
			var half := deg_to_rad(GameData.difficulty().ai_shield_arc * 0.5)
			draw_arc(Vector2.ZERO, 24.0, angle - half, angle + half, 16, Color(1, 1, 1, 0.95) if _block_flash > 0.0 else tint, 4.0)
		"kiter":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -44), Vector2(5, -39), Vector2(0, -34), Vector2(-5, -39)]), tint)
		"flanker":
			draw_polyline(PackedVector2Array([Vector2(-7, -44), Vector2(-2, -39), Vector2(-7, -34)]), tint, 2.0)
			draw_polyline(PackedVector2Array([Vector2(1, -44), Vector2(6, -39), Vector2(1, -34)]), tint, 2.0)
		"trapper":
			draw_arc(Vector2(0, -39), 5.0, 0.0, TAU, 12, tint, 2.0)
	if _telegraph_left <= 0.0:
		return
	var total := float(get_meta("telegraph_time", 0.4))
	var progress := 1.0 - clampf(_telegraph_left / maxf(total, 0.01), 0.0, 1.0)
	match _telegraph_kind:
		"bolt":
			draw_line(Vector2.ZERO, _telegraph_dir * 260.0, Color(TELEGRAPH_COLOR, 0.35 + 0.5 * progress), 2.0 + 2.0 * progress)
		"lunge":
			var reach := _telegraph_dir * GameData.difficulty().ai_flanker_lunge_distance
			draw_line(Vector2.ZERO, reach, Color(TELEGRAPH_COLOR, 0.35 + 0.5 * progress), 6.0)
			draw_circle(reach, 6.0 + 4.0 * progress, Color(TELEGRAPH_COLOR, 0.6))
		"trap":
			draw_arc(to_local(_telegraph_point), GameData.difficulty().ai_trap_radius * progress, 0.0, TAU, 24, Color(TELEGRAPH_COLOR, 0.8), 2.0)
