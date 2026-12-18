class_name BossEnemy
extends CharacterBody2D
## v0.8.3 boss skill runner (docs/v082-boss-skills-spec.md). Each boss has its own kit
## (scripts/boss_skills/*_kit.gd): 3 skills for a Mini Boss, 4 skills + 1 Ultimate for a Final
## Boss. Every number is in data/bosses/boss_skills.tres / config/tuning.csv (boss.*).
## - Mini Boss: below rules.mini_enrage_at HP its pauses are shorter and skill 3 is picked more.
## - Final Boss: P1 skills 1-2; P2 (below rules.p2_at) skills 1-4 with faster, bigger, harder
##   values; P3 (below rules.p3_at) casts the Ultimate at once, then every rules.ult_repeat s
##   (Hardcore rules.hardcore_ult_repeat). The boss is never invulnerable.
## - Picks a random usable skill, never the same one twice in a row; skills in range of the hero
##   get rules.range_weight.
## - Wind-ups: stage value x Hardcore x Endless tier, never below ai.min_telegraph.
## - No body contact damage (as before 0.8.3); only skills hurt.

signal defeated(enemy: Node)
signal phase_changed(phase: int)
## A skill started (tests, review tools).
signal skill_started(skill: String)
## An Ultimate wave started; `safe_points` are spots a hero can stand on unharmed (tests).
signal ultimate_wave(index: int, safe_points: Array)

@export_enum("mini", "final") var boss_kind := "mini"
@export_enum("stone_ruins", "arcane_ruins", "forged_remnants", "rootbound") var theme_id := "stone_ruins"
@export var move_speed := 68.0
## v0.8 mode and Endless tier multipliers, set by the controller before the boss enters the tree.
var hp_mult := 1.0
var damage_mult := 1.0
## v0.8.3: run mode id and Endless tier (0 outside Endless), set by the controller.
var mode_id := "normal"
var tier := 0

var boss_id := ""
var kit: BossKit
## 1 / 2 / 3. A Mini Boss uses 1 and 2 (2 = enraged).
var phase := 1
var enraged := false
## "idle", "casting", "stunned"
var state := "idle"
var current_skill := ""
var last_skill := ""
## Seconds until the next skill may start.
var _attack_timer := 1.2
## Seconds until the Ultimate may repeat (-1 = not in P3 yet).
var ult_timer := -1.0
var _stun_left := 0.0
## Kept for the v0.7 Phase B charge tests: a charge runs while _charge_remaining > 0.
var _telegraph_timer := 0.0
var _charge_direction := Vector2.ZERO
var _charge_remaining := 0.0
var _charge_speed := 430.0
var _charge_damage := 0.0
var _charge_hit := false
var _charge_stun := 0.0
## Set by a kit while it moves the boss itself (slides, blinks) or roots it (Ultimates).
var held := false
var _dead := false
## v0.8.5b fight log (BossFightLog): casts and phase changes with the time and HP share.
var fight_log: Array[Dictionary] = []
var _fight_time := 0.0
var _log_written := false
var _skill_label: Label
var _skill_label_tween: Tween
var _target: CharacterBody2D
var _facing := Vector2.DOWN
## Tests: every skill cast and every telegraph [{skill, windup, damaging}].
var skill_log: Array[String] = []
var telegraph_log: Array[Dictionary] = []

const PRODUCTION_SCALES := {"temple_colossus": 0.51, "arcane_bishop": 0.44, "astral_nexus": 0.72, "steam_juggernaut": 0.44, "forge_lord": 0.78, "stone_guardian": 0.58, "grove_warden": 0.55, "elder_treant": 1.0}
# Keep feet near the original movement body while enlarging only the artwork.
const PRODUCTION_OFFSETS := {"temple_colossus": -32.0, "arcane_bishop": -14.0, "astral_nexus": -40.0, "steam_juggernaut": -13.0, "forge_lord": -47.0, "stone_guardian": -24.0, "grove_warden": -33.0, "elder_treant": -67.0}
const HP_BAR_Y := {"temple_colossus": -91.0, "arcane_bishop": -77.0, "astral_nexus": -135.0, "steam_juggernaut": -74.0, "forge_lord": -149.0, "stone_guardian": -104.0, "grove_warden": -109.0, "elder_treant": -190.0}

## Phase B: A* around walls and pits when the player is out of sight. Charges still stop
## on any collision (walls, pillars and pits) via move_and_slide.
var navigator := EnemyNavigator.new()

@onready var health: HealthComponent = $Health
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
## v0.8.5b: centre of the movement collider (on the drawn feet), from the origin (ActorFeet).
var foot_offset := Vector2.ZERO
@onready var hurtbox: DamageHurtbox = $Hurtbox
@onready var pixel_animator: PixelAnimator = $PixelAnimator


func _process(_delta: float) -> void:
	if has_meta("mark_until"):
		if float(get_meta("mark_until")) <= Time.get_ticks_msec() / 1000.0:
			remove_meta("mark_until")
		queue_redraw()
	if state == "stunned":
		queue_redraw()


func _ready() -> void:
	var tuning := GameData.enemy_tuning()
	var config := GameData.boss_skills()
	boss_id = RoomTheme.boss(theme_id, boss_kind == "final")
	move_speed = tuning.final_boss_speed if boss_kind == "final" else tuning.mini_boss_speed
	health.max_health = config.value(boss_id + ".hp") * hp_mult
	health.reset_health()
	_attack_timer = config.value("rules.first_skill_delay")
	pixel_animator.set_art_scale(float(PRODUCTION_SCALES.get(boss_id, 2.6 if boss_kind == "final" else 2.15)))
	pixel_animator.position.y = float(PRODUCTION_OFFSETS.get(boss_id, 0.0))
	pixel_animator.configure(boss_id)
	ActorFeet.apply(self, collision_shape, pixel_animator, "boss")
	hurtbox.configure_actor(boss_id)
	hurtbox.position.y = pixel_animator.position.y
	collision_mask |= RoomLayout.PIT_LAYER
	health.health_changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_target = get_tree().get_first_node_in_group("player") as CharacterBody2D
	kit = BossKit.create(self)
	queue_redraw()


# --- Values ----------------------------------------------------------------------------------------

func rule(key: String) -> float:
	return GameData.boss_skills().value("rules." + key)


func is_final() -> bool:
	return boss_kind == "final"


func is_hardcore() -> bool:
	return mode_id == "hardcore"


## Skills usable now, in spec order.
func usable_skills() -> Array:
	var all := BossSkillConfig.skills_for(boss_id)
	if is_final() and phase == 1:
		return all.slice(0, 2)
	return all


## Stage wind-up (before Hardcore and Endless).
func stage_windup(ultimate := false) -> float:
	if ultimate:
		return rule("ult_windup")
	if not is_final():
		return rule("mini_windup")
	return rule("p1_windup") if phase == 1 else rule("p2_windup")


## Wind-up of a telegraph: the stage value (or a skill's own longer delay) x Hardcore x Endless
## tier, never below ai.min_telegraph.
func windup(delay := 0.0, ultimate := false) -> float:
	var base := maxf(stage_windup(ultimate), delay)
	base *= windup_mult()
	return maxf(base, GameData.difficulty().ai_min_telegraph)


func windup_mult() -> float:
	var mult := rule("hardcore_windup_mult") if is_hardcore() else 1.0
	return mult * maxf(0.0, 1.0 - rule("tier_windup_step") * tier)


func cooldown() -> float:
	if not is_final():
		return rule("mini_cooldown") * (rule("mini_enrage_cooldown_mult") if enraged else 1.0)
	return rule("p1_cooldown") if phase == 1 else rule("p2_cooldown")


func area_mult() -> float:
	var mult := rule("p2_area_mult") if is_final() and phase >= 2 else 1.0
	return mult * (1.0 + minf(rule("tier_area_step") * tier, rule("tier_area_max")))


func count_bonus() -> int:
	return int(minf(rule("tier_count_step") * tier, rule("tier_count_max")))


## A skill hit before the hit cap (the cap is applied when it lands, against the hero's max HP).
func skill_damage(base: float, ultimate := false) -> float:
	var mult := rule("p2_damage_mult") if is_final() and phase >= 2 and not ultimate else 1.0
	return base * damage_mult * mult


func ult_repeat() -> float:
	return rule("hardcore_ult_repeat") if is_hardcore() else rule("ult_repeat")


func log_telegraph(skill: String, seconds: float, damaging: bool) -> void:
	telegraph_log.append({"skill": skill, "windup": seconds, "damaging": damaging})


func target() -> CharacterBody2D:
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as CharacterBody2D
	return _target


func heal_fraction(fraction: float) -> void:
	if _dead or fraction <= 0.0:
		return
	health.heal(health.max_health * fraction)


# --- Loop ------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _dead:
		velocity = Vector2.ZERO
		return
	_process_fight_time(delta)
	if target() == null or not _target.is_combat_active():
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
		return
	var aim := _target.global_position - global_position
	if aim.length_squared() > 0.001 and state != "casting":
		_facing = PixelAnimator.stable_enemy_facing(aim, _facing)
	if _charge_remaining > 0.0:
		_process_charge(delta)
		return
	if state == "stunned":
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
		_stun_left -= delta
		if _stun_left <= 0.0:
			state = "idle"
		return
	if state == "casting":
		velocity = Vector2.ZERO
		if not held:
			pixel_animator.set_motion("idle", _facing)
		return
	if ult_timer > 0.0:
		ult_timer = maxf(0.0, ult_timer - delta)
	# v0.8.2c: a blinking Astral Blinker is gone; no new skill starts (telegraphs above land).
	if _target.has_method("is_untargetable") and _target.is_untargetable():
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
		return
	_attack_timer -= delta
	var offset := _target.global_position - global_position
	if offset.length() > rule("stop_distance"):
		# v0.8.2: the shared flow field (EnemyDirector); A* only without a director.
		var brain := EnemyDirector.find(get_tree())
		var direction := brain.steer(self) if brain != null else navigator.steer(self, _target, delta)
		velocity = direction * move_speed * (1.2 if is_final() and phase >= 2 else 1.0)
		move_and_slide()
		pixel_animator.set_motion("walk", _facing)
	else:
		velocity = Vector2.ZERO
		pixel_animator.set_motion("idle", _facing)
	if is_final() and phase == 3 and ult_timer == 0.0:
		cast(BossSkillConfig.ultimate_for(boss_id))
	elif _attack_timer <= 0.0:
		cast(pick_skill())


## Weighted random pick: never the last skill twice in a row (when another is usable); skills
## whose reach covers the hero x rules.range_weight; an enraged Mini Boss: skill 3 x weight.
func pick_skill(rng: RandomNumberGenerator = null) -> String:
	var skills := usable_skills()
	if skills.is_empty():
		return ""
	var choices: Array = []
	var weights: Array[float] = []
	var distance := global_position.distance_to(_target.global_position) if target() != null else 0.0
	var config := GameData.boss_skills()
	for index in range(skills.size()):
		var skill: String = skills[index]
		if skill == last_skill and skills.size() > 1:
			continue
		if kit != null and not kit.can_cast(skill):
			continue
		var weight := 1.0
		if distance <= config.value("%s.%s.reach" % [boss_id, skill]):
			weight *= rule("range_weight")
		if not is_final() and enraged and index == 2:
			weight *= rule("mini_enrage_skill3_weight")
		choices.append(skill)
		weights.append(weight)
	if choices.is_empty():
		return skills[0] if skills[0] != last_skill else ""
	var total := 0.0
	for weight in weights:
		total += weight
	var roll := (rng.randf() if rng != null else randf()) * total
	for index in range(choices.size()):
		roll -= weights[index]
		if roll <= 0.0:
			return choices[index]
	return choices[choices.size() - 1]


## Runs one skill (or the Ultimate). The boss stands still unless the kit moves it.
func cast(skill: String) -> void:
	if skill == "" or state != "idle" or _dead or kit == null:
		_attack_timer = 0.3
		return
	var ultimate := skill == BossSkillConfig.ultimate_for(boss_id)
	state = "casting"
	current_skill = skill
	last_skill = skill if not ultimate else last_skill
	skill_log.append(skill)
	fight_log.append({"t": _fight_time, "kind": "cast", "skill": skill, "phase": phase, "hp": hp_share()})
	_show_skill_name(skill)
	skill_started.emit(skill)
	velocity = Vector2.ZERO
	await kit.cast(skill)
	if _dead or not is_inside_tree():
		return
	held = false
	current_skill = ""
	if state == "casting":
		state = "idle"
	_attack_timer = cooldown()
	if ultimate:
		ult_timer = ult_repeat()


func play_attack_pose(seconds := 0.3) -> void:
	pixel_animator.trigger("attack", _facing, seconds)


func face(direction: Vector2) -> void:
	if direction.length_squared() > 0.001:
		_facing = PixelAnimator.stable_enemy_facing(direction, _facing)


## Starts a charge along `direction`. stun > 0: hitting a wall, pillar or pit stuns the boss.
func start_charge(direction: Vector2, length: float, speed: float, damage := 0.0, stun := 0.0) -> void:
	_charge_direction = direction.normalized()
	_charge_remaining = length
	_charge_speed = speed
	_charge_damage = damage
	_charge_hit = false
	_charge_stun = stun
	play_attack_pose(0.3)


func is_charging() -> bool:
	return _charge_remaining > 0.0


func _process_charge(delta: float) -> void:
	var step := minf(_charge_speed * delta, _charge_remaining)
	velocity = _charge_direction * step / maxf(delta, 0.0001)
	_charge_remaining -= step
	move_and_slide()
	pixel_animator.set_motion("dash", _charge_direction)
	if get_slide_collision_count() > 0:
		_charge_remaining = 0.0
		if _charge_stun > 0.0:
			stun(_charge_stun)
	if not _charge_hit and _charge_damage > 0.0 and global_position.distance_to(_target.global_position) < 48.0:
		_charge_hit = BossHazard.hurt(_target, _charge_damage)


## Punish window (Shield Charge into a wall, Overheat Rush). The current skill ends.
func stun(seconds: float) -> void:
	_charge_remaining = 0.0
	_stun_left = maxf(_stun_left, seconds)
	state = "stunned"
	pixel_animator.trigger("hurt", _facing, minf(seconds, 0.4))


func is_stunned() -> bool:
	return state == "stunned"


func take_damage(amount: float) -> bool:
	return health.take_damage(amount)


func take_effect_damage(amount: float) -> bool:
	return health.take_effect_damage(amount)


func is_dead() -> bool:
	return _dead


func _on_health_changed(current: float, maximum: float) -> void:
	if current > 0.0 and not _dead:
		var share := current / maxf(maximum, 1.0)
		if is_final():
			if phase == 1 and share <= rule("p2_at"):
				phase = 2
				fight_log.append({"t": _fight_time, "kind": "phase", "phase": phase, "hp": share})
				phase_changed.emit(phase)
			if phase == 2 and share <= rule("p3_at"):
				phase = 3
				ult_timer = 0.0
				fight_log.append({"t": _fight_time, "kind": "phase", "phase": phase, "hp": share})
				phase_changed.emit(phase)
		elif not enraged and share <= rule("mini_enrage_at"):
			enraged = true
			phase = 2
			fight_log.append({"t": _fight_time, "kind": "phase", "phase": phase, "hp": share})
			phase_changed.emit(phase)
	queue_redraw()


func _on_damaged(_amount: float) -> void:
	CombatNumbers.report(self, _amount, has_meta("crit_next"))
	GameAudio.play_sfx("damage")
	if state != "casting":
		pixel_animator.trigger("hurt", _facing, 0.18)
	pixel_animator.modulate = Color("ffe1bc")
	var tween := create_tween()
	tween.tween_property(pixel_animator, "modulate", Color.WHITE, 0.18)
	queue_redraw()


## Frees every hazard, zone, obstacle, target and summon this boss made.
func clear_spawned() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("boss_spawned"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
	for node in get_tree().get_nodes_in_group("boss_summons"):
		if is_instance_valid(node) and not node.is_queued_for_deletion() and node.has_method("take_damage"):
			node.queue_free()
	var player := target()
	if player != null and player.has_method("clear_boss_effects"):
		player.clear_boss_effects()


## Boss HP share now (0..1).
func hp_share() -> float:
	return health.current_health / maxf(health.max_health, 1.0)


func _process_fight_time(delta: float) -> void:
	if not _dead:
		_fight_time += delta


## v0.8.5b: the fight ends (killed, or the run ended / the hero died): append it to the log once.
func write_fight_log(result: String) -> void:
	if _log_written or fight_log.is_empty() and result != "killed":
		return
	_log_written = true
	BossFightLog.append(BossFightLog.format_fight(boss_id, boss_kind, mode_id, health.max_health, result, _fight_time, fight_log))


## The skill's name above the boss for rules.skill_name_time s (rules.skill_names = 1).
func _show_skill_name(skill: String) -> void:
	if rule("skill_names") < 0.5 or not BossSkillConfig.SKILL_NAMES.has(skill):
		return
	var names: Array = BossSkillConfig.SKILL_NAMES[skill]
	if _skill_label == null:
		_skill_label = Label.new()
		_skill_label.name = "SkillName"
		_skill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_skill_label.add_theme_font_size_override("font_size", 16)
		_skill_label.add_theme_color_override("font_color", Color("ffd98a") if skill != BossSkillConfig.ultimate_for(boss_id) else Color("ff8a7a"))
		_skill_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
		_skill_label.add_theme_constant_override("outline_size", 5)
		_skill_label.z_index = 30
		_skill_label.z_as_relative = false
		_skill_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_skill_label)
	var ultimate := skill == BossSkillConfig.ultimate_for(boss_id)
	_skill_label.add_theme_color_override("font_color", Color("ff8a7a") if ultimate else Color("ffd98a"))
	_skill_label.text = String(names[1] if Loc.current() == "th" else names[0]).to_upper()
	_skill_label.size = Vector2(240, 24)
	var top := hurtbox.position.y - 44.0
	var shape := hurtbox.collision_shape.shape as RectangleShape2D if hurtbox.collision_shape != null else null
	if shape != null:
		top = hurtbox.position.y + hurtbox.collision_shape.position.y - shape.size.y * 0.5 - 30.0
	_skill_label.position = Vector2(-120.0, top)
	_skill_label.modulate.a = 1.0
	_skill_label.visible = true
	if _skill_label_tween != null:
		_skill_label_tween.kill()
	_skill_label_tween = create_tween()
	_skill_label_tween.tween_interval(maxf(0.1, rule("skill_name_time") - 0.25))
	_skill_label_tween.tween_property(_skill_label, "modulate:a", 0.0, 0.25)


func _on_died() -> void:
	write_fight_log("killed")
	_dead = true
	velocity = Vector2.ZERO
	_charge_remaining = 0.0
	clear_spawned()
	pixel_animator.trigger("death", _facing, 0.5)
	collision_shape.set_deferred("disabled", true)
	hurtbox.collision_shape.set_deferred("disabled", true)
	defeated.emit(self)
	queue_redraw()
	var death_time := 0.52
	if pixel_animator.actor_id in ["grove_warden", "elder_treant"]:
		death_time = float(pixel_animator.sprite_frames.get_frame_count(pixel_animator.animation)) / pixel_animator.sprite_frames.get_animation_speed(pixel_animator.animation) + 0.03
	await get_tree().create_timer(death_time).timeout
	queue_free()


func _exit_tree() -> void:
	if not _dead:
		write_fight_log("hero_died_or_left")
		clear_spawned()


func _draw() -> void:
	if not _dead:
		var marker_half := 30.0 if boss_kind == "final" else 24.0
		var marker_color := Color("c5a46e") if boss_kind == "final" else Color("a6adb0")
		var marker_y := 35.0 if pixel_animator.actor_id == "temple_colossus" else (40.0 if pixel_animator.actor_id in ["arcane_bishop", "astral_nexus", "steam_juggernaut"] else 43.0 if pixel_animator.actor_id == "forge_lord" else 42.0)
		if pixel_animator.actor_id == "stone_guardian":
			marker_y = 38.0
		draw_rect(Rect2(-marker_half, marker_y, marker_half * 2.0, 6), Color(0.025, 0.04, 0.06, 0.82))
		draw_rect(Rect2(-marker_half, marker_y - 1.0, 5, 6), marker_color)
		draw_rect(Rect2(marker_half - 5, marker_y - 1.0, 5, 6), marker_color)
		draw_rect(Rect2(-3, marker_y + 3.0, 6, 3), marker_color)
	if has_meta("mark_until"):
		draw_arc(Vector2.ZERO, 39.0, 0.0, TAU, 32, Color("ffe45e"), 4.0)
	if state == "stunned" and not _dead:
		# Punish window: stars over the head.
		var hp_top := float(HP_BAR_Y.get(pixel_animator.actor_id, -54.0)) - 10.0
		var spin := Time.get_ticks_msec() / 1000.0 * 5.0
		for index in range(3):
			var at := Vector2(0.0, hp_top) + Vector2.RIGHT.rotated(spin + TAU * index / 3.0) * Vector2(22.0, 6.0)
			draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), Color("ffe45e"))
	var ratio := health.current_health / maxf(health.max_health, 1.0)
	var hp_y := float(HP_BAR_Y.get(pixel_animator.actor_id, -54.0))
	draw_rect(Rect2(-38.0, hp_y, 76.0, 6.0), Color("291524"), true)
	draw_rect(Rect2(-38.0, hp_y, 76.0 * ratio, 6.0), Color("75ef91"), true)
	if is_final():
		# Phase marks at the P2 and P3 thresholds.
		for share in [rule("p2_at"), rule("p3_at")]:
			draw_rect(Rect2(-38.0 + 76.0 * share - 1.0, hp_y - 1.0, 2.0, 8.0), Color("f2e6c8"))
