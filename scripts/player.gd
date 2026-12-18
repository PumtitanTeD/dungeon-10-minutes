extends CharacterBody2D

signal health_changed(current_health: float, maximum_health: float)
signal died
signal revived
signal dash_started
## v0.8.2c Astral Blinker: a blink ended (the hero is visible at the end point).
signal blink_finished
## v0.8.2c Astral Charge gained (true) or used / expired (false).
signal astral_charge_changed(charged: bool)

## Walls and pillars (physics layer 1): the only thing that stops a blink.
const WALL_LAYER := 1
## Blink landing search: step back along the path by this much (px).
const BLINK_BACK_STEP := 4.0

@export var speed := 220.0
@export var dash_distance := 150.0
@export var dash_speed := 720.0
@export var dash_cooldown := 1.25

var _touch_vector := Vector2.ZERO
var _facing := Vector2.DOWN
var _aim_direction := Vector2.DOWN
var _dash_direction := Vector2.ZERO
## v0.8.2 trapper slow: fraction of speed removed and seconds left.
var _slow_amount := 0.0
var _slow_left := 0.0
## v0.8.3 boss effects. Root: no walking (Dash and Blink still work). Pull: drawn toward a point
## (Gravity Well). Yank: carried to a point, input ignored, a dash breaks free (Chain Hook).
var _root_left := 0.0
var _pull_point := Vector2.ZERO
var _pull_speed := 0.0
var _pull_left := 0.0
var _yank_to := Vector2.ZERO
var _yank_left := 0.0
var _dash_remaining := 0.0
var _dash_cooldown_remaining := 0.0
var _dead := false
var _hit_flash_remaining := 0.0
var character_kind := "warrior"
var hero: HeroDefinition = GameData.hero("warrior")
## v0.8.5: the hero's colour skin is shown (see apply_hero_skin).
var skin_on := false
## v0.8.5b: centre of the movement collider (on the drawn feet), from the origin (ActorFeet).
var foot_offset := Vector2.ZERO
var gameplay_enabled := true
var run_state: M3RunState
var _regen_timer := 0.0
## Dash after-images still to leave on this dash, and the path distance of the next one.
var _afterimages_left := 0
var _afterimage_next := 0.0
var _dash_travelled := 0.0
## v0.8.2b: scene dash distance before hero.dash_distance_mult (set on the first _ready).
var base_dash_distance := -1.0
## v0.8.2b level-up freeze: the hero moves and aims, weapons are silent, no damage is taken.
var freeze_invulnerable := false
## v0.8.2b dash wall slides in the current dash (tests).
var dash_slides := 0
## v0.8.2c blink: "" (not blinking), "vanish", "gone", "appear". See _start_blink.
var blink_phase := ""
## v0.8.4 map effects. Tall grass: hidden while inside (semi-transparent); enemies lose track after
## map.grass_lose_time s; attacking reveals the hero for map.grass_reveal_time s.
var map_hidden := false
var _map_hidden_time := 0.0
var _map_reveal_left := 0.0
## Rune statue: hero damage bonus and seconds left. Mana pool: attack speed bonus this frame.
var map_damage_bonus := 0.0
var map_damage_left := 0.0
var _map_attack_bonus := 0.0
var _map_attack_frame := -10
var blink_start := Vector2.ZERO
var blink_end := Vector2.ZERO
## Points of the blink path (start, wall-slide corners, end) for tests and the landing search.
var blink_path := PackedVector2Array()
var _blink_left := 0.0
## Invulnerable time left (the blink plus hero.astral.blink_iframe_tail).
var _invulnerable_left := 0.0
## Astral Charge: seconds left (0 = not charged), and the attack instance it was spent on.
var _charge_left := 0.0
var _charged_key := ""
## Charged hits landed (tests).
var charged_hits := 0

@onready var health: HealthComponent = $Health
@onready var basic_sword: WeaponBase = $BasicSword
@onready var weapon_rig: WeaponRig = $WeaponRig
@onready var pixel_animator: PixelAnimator = $PixelAnimator


func _ready() -> void:
	if base_dash_distance < 0.0:
		base_dash_distance = dash_distance
	var movement_joystick := get_tree().get_first_node_in_group("movement_joystick")
	if movement_joystick != null and movement_joystick.has_signal("direction_changed"):
		movement_joystick.direction_changed.connect(_on_joystick_movement_changed)
	var aim_joystick := get_tree().get_first_node_in_group("aim_joystick")
	if aim_joystick != null and aim_joystick.has_signal("direction_changed"):
		aim_joystick.direction_changed.connect(_on_joystick_aim_changed)
	# Pits stop the player (walking and dashing); projectiles never query this layer.
	collision_mask |= RoomLayout.PIT_LAYER
	health.health_changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	health_changed.emit(health.current_health, health.max_health)
	# White hit flash (v0.8). Set now so the shader compiles before the first hit.
	pixel_animator.material = CombatFeel.flash_material()
	queue_redraw()


func _process(delta: float) -> void:
	_process_map_effects(delta)
	if _hit_flash_remaining > 0.0:
		_hit_flash_remaining = maxf(0.0, _hit_flash_remaining - delta)
		_set_flash(1.0 if _hit_flash_remaining > 0.0 else 0.0)
		queue_redraw()


func _physics_process(delta: float) -> void:
	_dash_cooldown_remaining = maxf(0.0, _dash_cooldown_remaining - delta)
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	_process_charge(delta)
	var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	keyboard += Vector2(
		float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))
	)
	var direction := (keyboard + stick_vector(_touch_vector)).limit_length(1.0)
	var keyboard_aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	_set_aim_direction(keyboard_aim)
	if _dead or not gameplay_enabled:
		velocity = Vector2.ZERO
		return
	_process_regen(delta)
	_slow_left = maxf(0.0, _slow_left - delta)
	if _root_left > 0.0:
		_root_left = maxf(0.0, _root_left - delta)
		queue_redraw()
	_pull_left = maxf(0.0, _pull_left - delta)
	if Input.is_action_just_pressed("dash"):
		request_dash(direction)
	if blink_phase != "":
		velocity = Vector2.ZERO
		_process_blink(delta)
		return
	if _dash_remaining > 0.0:
		var dash_step := minf(dash_speed * delta, _dash_remaining)
		velocity = _dash_direction * (dash_step / maxf(delta, 0.0001))
		_dash_remaining = maxf(0.0, _dash_remaining - dash_step)
		move_and_slide()
		if get_slide_collision_count() > 0:
			# v0.8.2b: the rest of the dash slides along the wall (a head-on hit stops it).
			var slide := wall_slide_direction(_dash_direction, _collision_normals())
			if slide == Vector2.ZERO:
				_dash_remaining = 0.0
				_afterimages_left = 0
			elif not slide.is_equal_approx(_dash_direction):
				_dash_direction = slide
				_facing = slide
				dash_slides += 1
		_dash_travelled += dash_step
		while _afterimages_left > 0 and _dash_travelled >= _afterimage_next:
			_leave_afterimage()
		pixel_animator.set_motion("dash", _dash_direction)
		return
	if _yank_left > 0.0:
		var yank_step := minf(1.0, delta / _yank_left)
		velocity = (_yank_to - global_position) * yank_step / maxf(delta, 0.0001)
		_yank_left = maxf(0.0, _yank_left - delta)
		move_and_slide()
		pixel_animator.set_motion("idle", _facing)
		return
	if _root_left > 0.0:
		direction = Vector2.ZERO
	velocity = direction * speed * slow_factor()
	if _pull_left > 0.0 and global_position.distance_to(_pull_point) > 4.0:
		velocity += (_pull_point - global_position).normalized() * _pull_speed
	if direction.length_squared() > 0.001:
		_facing = direction.normalized()
		queue_redraw()
	move_and_slide()
	pixel_animator.set_motion("walk" if direction.length_squared() > 0.001 else "idle", _facing)


func _draw() -> void:
	# Ground marker stays under the production sprites without changing the hitbox.
	if not _dead:
		draw_rect(Rect2(-17, 33, 34, 5), Color(0.035, 0.065, 0.09, 0.78))
		draw_rect(Rect2(-7, 37, 14, 2), Color("b3a384"))
		draw_rect(Rect2(-2, 35, 4, 4), Color("e2c993"))
	# v0.8.3 Root Snare: roots wrap the feet while rooted.
	if _root_left > 0.0 and not _dead:
		for index in range(5):
			var x := -14.0 + index * 7.0
			draw_line(Vector2(x, 38), Vector2(x + 3.0, 22.0 + (index % 2) * 5.0), Color("6fae3c"), 3.0)
		draw_arc(Vector2(0, 34), 16.0, 0.0, TAU, 16, Color("3f7a2a"), 2.0)
	# v0.8.4 rune statue buff: the Batch M2 power aura under the hero.
	if map_damage_left > 0.0 and not _dead:
		var aura := MapKit.anim(MapKit.PIXEL + "interactables/stone/power_aura/loop")
		if not aura.is_empty():
			var frame := 0 if UiAnim.reduce_motion else int(Time.get_ticks_msec() / 120) % aura.size()
			draw_texture_rect(aura[frame], Rect2(-48, -36, 96, 96), false, Color(1, 1, 1, 0.75))
	# Keep independent aim pixels visible around the character.
	for index in range(3):
		var point := _aim_direction * (39.0 + index * 5.0)
		draw_rect(Rect2(point - Vector2.ONE * 1.5, Vector2(3, 3)), Color("59e7e0"), true)


# --- v0.8.4 map effects ----------------------------------------------------------------------

## MapRuntime: is the hero inside tall grass, and for how long.
func set_map_hidden(inside: bool, seconds: float) -> void:
	map_hidden = inside
	_map_hidden_time = seconds if inside else 0.0
	var alpha := GameData.map_config().value("grass_alpha") if inside else 1.0
	if not is_equal_approx(pixel_animator.modulate.a, alpha):
		pixel_animator.modulate.a = alpha


## Enemies have lost the hero: hidden in grass long enough and not revealed by an attack.
func is_hidden_from_enemies() -> bool:
	return map_hidden and _map_hidden_time >= GameData.map_config().value("grass_lose_time") and _map_reveal_left <= 0.0


func apply_map_damage_bonus(bonus: float, seconds: float) -> void:
	map_damage_bonus = bonus
	map_damage_left = maxf(map_damage_left, seconds)
	queue_redraw()


func map_damage_mult() -> float:
	return 1.0 + map_damage_bonus if map_damage_left > 0.0 else 1.0


## Mana pool: called every physics frame while the hero stands in it.
func apply_map_attack_speed(bonus: float) -> void:
	_map_attack_bonus = bonus
	_map_attack_frame = Engine.get_physics_frames()


## Weapon cooldown speed (WeaponBase): +mana bonus while in a pool (this or the last frame).
func map_attack_speed_mult() -> float:
	return 1.0 + _map_attack_bonus if Engine.get_physics_frames() - _map_attack_frame <= 1 else 1.0


func in_mana_pool() -> bool:
	return Engine.get_physics_frames() - _map_attack_frame <= 1


func _process_map_effects(delta: float) -> void:
	_map_reveal_left = maxf(0.0, _map_reveal_left - delta)
	if map_damage_left > 0.0:
		map_damage_left = maxf(0.0, map_damage_left - delta)
		queue_redraw()


func clear_map_effects() -> void:
	map_hidden = false
	_map_hidden_time = 0.0
	_map_reveal_left = 0.0
	map_damage_left = 0.0
	_map_attack_frame = -10
	if pixel_animator != null:
		pixel_animator.modulate.a = 1.0


func configure_character(kind: String) -> bool:
	var definition := GameData.hero(kind)
	if definition == null:
		return false
	hero = definition
	character_kind = kind
	return _configure_visual()


func _configure_visual() -> bool:
	if hero == null:
		return pixel_animator.configure(character_kind)
	pixel_animator.self_modulate = hero.visual_tint()
	var configured := pixel_animator.configure(hero.visual_actor())
	ActorFeet.apply(self, $CollisionShape2D, pixel_animator, "hero")
	return configured


func _process_regen(delta: float) -> void:
	var regen := regen_fraction()
	if regen <= 0.0:
		_regen_timer = 0.0
		return
	var interval := maxf(0.1, run_state.mod("regen_interval") if run_state.mod("regen_interval") > 0.0 else 3.0)
	_regen_timer += delta
	while _regen_timer >= interval:
		_regen_timer -= interval
		if health.heal(health.max_health * regen):
			FusionVFX.spawn_heal(self)


## Hero regen trait plus Regen passive (1% max HP per pick), per 3 s tick.
func regen_fraction() -> float:
	if run_state == null:
		return 0.0
	return run_state.mod("regen") + GameData.run_config().passive_regen * run_state.passive_count("regen")


## Hero trait plus Armor passive (-6% per pick), capped at 80%.
func damage_reduction() -> float:
	if run_state == null:
		return 0.0
	var config := GameData.run_config()
	return clampf(run_state.mod("damage_reduction") + config.passive_armor * run_state.passive_count("armor"), 0.0, config.armor_max_reduction)


func _on_weapon_attacked(direction: Vector2) -> void:
	# v0.8.4: attacking reveals a hero hidden in tall grass.
	_map_reveal_left = GameData.map_config().value("grass_reveal_time")
	if not _dead and _dash_remaining <= 0.0 and blink_phase == "":
		pixel_animator.trigger("attack", direction, 0.28)


func _on_joystick_movement_changed(value: Vector2) -> void:
	_touch_vector = value.limit_length(1.0)


## v0.8.2b stick: past the dead zone (input.dead_zone) the hero moves at full speed and the
## direction stays analog. The "Analog movement" setting keeps the raw stick value.
static func stick_vector(raw: Vector2) -> Vector2:
	if M55UiKit.analog_movement:
		return raw.limit_length(1.0)
	if raw.length() <= GameData.feedback().stick_dead_zone:
		return Vector2.ZERO
	return raw.normalized()


## v0.8.2b: a dash direction within hero.dash_snap_deg of one of the 8 directions snaps to it.
static func snap_dash_direction(direction: Vector2) -> Vector2:
	if direction.length_squared() <= 0.000001:
		return direction
	var angle := direction.angle()
	var step := PI / 4.0
	var nearest := roundf(angle / step) * step
	if absf(rad_to_deg(wrapf(angle - nearest, -PI, PI))) <= GameData.feedback().dash_snap_deg:
		return Vector2.RIGHT.rotated(nearest)
	return direction.normalized()


## v0.8.2b: what is left of `direction` along the walls it hit (normals), normalized. ZERO
## when too little is left (a head-on hit) to keep dashing.
static func wall_slide_direction(direction: Vector2, normals: Array) -> Vector2:
	var slide := direction
	for normal in normals:
		var n: Vector2 = normal
		var into := slide.dot(n)
		if into < 0.0:
			slide -= n * into
	if slide.length() < GameData.feedback().dash_min_slide:
		return Vector2.ZERO
	return slide.normalized()


func _collision_normals() -> Array:
	var result: Array = []
	for index in range(get_slide_collision_count()):
		result.append(get_slide_collision(index).get_normal())
	return result


## Weapons stay silent during the level-up freeze (WeaponBase checks this).
func weapons_silent() -> bool:
	return freeze_invulnerable


## v0.8.2b level-up freeze: the hero keeps moving (process always) but takes no damage and
## the weapons do not fire. The rest of the world is paused by the controller.
func set_freeze_mode(frozen: bool) -> void:
	freeze_invulnerable = frozen
	process_mode = Node.PROCESS_MODE_ALWAYS if frozen else Node.PROCESS_MODE_INHERIT


func _on_joystick_aim_changed(value: Vector2) -> void:
	_set_aim_direction(value)


func _set_aim_direction(value: Vector2) -> void:
	if value.length_squared() <= 0.001:
		return
	_aim_direction = value.normalized()
	queue_redraw()


func get_aim_direction() -> Vector2:
	return _aim_direction


func request_dash(preferred_direction := Vector2.ZERO) -> bool:
	if _dead or not gameplay_enabled or _dash_remaining > 0.0 or blink_phase != "" or _dash_cooldown_remaining > 0.0:
		return false
	var direction: Vector2 = preferred_direction.limit_length(1.0)
	if direction.length_squared() <= 0.001:
		direction = (_touch_vector + Input.get_vector("move_left", "move_right", "move_up", "move_down")).limit_length(1.0)
	if direction.length_squared() <= 0.001:
		direction = _facing
	_dash_direction = snap_dash_direction(direction.normalized())
	dash_slides = 0
	_facing = _dash_direction
	_dash_cooldown_remaining = dash_cooldown
	_yank_left = 0.0
	if hero != null and hero.uses_blink():
		_start_blink()
		dash_started.emit()
		return true
	_dash_remaining = dash_distance
	GameAudio.play_sfx("dash")
	pixel_animator.trigger("dash", _dash_direction, 0.22)
	CombatFeel.spawn_dash_dust(_world(), global_position)
	# After-images along the path: one at the start, then evenly spaced.
	var count := maxi(0, GameData.run_config().dash_afterimages)
	_afterimages_left = count
	_dash_travelled = 0.0
	_afterimage_next = 0.0
	if count > 0:
		_leave_afterimage()
	dash_started.emit()
	return true


func _world() -> Node:
	return get_tree().get_first_node_in_group("combat_controller")


func _leave_afterimage() -> void:
	var count := maxi(1, GameData.run_config().dash_afterimages)
	CombatFeel.spawn_afterimage(_world(), pixel_animator)
	_afterimages_left -= 1
	_afterimage_next += dash_distance / float(count)


func _set_flash(value: float) -> void:
	var material := pixel_animator.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("flash", value)


func is_flashing() -> bool:
	return _hit_flash_remaining > 0.0


func can_dash() -> bool:
	return not _dead and _dash_remaining <= 0.0 and blink_phase == "" and _dash_cooldown_remaining <= 0.0


func take_damage(amount: float) -> bool:
	if not gameplay_enabled or freeze_invulnerable or _invulnerable_left > 0.0:
		return false
	return health.take_damage(amount * (1.0 - damage_reduction()))


func configure_run_state(state: M3RunState) -> void:
	run_state = state
	if not state.loadout_changed.is_connected(apply_run_stats):
		state.loadout_changed.connect(apply_run_stats)
	weapon_rig.configure(self, state)
	apply_run_stats()


## v0.8.5 earned colour skin (hero level ProgressConfig.hero_skin_level): a hue turn of the
## saturated parts in the hero's flash shader. off = the painted colours.
func apply_hero_skin(on: bool) -> void:
	skin_on = on
	if hero != null:
		CombatFeel.set_skin(pixel_animator.material, on, hero.skin_hue, hero.skin_saturation)


func apply_run_stats() -> void:
	if run_state == null:
		return
	var config := GameData.run_config()
	speed = config.hero_move_speed * (1.0 + config.passive_move_speed * run_state.passive_count("move_speed")) * run_state.blessing_mult("move_speed")
	dash_cooldown = config.hero_dash_cooldown
	if base_dash_distance < 0.0:
		base_dash_distance = dash_distance
	dash_distance = base_dash_distance * GameData.feedback().dash_distance_mult
	_update_divine_aura()
	# Meta Max HP (+5%/level) scales the base; the in-run Max HP passive adds +20 per pick.
	var base_hp := hero.base_hp(config.hero_max_hp) if hero != null else config.hero_max_hp
	var new_max := base_hp * (1.0 + run_state.mod("max_hp_pct")) + config.passive_max_hp * run_state.passive_count("max_hp")
	if not is_equal_approx(health.max_health, new_max):
		var delta := new_max - health.max_health
		health.max_health = new_max
		health.current_health = minf(new_max, health.current_health + maxf(delta, 0.0))
		health.health_changed.emit(health.current_health, health.max_health)


## v0.8.2b: a subtle white-gold aura while a Divine weapon is held (DivineFx.Aura).
func _update_divine_aura() -> void:
	var divine := false
	for item in run_state.slots:
		divine = divine or DivineFx.is_divine(int(item.get("rarity", 0)))
	var aura := get_node_or_null(DivineFx.Aura.NODE_NAME)
	if divine and aura == null:
		add_child(DivineFx.Aura.new())
	elif not divine and aura != null:
		aura.queue_free()


func has_divine_aura() -> bool:
	var aura := get_node_or_null(DivineFx.Aura.NODE_NAME)
	return aura != null and not aura.is_queued_for_deletion()


## A Divine weapon attacked: an occasional sparkle (DivineFx.Aura).
func _on_divine_attack(direction: Vector2) -> void:
	var aura := get_node_or_null(DivineFx.Aura.NODE_NAME)
	if aura != null:
		aura.sparkle(global_position + direction.normalized() * 18.0)


func get_nearest_enemy(max_distance: float, origin := Vector2.INF, excluded: Node = null) -> Node2D:
	var center: Vector2 = global_position if origin == Vector2.INF else origin
	var nearest: Node2D = null
	var best := max_distance * max_distance
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == excluded or not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.is_dead():
			continue
		var distance: float = center.distance_squared_to(enemy.global_position)
		if distance < best:
			best = distance
			nearest = enemy
	return nearest


## source / attack_number: the weapon and its attack instance (v0.8.2c Astral Charge: one
## charged attack instance; every hit of that instance gets the bonus).
func apply_weapon_damage(target: Object, amount: float, weapon_type: String, lifesteal := 0.0, source: Object = null, attack_number := -1) -> bool:
	if target == null or not target.has_method("take_damage"):
		return false
	var applied_damage := amount * map_damage_mult()
	var charge_key := _charge_key(source, attack_number)
	var charged := charge_would_apply(source, attack_number)
	if charged:
		applied_damage *= 1.0 + charge_bonus()
	var critical := run_state != null and run_state.roll_critical()
	if critical:
		applied_damage *= GameData.run_config().crit_damage_mult
		# Damage numbers show crits in gold (read by the enemy's damaged handler).
		if target is Object:
			target.set_meta("crit_next", true)
	var landed: bool = target.take_damage(applied_damage)
	if critical and is_instance_valid(target) and target.has_meta("crit_next"):
		target.remove_meta("crit_next")
	if not landed:
		return false
	if charged:
		if charge_key != _charged_key:
			_spend_charge(charge_key)
		charged_hits += 1
		var star_staff := weapon_type == "staff" and hero != null and hero.staff_art == "star_bolt"
		if not star_staff and target is Node2D and is_instance_valid(target):
			AstralFx.spawn_impact(_world(), target.global_position, 22.0, true, hero.charge_impact_scale if hero != null else 1.35)
	if lifesteal > 0.0 and health.heal(applied_damage * lifesteal):
		FusionVFX.spawn_heal(self)
	if target is Node2D:
		var world := get_tree().get_first_node_in_group("combat_controller")
		if critical:
			PixelVFX.spawn(world, "crit", target.global_position)
		elif weapon_type == "sword":
			M59WeaponVFX.spawn(world, "sword_impact", target.global_position, target.global_position - global_position)
		elif weapon_type == "bow":
			M59WeaponVFX.spawn(world, "arrow_impact", target.global_position, target.global_position - global_position)
		elif weapon_type == "whip":
			M59WeaponVFX.spawn(world, "whip_impact", target.global_position, target.global_position - global_position)
		elif weapon_type == "staff" and hero != null and hero.staff_art == "star_bolt":
			pass
		else:
			PixelVFX.spawn(world, "hit", target.global_position)
	if weapon_type == "sword" and run_state != null and run_state.has_weapon("bow"):
		target.set_meta("mark_until", Time.get_ticks_msec() / 1000.0 + 3.0)
		target.queue_redraw()
	return true


## Bonus damage from burn, explosions, chains and fused secondary projectiles.
## Skips the enemy post-hit window so it is never silently lost. No critical roll.
func apply_effect_damage(target: Object, amount: float, kind: String, lifesteal := 0.0) -> bool:
	if not CombatQuery.is_valid_target(target) or amount <= 0.0:
		return false
	amount *= map_damage_mult()
	var applied := false
	if target.has_method("take_effect_damage"):
		applied = target.take_effect_damage(amount)
	else:
		applied = target.take_damage(amount)
	if not applied:
		return false
	if lifesteal > 0.0 and health.heal(amount * lifesteal):
		FusionVFX.spawn_heal(self)
	if target is Node2D and kind != "burn":
		PixelVFX.spawn(get_tree().get_first_node_in_group("combat_controller"), "hit", target.global_position)
	return true


func try_arc_volley(primary: Node2D, amount: float, chance: float, radius: float) -> bool:
	if run_state == null or not run_state.has_weapon("staff") or not run_state.has_weapon("bow") or not run_state.roll_chance(chance):
		return false
	var secondary := get_nearest_enemy(radius, primary.global_position, primary)
	if secondary == null:
		return false
	secondary.modulate = Color("98e8ff")
	secondary.create_tween().tween_property(secondary, "modulate", Color.WHITE, 0.2)
	return apply_weapon_damage(secondary, amount * 0.7, "bow_chain")


## v0.8.2: a trap slows the player (amount 0.4 = 40% slower) for `seconds`.
func apply_slow(amount: float, seconds: float) -> void:
	_slow_amount = clampf(amount, 0.0, 0.95)
	_slow_left = maxf(_slow_left, seconds)


## v0.8.3 Root Snare: no walking for `seconds` (Dash and Blink still work).
func apply_root(seconds: float) -> void:
	_root_left = maxf(_root_left, seconds)


## v0.8.3 Gravity Well: drawn toward `point` at `pull_speed` px/s for `seconds` (refreshed).
func apply_pull(point: Vector2, pull_speed: float, seconds: float) -> void:
	_pull_point = point
	_pull_speed = pull_speed
	_pull_left = maxf(_pull_left, seconds)


## v0.8.3 Chain Hook: carried to `point` over `seconds`; a dash breaks free.
func apply_yank(point: Vector2, seconds: float) -> void:
	if blink_phase != "" or _dash_remaining > 0.0:
		return
	_yank_to = point
	_yank_left = maxf(0.01, seconds)


func is_rooted() -> bool:
	return _root_left > 0.0


func is_pulled() -> bool:
	return _pull_left > 0.0


func is_yanked() -> bool:
	return _yank_left > 0.0


func is_slowed() -> bool:
	return _slow_left > 0.0


func is_dashing() -> bool:
	return _dash_remaining > 0.0 or blink_phase != ""


## Clears every boss effect (room change, reset, revive, death).
func clear_boss_effects() -> void:
	_root_left = 0.0
	_pull_left = 0.0
	_yank_left = 0.0
	_slow_left = 0.0


func slow_factor() -> float:
	return 1.0 - _slow_amount if _slow_left > 0.0 else 1.0


## Where the hero faces (last move / aim direction).
func facing() -> Vector2:
	return _facing


func is_combat_active() -> bool:
	return not _dead and gameplay_enabled


func cancel_motion_input() -> void:
	_end_blink()
	_touch_vector = Vector2.ZERO
	_dash_direction = Vector2.ZERO
	_dash_remaining = 0.0
	velocity = Vector2.ZERO


func reset_player(spawn_position := Vector2(480.0, 270.0)) -> void:
	_end_blink()
	clear_boss_effects()
	clear_map_effects()
	_invulnerable_left = 0.0
	set_astral_charge(false)
	gameplay_enabled = true
	position = ActorFeet.place(self, spawn_position)
	velocity = Vector2.ZERO
	_touch_vector = Vector2.ZERO
	_dash_direction = Vector2.ZERO
	_dash_remaining = 0.0
	_dash_cooldown_remaining = 0.0
	set_freeze_mode(false)
	_dead = false
	_regen_timer = 0.0
	_configure_visual()
	if run_state != null:
		apply_run_stats()
	health.reset_health()
	basic_sword.reset_weapon()
	pixel_animator.set_motion("idle", _facing)
	visible = true
	revived.emit()
	queue_redraw()


## Second wind: back on your feet at a fraction of max HP.
func revive(fraction: float) -> void:
	_end_blink()
	clear_boss_effects()
	_dead = false
	gameplay_enabled = true
	velocity = Vector2.ZERO
	_dash_remaining = 0.0
	_afterimages_left = 0
	health.revive(health.max_health * fraction, 1.0)
	_configure_visual()
	pixel_animator.set_motion("idle", _facing)
	PixelVFX.spawn(get_tree().get_first_node_in_group("combat_controller"), "crit", global_position)
	revived.emit()
	queue_redraw()


func prepare_for_room(spawn_position: Vector2) -> void:
	_end_blink()
	clear_boss_effects()
	clear_map_effects()
	position = ActorFeet.place(self, spawn_position)
	velocity = Vector2.ZERO
	_touch_vector = Vector2.ZERO
	_dash_direction = Vector2.ZERO
	_dash_remaining = 0.0
	_dash_cooldown_remaining = 0.0
	basic_sword.reset_weapon()
	pixel_animator.set_motion("idle", _facing)


func _on_health_changed(current_health: float, maximum_health: float) -> void:
	health_changed.emit(current_health, maximum_health)


func _on_damaged(_amount: float) -> void:
	GameAudio.play_sfx("damage")
	CombatFeel.spawn_player_hit(self)
	_hit_flash_remaining = GameData.run_config().hit_flash_time
	_set_flash(1.0)
	pixel_animator.trigger("hurt", _facing, 0.2)
	queue_redraw()


func _on_died() -> void:
	_end_blink()
	clear_boss_effects()
	set_astral_charge(false)
	_dead = true
	velocity = Vector2.ZERO
	_touch_vector = Vector2.ZERO
	_dash_remaining = 0.0
	pixel_animator.trigger("death", _facing, 1.0)
	died.emit()
	queue_redraw()


# --- v0.8.2c Astral Blinker: blink and Astral Charge -------------------------------------------

## Blink: vanish at the start (dash frames 00-01 + blink_vanish), gone (hidden, the trail between
## the two points, enemies lose their target), appear at the end (dash frame 03 +
## blink_reappear). Invulnerable for the whole blink plus hero.astral.blink_iframe_tail.
func _start_blink() -> void:
	blink_start = global_position
	blink_end = blink_destination(global_position, _dash_direction, dash_distance)
	blink_phase = "vanish"
	_blink_left = hero.blink_vanish_time
	_invulnerable_left = hero.blink_vanish_time + hero.blink_gone_time + hero.blink_appear_time + hero.blink_iframe_tail
	_afterimages_left = 0
	GameAudio.play_sfx("dash")
	# Frames 00-01 over the vanish step.
	pixel_animator.trigger("dash", _dash_direction, hero.blink_vanish_time + hero.blink_gone_time)
	pixel_animator.speed_scale = 2.0 / maxf(0.01, hero.blink_vanish_time * pixel_animator.sprite_frames.get_animation_speed(pixel_animator.animation))
	AstralFx.spawn(_world(), "blink_vanish", blink_start)
	if _blink_left <= 0.0:
		_process_blink(0.0)


func _process_blink(delta: float) -> void:
	_blink_left -= delta
	while blink_phase != "" and _blink_left <= 0.0:
		_advance_blink()


func _advance_blink() -> void:
	match blink_phase:
		"vanish":
			blink_phase = "gone"
			_blink_left += hero.blink_gone_time
			global_position = blink_end
			modulate.a = 0.0
			pixel_animator.speed_scale = 1.0
			AstralFx.spawn_trail(_world(), blink_start, blink_end, hero.blink_gone_time + hero.blink_appear_time)
		"gone":
			blink_phase = "appear"
			_blink_left += hero.blink_appear_time
			modulate.a = 1.0
			pixel_animator.trigger("dash", _dash_direction, hero.blink_appear_time)
			pixel_animator.pause()
			pixel_animator.frame = 3
			AstralFx.spawn(_world(), "blink_reappear", blink_end)
		_:
			blink_phase = ""
			_blink_left = 0.0
			pixel_animator.speed_scale = 1.0
			pixel_animator.play()
			set_astral_charge(true)
			blink_finished.emit()


## Ends a blink at once (room change, menus, death): the hero is shown where it is now.
func _end_blink() -> void:
	if blink_phase == "":
		return
	blink_phase = ""
	_blink_left = 0.0
	modulate.a = 1.0
	pixel_animator.speed_scale = 1.0
	if not pixel_animator.is_playing():
		pixel_animator.play()


## Enemies start no new attack on the hero while it is gone (telegraphs already started land).
func is_untargetable() -> bool:
	return blink_phase == "gone"


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0 or freeze_invulnerable


## Where a blink from `start` ends. Walls and pillars stop it (with the 0.8.2b wall slide);
## enemies and pits do not. If the end overlaps a pit, wall or obstacle, the nearest free spot
## back along the path is used, so the hero never lands in a pit.
func blink_destination(start: Vector2, direction: Vector2, distance: float) -> Vector2:
	blink_path = PackedVector2Array([start])
	var saved_position := global_position
	var saved_mask := collision_mask
	collision_mask = WALL_LAYER
	global_position = start
	var travel_direction := direction.normalized()
	var left := distance
	for _step in range(4):
		if left <= 0.5 or travel_direction == Vector2.ZERO:
			break
		var collision := move_and_collide(travel_direction * left)
		if collision == null:
			left = 0.0
			blink_path.append(global_position)
			break
		left -= collision.get_travel().length()
		blink_path.append(global_position)
		var slide := wall_slide_direction(travel_direction, [collision.get_normal()])
		if slide == Vector2.ZERO:
			break
		if not slide.is_equal_approx(travel_direction):
			dash_slides += 1
		travel_direction = slide
	collision_mask = saved_mask
	global_position = saved_position
	return _landing_point(blink_path)


## The last free point on the path (walked back from the end in BLINK_BACK_STEP steps).
func _landing_point(path: PackedVector2Array) -> Vector2:
	for index in range(path.size() - 1, 0, -1):
		var to := path[index]
		var from := path[index - 1]
		var length := from.distance_to(to)
		var walked := 0.0
		while walked <= length:
			var point := to.move_toward(from, walked)
			if spot_is_free(point):
				return point
			walked += BLINK_BACK_STEP
	return path[0]


## True when the hero's body fits at `point` without touching a wall, pillar or pit.
func spot_is_free(point: Vector2) -> bool:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var box := RectangleShape2D.new()
	var size := Vector2(30, 30)
	if shape_node != null and shape_node.shape is RectangleShape2D:
		size = (shape_node.shape as RectangleShape2D).size
	box.size = size - Vector2.ONE
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	# The movement box sits on the feet (v0.8.5b), below the body origin.
	query.transform = Transform2D(0.0, point + (shape_node.position if shape_node != null else Vector2.ZERO))
	query.collision_mask = WALL_LAYER | RoomLayout.PIT_LAYER
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func charge_bonus() -> float:
	return hero.trait_value if hero != null and hero.trait_id == "astral_charge" else 0.0


func has_astral_charge() -> bool:
	return _charge_left > 0.0


## Gains (hero.astral.charge_time seconds, never stacks) or clears the charge.
func set_astral_charge(charged: bool) -> void:
	var was := _charge_left > 0.0
	_charge_left = hero.charge_time if charged and charge_bonus() > 0.0 else 0.0
	_update_charge_look()
	if was != (_charge_left > 0.0):
		astral_charge_changed.emit(_charge_left > 0.0)


func _process_charge(delta: float) -> void:
	if _charge_left <= 0.0:
		return
	_charge_left = maxf(0.0, _charge_left - delta)
	if _charge_left <= 0.0:
		set_astral_charge(false)
	else:
		var glow := get_node_or_null(AstralFx.ChargeGlow.NODE_NAME) as AstralFx.ChargeGlow
		if glow != null:
			glow.facing = pixel_animator.facing


func _charge_key(source: Object, attack_number: int) -> String:
	if source == null:
		return ""
	var number := attack_number
	if number < 0 and source.get("_attack_count") != null:
		number = int(source.get("_attack_count"))
	return "%d:%d" % [source.get_instance_id(), number]


## True when a hit from this weapon attack gets the Astral Charge bonus: the attack that
## spent the charge, or any attack while charged (the first hit that lands spends it).
func charge_would_apply(source: Object, attack_number: int) -> bool:
	var key := _charge_key(source, attack_number)
	if key == "":
		return false
	return key == _charged_key or _charge_left > 0.0


func _spend_charge(key: String) -> void:
	_charged_key = key
	set_astral_charge(false)


## Crystal glow (additive halo + sparkles) and a brighter sprite while charged.
func _update_charge_look() -> void:
	var glow := get_node_or_null(AstralFx.ChargeGlow.NODE_NAME) as AstralFx.ChargeGlow
	var charged := _charge_left > 0.0
	if charged and glow == null:
		glow = AstralFx.ChargeGlow.new()
		add_child(glow)
	if glow != null:
		glow.visible = charged
		glow.strength = hero.charge_glow if hero != null else 0.6
		glow.facing = pixel_animator.facing
	var base := hero.visual_tint() if hero != null else Color.WHITE
	var boost := (hero.charge_glow if hero != null else 0.0) if charged else 0.0
	pixel_animator.self_modulate = base * Color(1.0 + boost * 0.15, 1.0 + boost * 0.3, 1.0 + boost * 0.45, 1.0)
