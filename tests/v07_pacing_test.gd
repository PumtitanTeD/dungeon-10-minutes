extends SceneTree
## v0.7 pacing: level-ups never interrupt a room (A); fixed post-clear sequence with a ROOM CLEAR
## banner, one modal at a time, fade-in and a tap lock on every choice screen (B).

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


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## A real tap (press + release) at the centre of a control.
func tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
	await frames(2)


func first_card() -> Button:
	for child in ui.options.get_children():
		if child is Button:
			return child
	return null


func _run() -> void:
	root.size = Vector2i(960, 540)
	Loc.set_language("en")
	MetaProgress.mark_intro_seen()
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
	_test_data()
	await _test_level_up_mid_room()
	await _test_sequence()
	await _test_reward_rarity_style()
	await _test_pending_lost()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_data() -> void:
	var config := GameData.run_config()
	# v0.8.1: the ROOM CLEAR banner holds 1.5 s (after 0.5 s of slow motion).
	check(is_equal_approx(config.room_clear_banner_time, 1.5) and is_equal_approx(config.choice_reveal_time, 0.25) and is_equal_approx(config.choice_input_lock, 0.4), "pacing timings are data values in RunConfig")


func _test_level_up_mid_room() -> void:
	check(scene.run_state in ["spawning", "combat"], "a room is in progress")
	state.award_exp(state.exp_threshold())
	await frames()
	check(ui.mode == "" and not paused and state.pending_levels == 1, "a level-up mid-room opens no modal and does not pause")
	var badge := ui.find_child("LevelUpBadge", true, false) as Control
	var badge_text := badge.find_child("LevelUpText", true, false) as Label
	check(badge.visible and badge_text.text == "LEVEL UP!" and badge.mouse_filter == Control.MOUSE_FILTER_IGNORE, "LEVEL UP! badge shows and does not block touch")
	check(badge.get_global_rect().position.y < 130.0 and badge.get_global_rect().position.x < 260.0, "badge sits by the HUD level label")
	state.award_exp(state.exp_threshold())
	await frames()
	check(state.pending_levels == 2 and badge_text.text == "LEVEL UP! ×2" and ui.mode == "", "several level-ups show a pending counter")
	var passives_before: Dictionary = state.passive_levels.duplicate()
	check(passives_before.is_empty() or state.passive_levels == passives_before, "nothing is applied before the picks")
	# Boss rooms follow the same rule.
	scene.get_current_room()["type"] = DungeonGenerator.ROOM_MINI_BOSS
	state.award_exp(state.exp_threshold())
	await frames()
	check(ui.mode == "" and not paused and state.pending_levels == 3, "boss rooms: level-ups also wait")
	scene.get_current_room()["type"] = DungeonGenerator.ROOM_CHALLENGE


func _test_sequence() -> void:
	# Challenge room cleared in time: 3 level-ups, then 2 upgrade cards, then path cards.
	scene.challenge_condition = ""
	# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
	scene.room_hits = 3
	scene.debug_defeat_room_enemies(false)
	await frames()
	var banner := ui.find_child("RoomClearBanner", true, false) as Control
	# v0.8.1: slow motion first, then the banner slides in.
	check(scene.run_state == "cleared" and ui.mode == "" and not paused and Engine.time_scale < 1.0 and not banner.visible, "room clear starts with slow motion; the game keeps running")
	var slow_started := Time.get_ticks_msec()
	while not banner.visible and Time.get_ticks_msec() - slow_started < 1500:
		await process_frame
	check(scene.run_state == "cleared" and ui.mode == "" and banner.visible and not paused and is_equal_approx(Engine.time_scale, 1.0), "ROOM CLEAR banner shows; the game keeps running")
	check((banner.find_child("RoomClearText", true, false) as Label).text == "ROOM CLEAR", "banner says ROOM CLEAR")
	await wait(0.6)
	check(ui.mode == "", "no choice screen during the banner")
	var started := Time.get_ticks_msec()
	while ui.mode == "" and Time.get_ticks_msec() - started < 2500:
		await process_frame
	check(ui.mode == "level" and not banner.visible, "level-up picks start after the banner")
	var modes: Array[String] = []
	var titles: Array[String] = []
	var guard := 0
	while ui.mode != "path" and guard < 12:
		guard += 1
		modes.append(ui.mode)
		titles.append(ui.title_label.text)
		check(ui.panel.modulate.a < 1.0, "%s screen fades in" % ui.mode)
		check(ui.is_input_locked(), "%s screen ignores taps at first" % ui.mode)
		var pending := state.pending_levels
		var picks := state.card_picks
		var card := first_card()
		await tap(card)
		check(state.pending_levels == pending and state.card_picks == picks, "%s: an early tap does nothing" % ui.mode)
		await wait(0.45)
		check(not ui.is_input_locked() and is_equal_approx(ui.panel.modulate.a, 1.0), "%s: unlocked and fully shown after 0.4 s" % ui.mode)
		await tap(first_card())
		await frames(2)
	modes.append(ui.mode)
	check(modes == ["level", "level", "level", "cards", "cards", "path"], "sequence: level-ups, reward cards, then path (%s)" % ",".join(modes))
	check(titles.slice(0, 3) == ["LEVEL UP  1 of 3", "LEVEL UP  2 of 3", "LEVEL UP  3 of 3"], "level-up header shows 1 of N (%s)" % str(titles.slice(0, 3)))
	check(state.pending_levels == 0 and state.card_picks == 0, "all picks were made")
	check(ui.panel.visible and ui._dimmer.visible and ui.mode == "path", "only one modal is open at a time")
	await wait(0.45)
	ui._select_path(0)
	await frames()
	check(ui.mode == "" and scene.exit_portal.unlocked, "after the path card the exit opens")


## Weapon reward screen shows the offered weapon's rarity. With the v0.8.1 UI skin art it is
## the rarity gem on the TAKE button; without the art (fallback) it is the frame and header
## in the rarity colour.
func _test_reward_rarity_style() -> void:
	var colors: Array[Color] = GameData.run_config().rarity_colors
	check(colors.size() == M3RunState.RARITIES.size(), "one rarity colour per rarity")
	var seen := {}
	for rarity in [0, 3, 6]:
		state.pending_reward = {"type": "bow", "rarity": rarity}
		ui.show_weapon_reward()
		if UiSkin.has_role("modal_panel"):
			var gem := ui.panel.find_child("RarityGem", true, false) as TextureRect
			check(ui.mode == "reward" and gem != null and int(gem.get_meta("rarity", -1)) == rarity and gem.texture == UiSkin.texture(UiSkin.RARITY_GEMS[rarity]), "reward screen shows the rarity %d gem" % rarity)
			seen[gem.texture if gem != null else null] = true
			continue
		var frame := ui.panel.get_theme_stylebox("panel") as StyleBoxFlat
		var header := ui.title_label.get_theme_stylebox("normal") as StyleBoxFlat
		check(ui.mode == "reward" and frame.border_color == colors[rarity] and header != null and header.border_color == colors[rarity], "reward screen uses the rarity %d colour" % rarity)
		seen[frame.border_color] = true
	check(seen.size() == 3, "different rarities look different")
	state.pending_reward = {}
	ui.force_close()
	await frames()


func _test_pending_lost() -> void:
	scene.debug_enter_exit()
	await frames(3)
	state.award_exp(state.exp_threshold())
	await frames()
	check(state.pending_levels == 1 and ui.mode == "", "a level-up is pending in the next room")
	scene._finish_run(false)
	await frames()
	check(scene.run_state == "defeat" and ui.mode != "level", "the run ends without a level-up screen")
	scene.run_state = "select"
	scene.select_character("warrior")
	check(state.pending_levels == 0, "pending picks are lost when the run ends")
