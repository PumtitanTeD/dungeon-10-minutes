extends SceneTree
## v0.8.2b feedback pass (docs/v082b-feedback-spec.md), part 1: A1 reward fallbacks and the
## challenge-failed notice, A2 low-HP tint and shake, B1 dash wall slide / 8-way snap /
## distance, B2 stick dead zone and the Analog movement toggle, B3 level-up freeze (hero moves,
## weapons silent, invulnerable), B4 damage and heal numbers with the toggle, B5 spawn safety
## (500 seeded rooms, markers), G Divine effects with Reduce motion / Combat effects, H2 HUD
## top row in EN and TH, H4 .gitignore.

const TEST_SAVE := "user://v082b_feel_test_progress.cfg"
const ARENA_SCRIPT := preload("res://scripts/arena.gd")
const PLAYER := preload("res://scripts/player.gd")

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var ui: M3Interface
var state: M3RunState


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func frames(count := 2) -> void:
	for _i in range(count):
		await process_frame


func physics(count := 2) -> void:
	for _i in range(count):
		await physics_frame


func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	M55UiKit.set_reduce_motion(false)
	M55UiKit.set_effects(true)
	M55UiKit.set_analog_movement(false)
	M55UiKit.set_combat_numbers(true)
	Tuning.load_from(Tuning.CSV_PATH)
	_test_pure_rules()
	await _new_scene()
	await _test_a1_fallbacks()
	await _new_scene()
	await _test_a2_low_hp()
	await _new_scene()
	await _test_b1_dash()
	await _new_scene()
	await _test_b2_stick()
	await _new_scene()
	await _test_b3_freeze()
	await _new_scene()
	await _test_b4_numbers()
	await _new_scene()
	await _test_b5_spawns()
	await _new_scene()
	await _test_g_divine()
	await _test_h2_hud()
	_test_h4_gitignore()
	M55UiKit.set_reduce_motion(false)
	M55UiKit.set_effects(true)
	M55UiKit.set_analog_movement(false)
	M55UiKit.set_combat_numbers(true)
	Loc.set_language("en")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	Engine.time_scale = 1.0
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	ui = scene.m3_interface
	state = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	await frames()


## An empty "open" room with the hero at `at`, in combat.
func _open_room(at := Vector2(480, 270)) -> void:
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	scene.player.position = at
	scene.player._dash_remaining = 0.0
	scene.player._dash_cooldown_remaining = 0.0
	scene.run_state = "combat"
	await physics(2)


# --- pure rules ----------------------------------------------------------------------------

func _test_pure_rules() -> void:
	var fb := GameData.feedback()
	check(is_equal_approx(GameData.run_config().challenge_time_limit, 45.0) and Tuning.has_key("room.challenge_time_limit"), "A1: the Challenge time limit is 45 s (tuning key room.challenge_time_limit)")
	check(GameData.room_type("challenge").fail_gold == 15, "A1: a failed challenge still gives 15 gold")
	check(is_equal_approx(fb.lowhp_strength(0.6), 0.0) and is_equal_approx(fb.lowhp_strength(0.5), 0.0), "A2: no tint at 50% HP or more")
	check(is_equal_approx(fb.lowhp_strength(0.325), 0.5) and fb.lowhp_strength(0.4) > 0.0 and fb.lowhp_strength(0.4) < fb.lowhp_strength(0.3), "A2: the tint grows as HP drops (half way at 32.5%)")
	check(is_equal_approx(fb.lowhp_strength(0.15), 1.0) and is_equal_approx(fb.lowhp_strength(0.05), 1.0), "A2: strongest at 15% HP or less")
	# Owner review of 0.8.2-alpha.2: softer peak, red only on the outer edges, clear centre.
	check(is_equal_approx(fb.lowhp_max_alpha, 0.45) and fb.lowhp_edge <= 0.2, "A2: peak 0.45 and the red stays on the outer edges (edge %.2f, centre clear)" % fb.lowhp_edge)
	check(is_equal_approx(fb.shake_mult(1.0), 1.0) and is_equal_approx(fb.shake_mult(0.6), 1.5) and is_equal_approx(fb.shake_mult(0.2), 2.0) and is_equal_approx(fb.shake_mult(0.05), 2.0), "A2: hit shake x1 at full HP, x1.5 at 60%, x2 at 20% or less")
	var keys_ok := true
	for key in ["fx.lowhp.start", "fx.lowhp.full", "fx.lowhp.max_alpha", "fx.lowhp.edge", "fx.lowhp.shake_max", "fx.lowhp.shake_full", "hero.dash_distance_mult", "input.dead_zone", "numbers.merge", "numbers.max", "spawn.safe_radius", "spawn.marker_time", "clock.frenzy_edge", "divine.ray_speed"]:
		keys_ok = keys_ok and Tuning.has_key(key)
	check(keys_ok, "tuning keys exist for A2, B1, B2, B4, B5, H1 and G")
	check(is_equal_approx(fb.dash_distance_mult, 1.35), "B1: dash distance x1.35")
	# 8-direction snap within 12 degrees.
	var right := Vector2.RIGHT
	check(PLAYER.snap_dash_direction(right.rotated(deg_to_rad(10.0))).is_equal_approx(right), "B1: 10 degrees off right snaps to right")
	check(PLAYER.snap_dash_direction(right.rotated(deg_to_rad(-11.5))).is_equal_approx(right), "B1: -11.5 degrees snaps to right")
	var twenty := right.rotated(deg_to_rad(20.0))
	check(PLAYER.snap_dash_direction(twenty).is_equal_approx(twenty), "B1: 20 degrees is not snapped (outside +/-12)")
	check(PLAYER.snap_dash_direction(right.rotated(deg_to_rad(36.0))).is_equal_approx(right.rotated(PI / 4.0)), "B1: 36 degrees snaps to the 45 degree diagonal")
	var snaps_ok := true
	for index in range(8):
		var direction := right.rotated(TAU * index / 8.0 + deg_to_rad(7.0))
		snaps_ok = snaps_ok and PLAYER.snap_dash_direction(direction).is_equal_approx(right.rotated(TAU * index / 8.0))
	check(snaps_ok, "B1: all 8 directions snap")
	# Wall slide math.
	var down_left := Vector2(-1, 1).normalized()
	check(PLAYER.wall_slide_direction(down_left, [Vector2.UP]).is_equal_approx(Vector2.LEFT), "B1: south wall + down-left = left")
	check(PLAYER.wall_slide_direction(Vector2(1, -1).normalized(), [Vector2.DOWN]).is_equal_approx(Vector2.RIGHT), "B1: north wall + up-right = right")
	check(PLAYER.wall_slide_direction(down_left, [Vector2.RIGHT]).is_equal_approx(Vector2.DOWN), "B1: west wall + down-left = down")
	check(PLAYER.wall_slide_direction(Vector2(1, -1).normalized(), [Vector2.LEFT]).is_equal_approx(Vector2.UP), "B1: east wall + up-right = up")
	check(PLAYER.wall_slide_direction(Vector2.DOWN, [Vector2.UP]) == Vector2.ZERO, "B1: head-on into a wall stops the dash")
	check(PLAYER.wall_slide_direction(down_left, [Vector2.UP, Vector2.RIGHT]) == Vector2.ZERO, "B1: into a corner stops the dash")
	# Stick.
	M55UiKit.analog_movement = false
	check(PLAYER.stick_vector(Vector2(0.1, 0.0)) == Vector2.ZERO and PLAYER.stick_vector(Vector2(0.149, 0.0)) == Vector2.ZERO, "B2: input inside the 15% dead zone is ignored")
	check(PLAYER.stick_vector(Vector2(0.2, 0.0)).is_equal_approx(Vector2.RIGHT) and is_equal_approx(PLAYER.stick_vector(Vector2(0.3, 0.3)).length(), 1.0), "B2: past the dead zone the hero moves at full speed")
	var analog_dir := Vector2(0.3, 0.1)
	check(PLAYER.stick_vector(analog_dir).is_equal_approx(analog_dir.normalized()), "B2: the direction stays analog")
	M55UiKit.analog_movement = true
	check(PLAYER.stick_vector(analog_dir).is_equal_approx(analog_dir), "B2: Analog movement on keeps the raw stick value")
	M55UiKit.analog_movement = false


# --- A1 ------------------------------------------------------------------------------------

## Every weapon Lv5 and every passive maxed: the card pools are empty.
func _empty_pools() -> void:
	for item in state.slots:
		state.weapon_levels[String(item.type)] = M3RunState.MAX_WEAPON_LEVEL
	for passive_id in state.passive_pool():
		state.passive_levels[passive_id] = state.passive_cap(passive_id)


## Clears the current room as `room_type` and walks the post-clear flow, taking the first
## enabled option of every screen, until the path screen (or the run ends). Returns the modes
## seen; `empty` lists screens with no usable option.
func _walk_flow(room_type: String, setup: Callable = Callable()) -> Dictionary:
	ui.force_close()
	var room: Dictionary = scene.get_current_room()
	for key in ["twist", "elite", "escort", "reward_div"]:
		room.erase(key)
	room["type"] = room_type
	room["enemy_count"] = 1
	scene.challenge_condition = ""
	scene._challenge_failed = false
	scene._room_completed = false
	scene._spawned_enemies = 0
	scene._scheduled_enemies = 1
	scene.run_state = "combat"
	state.pending_interaction = ""
	state.notices.clear()
	if setup.is_valid():
		setup.call()
	scene.debug_defeat_room_enemies(true)
	await frames(2)
	var seen: Array[String] = []
	var empty: Array[String] = []
	for _step in range(16):
		if not ui.panel.visible:
			break
		seen.append(ui.mode)
		if ui.mode == "path":
			break
		if ui.mode == "shop":
			# The old Shop room (kept in code at weight 0): leave with BACK.
			ui.close_modal()
			await frames(2)
			continue
		var buttons := _usable_buttons()
		if buttons.is_empty():
			empty.append(ui.mode)
			break
		ui._input_blocker.visible = false
		(buttons[0] as Button).pressed.emit()
		await frames(2)
		if ui.mode == "replace":
			ui.close_modal()
			await frames(1)
			if ui.mode == "confirm_discard":
				(ui.options.find_child("DiscardYes", true, false) as Button).pressed.emit()
				await frames(2)
	return {"seen": seen, "empty": empty}


func _usable_buttons() -> Array:
	var result: Array = []
	for node in ui.panel.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and not button.disabled and button.mouse_filter != Control.MOUSE_FILTER_IGNORE and button.name != "CloseButton":
			result.append(button)
	return result


func _test_a1_fallbacks() -> void:
	# The reported bug: a failed challenge used to end with no screen at all.
	var failed := await _walk_flow("challenge", func() -> void:
		scene.challenge_condition = "no_hit"
		scene._challenge_failed = true)
	check(failed.seen.size() >= 2 and failed.seen[0] == "notice" and failed.empty.is_empty(), "A1: a failed challenge shows a notice before the path cards (%s)" % str(failed.seen))
	await _walk_flow("challenge", func() -> void:
		scene.challenge_condition = "time"
		scene._room_elapsed = 99.0)
	# Re-open the notice to read its text.
	state.notices.append({"kind": "challenge_failed", "gold": 15, "condition": "time"})
	scene.run_state = "cleared"
	ui.advance_flow()
	await frames(2)
	var text := ui._info_rich.get_parsed_text()
	check(ui.mode == "notice" and text.contains("Challenge failed") and text.contains("+15") and ui.title_label.text == Loc.t("notice.challenge_failed.title"), "A1: the notice reads 'Challenge failed: +15 Gold' (%s)" % text)
	check(ui.options.find_child("NoticeDetail", true, false) != null and String((ui.options.find_child("NoticeDetail", true, false) as Label).text).contains("45"), "A1: it says why (over the 45 s limit)")
	Loc.set_language("th")
	ui.show_notice({"kind": "challenge_failed", "gold": 15, "condition": "no_hit"})
	await frames(1)
	check(ui._info_rich.get_parsed_text().contains("+15") and ui._info_rich.get_parsed_text().contains("ทอง"), "A1: the notice is translated (TH)")
	Loc.set_language("en")
	ui.force_close()
	# Every room type with empty card pools: every screen offers at least one option.
	_empty_pools()
	var all_ok := true
	var reports: Array[String] = []
	for room_type in ["combat", "elite", "challenge", "treasure", "shop", "rest", "event", "mini_boss"]:
		_empty_pools()
		var result := await _walk_flow(room_type)
		var ok: bool = result.empty.is_empty() and not result.seen.is_empty() and String(result.seen[-1]) == "path"
		all_ok = all_ok and ok
		reports.append("%s:%s" % [room_type, "/".join(result.seen)])
	check(all_ok, "A1: every room type with empty pools ends at the path cards, never an empty screen (%s)" % ", ".join(reports))
	_empty_pools()
	var gold_before := state.gold
	var cards := await _walk_flow("challenge")
	check("notice" in cards.seen and state.gold >= gold_before + GameData.run_config().empty_choice_gold, "A1: a challenge with nothing to upgrade falls back to gold and says so (%s)" % str(cards.seen))
	_empty_pools()
	state.pending_levels = 1
	state._prepare_choices()
	check(state.choices.is_empty() and state.pending_levels == 0 and not state.notices.is_empty() and String(state.notices[-1].kind) == "level_gold", "A1: a level-up with every passive maxed gives gold with a notice")
	state.notices.clear()


# --- A2 ------------------------------------------------------------------------------------

func _test_a2_low_hp() -> void:
	await _open_room()
	var health: HealthComponent = scene.player.health
	var max_hp := health.max_health
	var alpha_max := GameData.feedback().lowhp_max_alpha
	health.current_health = max_hp * 0.8
	health.health_changed.emit(health.current_health, max_hp)
	check(is_equal_approx(ui.low_hp_alpha(), 0.0) and not ui._low_hp_tint.visible, "A2: no red tint at 80% HP")
	health.current_health = max_hp * 0.4
	health.health_changed.emit(health.current_health, max_hp)
	var at_40 := ui.low_hp_alpha()
	check(at_40 > 0.05 and at_40 < alpha_max, "A2: some tint at 40%% HP (%.2f)" % at_40)
	health.current_health = max_hp * 0.1
	health.health_changed.emit(health.current_health, max_hp)
	check(is_equal_approx(ui.low_hp_alpha(), alpha_max), "A2: strongest tint at 10% HP")
	health.heal(max_hp * 0.6)
	check(is_equal_approx(ui.low_hp_alpha(), 0.0), "A2: the tint goes away at once after a heal to 70%")
	health.current_health = max_hp * 0.1
	health.health_changed.emit(health.current_health, max_hp)
	health.heal(max_hp * 0.3)
	check(ui.low_hp_alpha() > 0.0 and ui.low_hp_alpha() < alpha_max, "A2: a partial heal (to 40%) lowers it to match the current HP")
	M55UiKit.set_reduce_motion(true)
	health.current_health = max_hp * 0.1
	health.health_changed.emit(health.current_health, max_hp)
	check(is_equal_approx(ui.low_hp_alpha(), alpha_max), "A2: Reduce motion keeps the tint")
	check(CombatFeel.shake(scene.camera, 6.0) == null, "A2: Reduce motion turns the shake off")
	M55UiKit.set_reduce_motion(false)
	check(ui._low_hp_tint.get_index() < ui.get_node("HPBar").get_index(), "A2: the tint draws behind the HUD")


# --- B1 ------------------------------------------------------------------------------------

func _dash(from: Vector2, direction: Vector2) -> Vector2:
	scene.player.position = from
	scene.player.velocity = Vector2.ZERO
	scene.player._dash_remaining = 0.0
	scene.player._dash_cooldown_remaining = 0.0
	await physics(2)
	var start: Vector2 = scene.player.position
	check(scene.player.request_dash(direction), "B1: dash starts toward %s" % str(direction))
	await physics(30)
	return scene.player.position - start


func _test_b1_dash() -> void:
	await _open_room()
	var player: CharacterBody2D = scene.player
	check(is_equal_approx(player.dash_distance, player.base_dash_distance * 1.35), "B1: dash distance is the base x1.35 (%.1f)" % player.dash_distance)
	var room: Rect2 = ARENA_SCRIPT.INNER_BOUNDS
	var free := await _dash(Vector2(300, 270), Vector2.RIGHT)
	check(absf(free.x - player.dash_distance) < 6.0 and absf(free.y) < 1.0, "B1: a free dash travels the full distance (%.1f px)" % free.x)
	var south := await _dash(ActorFeet.place(player, Vector2(480, room.end.y - 12)), Vector2(-1, 1).normalized())
	check(south.x < -player.dash_distance * 0.75 and absf(south.y) < 16.0, "B1: south wall, down-left -> dashes left (%s)" % str(south))
	var north := await _dash(ActorFeet.place(player, Vector2(480, room.position.y + 12)), Vector2(1, -1).normalized())
	check(north.x > player.dash_distance * 0.75 and absf(north.y) < 16.0, "B1: north wall, up-right -> dashes right (%s)" % str(north))
	var west := await _dash(Vector2(room.position.x + 20, 200), Vector2(-1, 1).normalized())
	check(west.y > player.dash_distance * 0.75 and absf(west.x) < 16.0, "B1: west wall, down-left -> dashes down (%s)" % str(west))
	var east := await _dash(Vector2(room.end.x - 20, 340), Vector2(1, -1).normalized())
	check(east.y < -player.dash_distance * 0.75 and absf(east.x) < 16.0, "B1: east wall, up-right -> dashes up (%s)" % str(east))
	var corner := await _dash(Vector2(room.position.x + 24, room.end.y - 28), Vector2(-1, 1).normalized())
	check(corner.length() < 24.0, "B1: into a corner the dash stops (%s)" % str(corner))
	var head_on := await _dash(Vector2(480, room.end.y - 24), Vector2.DOWN)
	check(head_on.length() < 24.0, "B1: head-on into a wall the dash stops (%s)" % str(head_on))
	var snapped := await _dash(Vector2(300, 270), Vector2.RIGHT.rotated(deg_to_rad(8.0)))
	check(absf(snapped.y) < 1.0 and snapped.x > player.dash_distance - 6.0, "B1: an 8 degree dash snaps to straight right (%s)" % str(snapped))


# --- B2 ------------------------------------------------------------------------------------

func _test_b2_stick() -> void:
	await _open_room()
	var player: CharacterBody2D = scene.player
	var config := ConfigFile.new()
	M55UiKit.set_analog_movement(false)
	player._on_joystick_movement_changed(Vector2(0.3, 0.0))
	await physics(3)
	check(is_equal_approx(player.velocity.length(), player.speed), "B2: a 30%% push moves at full speed (%.1f of %.1f)" % [player.velocity.length(), player.speed])
	player._on_joystick_movement_changed(Vector2(0.1, 0.0))
	await physics(3)
	check(player.velocity.length() < 1.0, "B2: a 10% push (inside the dead zone) does not move")
	M55UiKit.set_analog_movement(true)
	player._on_joystick_movement_changed(Vector2(0.3, 0.0))
	await physics(3)
	check(absf(player.velocity.length() - player.speed * 0.3) < 1.0, "B2: Analog movement on: a 30% push moves at 30% speed")
	config.load(M55UiKit.settings_file())
	check(bool(config.get_value("controls", "analog_movement", false)), "B2: the toggle is saved in the settings file")
	M55UiKit.analog_movement = false
	M55UiKit.read_settings()
	check(M55UiKit.analog_movement, "B2: the saved toggle loads back")
	M55UiKit.set_analog_movement(false)
	player._on_joystick_movement_changed(Vector2.ZERO)
	check(not M55UiKit.analog_movement and not GameData.feedback().stick_dead_zone > 0.2, "B2: default off, dead zone 15%")
	# Settings screen has both new toggles, in EN and TH, and fits 960x540.
	for language in ["en", "th"]:
		Loc.set_language(language)
		ui.show_pause_menu()
		await frames(1)
		ui.show_settings()
		await frames(3)
		var numbers := ui.options.find_child("CombatNumbersToggle", true, false) as CheckButton
		var analog := ui.options.find_child("AnalogMovementToggle", true, false) as CheckButton
		check(numbers != null and analog != null and numbers.text == Loc.t("settings.combat_numbers") and analog.text == Loc.t("settings.analog_movement"), "[%s] Settings shows Combat numbers and Analog movement" % language)
		var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
		check(screen.encloses(ui.panel.get_global_rect()), "[%s] the settings panel fits the screen" % language)
		ui.force_close()
	Loc.set_language("en")


# --- B3 ------------------------------------------------------------------------------------

func _test_b3_freeze() -> void:
	await _open_room(Vector2(400, 270))
	var player: CharacterBody2D = scene.player
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.position = Vector2(440, 270)
	scene.add_child(enemy)
	enemy.move_speed = 0.0
	enemy.attack_damage = 0.0
	await physics(2)
	var sword: WeaponBase = player.basic_sword
	sword.enabled = true
	scene._on_leveled_up(1)
	await frames(1)
	check(paused and scene.is_frozen(), "B3: a level-up freezes the world (tree paused)")
	check(player.process_mode == Node.PROCESS_MODE_ALWAYS and player.freeze_invulnerable, "B3: the hero keeps running during the freeze")
	var attacks: int = sword._attack_count
	var enemy_hp: float = enemy.health.current_health
	var start := player.position
	player._on_joystick_movement_changed(Vector2(0.0, 1.0))
	await physics(12)
	check(player.position.y > start.y + 20.0, "B3: the hero moves during the freeze (%.1f px)" % (player.position.y - start.y))
	player._set_aim_direction(Vector2.LEFT)
	check(player.get_aim_direction().is_equal_approx(Vector2.LEFT), "B3: the hero can aim during the freeze")
	check(sword._attack_count == attacks and is_equal_approx(enemy.health.current_health, enemy_hp), "B3: weapons are silent during the freeze")
	var hp: float = player.health.current_health
	check(not player.take_damage(20.0) and is_equal_approx(player.health.current_health, hp), "B3: the hero takes no damage during the freeze")
	check(not ui.is_input_locked(), "B3: touch input is not blocked during the freeze")
	player._on_joystick_movement_changed(Vector2.ZERO)
	await wait(GameData.run_config().levelup_freeze_time + 0.2)
	check(not paused and not scene.is_frozen() and player.process_mode == Node.PROCESS_MODE_INHERIT and not player.freeze_invulnerable, "B3: after the freeze the world runs and the hero can be hit again")
	player.health._invincibility_remaining = 0.0
	check(player.take_damage(1.0), "B3: damage is taken again after the freeze")
	enemy.queue_free()


# --- B4 ------------------------------------------------------------------------------------

func _test_b4_numbers() -> void:
	await _open_room()
	var numbers: CombatNumbers = scene.combat_numbers
	numbers.clear()
	var a := Node2D.new()
	var b := Node2D.new()
	scene.add_child(a)
	scene.add_child(b)
	a.position = Vector2(300, 200)
	b.position = Vector2(600, 200)
	numbers.add_damage(a, 10.0)
	numbers.add_damage(a, 5.0)
	check(numbers.count() == 1 and is_equal_approx(float(numbers.numbers[0].amount), 15.0), "B4: two hits within 0.15 s merge into one number (15)")
	numbers.add_damage(b, 7.0)
	check(numbers.count() == 2, "B4: another enemy gets its own number")
	numbers.numbers[0].age = 0.2
	numbers.add_damage(a, 4.0)
	check(numbers.count() == 3, "B4: a hit after 0.15 s starts a new number")
	var rise_start: Vector2 = numbers.numbers[0].pos
	await wait(0.6)
	check(numbers.count() == 0, "B4: numbers fade out within 0.5 s")
	check(is_equal_approx(GameData.feedback().numbers_rise, 16.0) and is_equal_approx(GameData.feedback().numbers_time, 0.5), "B4: rise 16 px over 0.5 s")
	check(rise_start.y < a.position.y, "B4: the number sits above the enemy")
	var targets: Array[Node2D] = []
	for index in range(25):
		var target := Node2D.new()
		target.position = Vector2(100 + index * 30, 300)
		scene.add_child(target)
		targets.append(target)
		numbers.add_damage(target, 1.0)
	check(numbers.count() == 20, "B4: at most 20 numbers on screen (%d)" % numbers.count())
	numbers.clear()
	# A real hit on an enemy reports its damage.
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.position = Vector2(700, 400)
	scene.add_child(enemy)
	await physics(2)
	enemy.take_damage(9.0)
	check(numbers.count() == 1 and is_equal_approx(float(numbers.numbers[0].amount), 9.0) and int(numbers.numbers[0].id) == enemy.get_instance_id(), "B4: an enemy hit shows its damage")
	# Heal numbers: green, next to the HP bar, not over the play area.
	var health: HealthComponent = scene.player.health
	health.current_health = health.max_health * 0.5
	health.heal(12.0)
	await frames(1)
	var heal_label: Label = null
	for child in ui._fx_layer.get_children():
		if child is Label and child.name.begins_with("HealNumber"):
			heal_label = child
	var hp_rect := (ui.get_node("HPBar") as Control).get_global_rect()
	check(heal_label != null and heal_label.text == "+12", "B4: a heal shows +12")
	var label_rect := heal_label.get_global_rect() if heal_label != null else Rect2()
	var gold_plate := ui.get_node_or_null("GoldPlate") as Control
	var clear_of_gold := gold_plate == null or not label_rect.intersects(gold_plate.get_global_rect())
	check(heal_label != null and label_rect.end.x <= hp_rect.end.x + 2.0 and label_rect.position.x >= hp_rect.position.x and label_rect.end.y <= hp_rect.position.y + 4.0 and clear_of_gold, "B4: the heal number sits at the HP bar (just above its right end), clear of the GOLD plate (%s)" % str(label_rect))
	check(heal_label != null and heal_label.get_theme_color("font_color").g > heal_label.get_theme_color("font_color").r, "B4: the heal number is green")
	# The toggle turns both off.
	M55UiKit.set_combat_numbers(false)
	numbers.clear()
	enemy.health._invincibility_remaining = 0.0
	enemy.take_damage(3.0)
	var heals_before := 0
	for child in ui._fx_layer.get_children():
		if child.name.begins_with("HealNumber"):
			heals_before += 1
	health.heal(5.0)
	var heals_after := 0
	for child in ui._fx_layer.get_children():
		if child.name.begins_with("HealNumber"):
			heals_after += 1
	check(numbers.count() == 0 and heals_after == heals_before, "B4: Combat numbers off hides damage and heal numbers")
	var config := ConfigFile.new()
	config.load(M55UiKit.settings_file())
	check(not bool(config.get_value("visuals", "combat_numbers", true)), "B4: the toggle is saved")
	M55UiKit.set_combat_numbers(true)
	for target in targets:
		target.queue_free()
	a.queue_free()
	b.queue_free()
	enemy.queue_free()


# --- B5 ------------------------------------------------------------------------------------

func _test_b5_spawns() -> void:
	await _open_room()
	var safe := GameData.feedback().spawn_safe_radius
	check(is_equal_approx(safe, 160.0) and is_equal_approx(GameData.feedback().spawn_marker_time, 0.5), "B5: safe radius 160 px, marker 0.5 s")
	var layouts := GameData.layout_ids()
	var rng := RandomNumberGenerator.new()
	var worst := INF
	var rooms := 0
	for seed_value in range(500):
		rng.seed = seed_value
		var layout_id: String = layouts[seed_value % layouts.size()]
		scene.arena.apply_room(layout_id, "stone_ruins", seed_value % 3)
		var layout: RoomLayout = scene.arena.layout
		# The hero stands on a random walkable cell, often right next to a spawn point.
		var points: Array = scene.arena.spawn_points()
		var hero := Vector2.ZERO
		if seed_value % 2 == 0 and not points.is_empty():
			hero = (points[rng.randi_range(0, points.size() - 1)] as Vector2) + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20))
		else:
			var cell := Vector2i(rng.randi_range(0, RoomLayout.COLUMNS - 1), rng.randi_range(0, RoomLayout.ROWS - 1))
			while not layout.is_walkable(cell):
				cell = Vector2i(rng.randi_range(0, RoomLayout.COLUMNS - 1), rng.randi_range(0, RoomLayout.ROWS - 1))
			hero = RoomLayout.cell_center(cell)
		scene.player.position = hero
		for spawn_index in range(4):
			var point: Vector2 = scene.safe_spawn_point(seed_value + spawn_index)
			worst = minf(worst, point.distance_to(hero))
			if not layout.is_walkable(RoomLayout.world_to_cell(point)):
				worst = -1.0
		rooms += 1
	check(rooms == 500 and worst >= safe, "B5: 500 seeded rooms, 2000 spawns, none within 160 px of the hero and all on the floor (closest %.0f px)" % worst)
	# Markers: the enemy is not in the room (cannot act or deal damage) until it appears.
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	scene.player.position = Vector2(480, 270)
	var room: Dictionary = scene.get_current_room()
	room["type"] = "combat"
	room["enemy_count"] = 3
	room.erase("twist")
	scene._scheduled_enemies = 3
	scene._spawned_enemies = 0
	scene._living_enemies = 0
	scene._archetype_plan = ["", "", ""]
	scene.run_state = "combat"
	scene.clear_enemies()
	scene._spawn_room_enemy(room, true)
	await frames(1)
	var markers := get_nodes_in_group("spawn_markers")
	var waiting: Node2D = (markers[0] as SpawnMarker).enemy if not markers.is_empty() else null
	check(markers.size() == 1 and waiting != null and not waiting.is_inside_tree() and get_nodes_in_group("enemies").is_empty(), "B5: a spawn shows a ground marker first; the enemy is not in the room yet")
	check(scene._living_enemies == 1 and scene._spawned_enemies == 1, "B5: the waiting enemy counts as alive, so the room cannot clear early")
	var hp: float = scene.player.health.current_health
	# Stepped by hand in 0.1 s steps (headless frame timing is not reliable for this).
	var marker_node := markers[0] as SpawnMarker
	marker_node.set_process(false)
	for _step in range(3):
		marker_node._process(0.1)
	await frames(1)
	check(get_nodes_in_group("enemies").is_empty() and is_equal_approx(scene.player.health.current_health, hp), "B5: still inactive and harmless at 0.3 s")
	marker_node._process(0.1)
	await frames(1)
	var at_four := get_nodes_in_group("enemies").is_empty()
	marker_node._process(0.11)
	await frames(2)
	var live_markers := 0
	for node in get_nodes_in_group("spawn_markers"):
		live_markers += 0 if node.is_queued_for_deletion() else 1
	check(at_four and get_nodes_in_group("enemies").size() == 1 and live_markers == 0, "B5: the enemy appears exactly when the 0.5 s marker ends (not at 0.4 s)")
	var appeared := get_nodes_in_group("enemies")[0] as Node2D
	check(appeared.global_position.distance_to(scene.player.global_position) >= safe, "B5: it appears at least 160 px from the hero")
	# The hero walks onto a marker: the enemy is moved to a safe spot instead.
	scene._spawn_room_enemy(room, true)
	await frames(1)
	var marker := get_nodes_in_group("spawn_markers")[0] as SpawnMarker
	scene.player.position = marker.position + Vector2(10, 0)
	await wait(0.6)
	var moved := get_nodes_in_group("spawn_markers")
	check(not moved.is_empty() and (moved[0] as Node2D).position.distance_to(scene.player.position) >= safe, "B5: a marker the hero walks onto moves to a safe point")
	await wait(0.6)
	var far := true
	for enemy in get_nodes_in_group("enemies"):
		if enemy != appeared:
			far = far and (enemy as Node2D).global_position.distance_to(scene.player.global_position) >= safe
	check(get_nodes_in_group("enemies").size() == 2 and far, "B5: that enemy then appears away from the hero")
	# Leaving the room frees a waiting enemy with its marker (no ghost spawns).
	scene._spawn_room_enemy(room, true)
	await frames(1)
	var leftover: Node2D = (get_nodes_in_group("spawn_markers")[0] as SpawnMarker).enemy
	scene.clear_effects()
	await frames(2)
	check(not is_instance_valid(leftover), "B5: a marker cleared with the room frees its enemy")
	scene.clear_enemies()


# --- G -------------------------------------------------------------------------------------

func _test_g_divine() -> void:
	await _open_room()
	var card := Button.new()
	card.custom_minimum_size = Vector2(200, 220)
	ui.add_child(card)
	card.size = Vector2(200, 220)
	DivineFx.decorate_card(card)
	var rays := card.get_node("DivineRays") as DivineFx
	var edge := card.get_node("DivineEdge") as DivineFx
	check(rays != null and edge != null and rays.show_behind_parent and not edge.show_behind_parent, "G: a Divine card gets rays behind it and a gold edge on top")
	await wait(0.5)
	check(rays.sparkle_count() > 0 and DivineFx.moving(), "G: sparkles rise on the card")
	M55UiKit.set_reduce_motion(true)
	await frames(3)
	check(rays.sparkle_count() == 0 and not DivineFx.moving(), "G: Reduce motion: no moving rays or sparkles (static rays and edge stay)")
	M55UiKit.set_reduce_motion(false)
	M55UiKit.set_effects(false)
	check(DivineFx.burst(ui._fx_layer, Vector2(480, 270)) == null, "G: Combat effects off: no burst")
	await frames(3)
	check(rays.sparkle_count() == 0, "G: Combat effects off: no sparkles")
	M55UiKit.set_effects(true)
	var burst := DivineFx.burst(ui._fx_layer, Vector2(480, 270))
	check(burst != null and burst.layer == "burst", "G: a Divine reveal makes a gold-white burst")
	check("divine" in GameAudio.GENERATED, "G: the burst plays a short chime")
	card.queue_free()
	# In run: aura while a Divine weapon is held, sparkles on its attacks.
	state.add_weapon("bow", 6)
	scene.player.apply_run_stats()
	await frames(2)
	check(scene.player.has_divine_aura(), "G: holding a Divine weapon shows an aura on the hero")
	var aura: Variant = scene.player.get_node(DivineFx.Aura.NODE_NAME)
	GameData.feedback().divine_attack_sparkle = 1.0
	scene.player._on_divine_attack(Vector2.RIGHT)
	check(aura.sparkles() == 1, "G: a Divine weapon's attack leaves a sparkle")
	M55UiKit.set_reduce_motion(true)
	scene.player._on_divine_attack(Vector2.RIGHT)
	check(aura.sparkles() == 1, "G: Reduce motion: no attack sparkles")
	M55UiKit.set_reduce_motion(false)
	Tuning.load_from(Tuning.CSV_PATH)
	var bow_index := state.slots.size() - 1
	var bow: Dictionary = state.slots[bow_index]
	var rig_divine := false
	for weapon in scene.player.weapon_rig.equipped_weapons():
		rig_divine = rig_divine or bool(weapon.get_meta("divine", false))
	check(rig_divine and int(bow.rarity) == 6, "G: the Divine weapon node is marked for sparkles")
	state.slots.remove_at(bow_index)
	state.loadout_changed.emit()
	await frames(2)
	check(not scene.player.has_divine_aura(), "G: the aura leaves with the Divine weapon")
	# Item choice screen: the Divine card is decorated.
	state.set_reward_choices([{"type": "bow", "rarity": 6}, {"type": "staff", "rarity": 0}, {"type": "whip", "rarity": 1}], "elite")
	scene.run_state = "cleared"
	ui.show_weapon_reward()
	await frames(3)
	var divine_card := ui.options.find_child("ItemChoice_0", true, false)
	var plain_card := ui.options.find_child("ItemChoice_1", true, false)
	check(divine_card != null and divine_card.has_node("DivineRays") and plain_card != null and not plain_card.has_node("DivineRays"), "G: only the Divine card in a pick 1 of 3 gets the effects")
	state.discard_reward()
	ui.force_close()


# --- H2 / H4 -----------------------------------------------------------------------------

func _test_h2_hud() -> void:
	await _new_scene()
	var room_label := ui.get_node("RoomLabel") as Label
	var kills_plate := ui.get_node_or_null("KillsPlate") as Control
	var kills_label := ui.get_node("KillsLabel") as Label
	var timer_label := ui.get_node("TimerLabel") as Label
	for language in ["en", "th"]:
		Loc.set_language(language)
		var fits := true
		var widest := ""
		for room_type in ["combat", "elite", "challenge", "treasure", "shop", "rest", "event", "mini_boss", "final_boss"]:
			for number in [1, 10, 12]:
				var text := Loc.t("hud.room", {"n": number, "total": 12, "type": Loc.t(GameData.room_type(room_type).display_name).to_upper()})
				var font := room_label.get_theme_font("font")
				var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, room_label.get_theme_font_size("font_size")).x
				if width > room_label.size.x:
					fits = false
					widest = "%s (%.0f > %.0f)" % [text, width, room_label.size.x]
		check(fits, "[%s] H2: every room name fits its plate, no ellipsis %s" % [language, widest])
		var room_rect := room_label.get_global_rect()
		var kills_rect := kills_plate.get_global_rect() if kills_plate != null else kills_label.get_global_rect()
		check(room_rect.end.x < kills_rect.position.x and not room_rect.intersects(kills_label.get_global_rect()), "[%s] H2: the room text never touches the Kills panel" % language)
		var heart_rect: Rect2 = ui.hud_skin.heart.get_global_rect()
		var top_row: Array = [ui.gold_label.get_global_rect(), heart_rect, timer_label.get_global_rect()]
		var clear := true
		for i in range(top_row.size()):
			for j in range(i + 1, top_row.size()):
				clear = clear and not (top_row[i] as Rect2).intersects(top_row[j])
		check(clear and not ui.inventory_button.get_global_rect().intersects(kills_rect), "[%s] H2: gold, heart, timer, kills and WEAPONS do not overlap" % language)
	Loc.set_language("en")


func _test_h4_gitignore() -> void:
	var text := FileAccess.get_file_as_string("res://.gitignore")
	var ok := true
	for zip in ["Dungeon10_AstralBlinker_VFX_FINAL.zip", "Dungeon10_Batch10_HeroSelect_FINAL.zip", "Dungeon10_Batch11_Results_FINAL.zip"]:
		ok = ok and text.contains(zip)
	check(ok, "H4: the Astral Blinker, Batch 10 and Batch 11 ZIPs are in .gitignore")
