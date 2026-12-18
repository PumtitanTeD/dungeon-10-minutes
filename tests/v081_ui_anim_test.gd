extends SceneTree
## v0.8.1 UI animation and Batch 7 art: card stagger and pick, panel open/close, buttons, gold
## count-up and +N, HP trail and heal fill, EXP bar, room fade and number pop, pickup icon
## flight, boss intro slide, results line by line with the NEW RECORD stamp, hall tab slide,
## and the Reduce motion toggle in both Settings screens (EN and TH, inside the panel).

const TEST_SAVE := "user://v081_ui_anim_test_progress.cfg"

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
	await create_timer(seconds, true, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	Loc.set_language("en")
	MetaProgress.mark_intro_seen()
	M55UiKit.set_effects(true)
	M55UiKit.set_reduce_motion(false)
	Tuning.load_from(Tuning.CSV_PATH)
	_test_art()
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
	await _test_buttons()
	await _test_hud()
	await _test_cards()
	await _test_room_fade()
	await _test_pickup()
	await _test_boss_intro()
	await _test_results()
	await _test_settings_layout("en")
	await _test_settings_layout("th")
	Loc.set_language("en")
	await _test_interrupted_slide()
	await _test_menu()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_art() -> void:
	for kind in ["level_up", "room_clear_wave"]:
		var frames_res := load("res://assets/pixel/vfx/%s/%s_frames.tres" % [kind, kind]) as SpriteFrames
		var ok := frames_res != null and frames_res.get_frame_count("default") == 8
		if ok:
			for index in range(8):
				var texture := frames_res.get_frame_texture("default", index)
				ok = ok and texture != null and texture.get_size() == Vector2(256, 256)
		check(ok, "Batch 7 vfx/%s: 8 frames, 256x256" % kind)
	for banner in ["banner_room_clear", "banner_level_up", "banner_boss_defeated"]:
		var texture := load("res://assets/ui/banners/%s.png" % banner) as Texture2D
		check(texture != null and texture.get_size() == Vector2(480, 96), "Batch 7 ui/%s.png is 480x96" % banner)
	check(Loc.t("hud.boss_defeated_banner") != "hud.boss_defeated_banner" and Loc.t("settings.reduce_motion") != "settings.reduce_motion", "new texts are localized")


func _test_buttons() -> void:
	var button := ui.inventory_button
	button.button_down.emit()
	await wait(0.1)
	check(button.scale.x < 0.99 and button.scale.x >= 0.94, "a pressed button scales to 0.95 (%.2f)" % button.scale.x)
	button.button_up.emit()
	await wait(0.25)
	check(is_equal_approx(button.scale.x, 1.0), "released, it returns to 1")


func _test_hud() -> void:
	# HP: damage drops the bar at once, the trail drains after a short wait.
	var hp := ui.get_node("HPBar") as ProgressBar
	var trail := ui.find_child("HPTrail", true, false) as ProgressBar
	scene.player.health.take_damage(30.0)
	await frames(1)
	var after: float = scene.player.health.current_health
	check(trail != null and is_equal_approx(hp.value, after) and trail.value > after + 1.0, "HP damage: the bar drops at once, the trail stays")
	await wait(0.65)
	check(is_equal_approx(trail.value, after), "HP damage: the trail drains to the new value")
	await wait(0.4)
	scene.player.health.heal(20.0)
	await frames(1)
	var healed: float = scene.player.health.current_health
	# v0.8.2: with the Batch 9 HUD skin the heal shows the hp_heal art; otherwise flat green.
	var fill_box := trail.get_theme_stylebox("fill")
	var green := (fill_box is StyleBoxFlat and (fill_box as StyleBoxFlat).bg_color.g > (fill_box as StyleBoxFlat).bg_color.r) or (fill_box is SkinStyleBox and (fill_box as SkinStyleBox).texture == UiSkin.texture("hud_hp_heal"))
	check(is_equal_approx(trail.value, healed) and hp.value < healed and green, "HP heal: the gain shows green first")
	await wait(0.45)
	check(is_equal_approx(hp.value, healed), "HP heal: the bar fills up to the new value")
	# Gold counts up and +N floats up from the kill.
	var gold_before := state.gold
	state.earn_gold(40)
	await frames(1)
	check(not ui.gold_label.text.contains(str(state.gold)) or gold_before == state.gold, "gold counts up (not instant)")
	await wait(0.5)
	check(ui.gold_label.text.contains(str(state.gold)), "gold reaches the new value")
	var dummy := Node2D.new()
	scene.add_child(dummy)
	dummy.position = Vector2(500, 300)
	scene._on_enemy_defeated(dummy)
	await frames(1)
	check(ui._fx_layer.find_child("FloatText", true, false) != null, "a kill shows a floating +N gold")
	dummy.queue_free()
	# EXP bar fills smoothly.
	var exp_bar := ui.find_child("ExpBar", true, false) as ProgressBar
	state.award_exp(5)
	await wait(0.45)
	check(exp_bar != null and is_equal_approx(exp_bar.value, float(state.exp) / float(state.exp_threshold())), "the EXP bar fills to EXP / need")
	# v0.8.2: with the HUD skin the bar sits inside its frame; measure the frame.
	var frame := ui.get_node_or_null("ExpFrame") as Control
	var rect := frame.get_global_rect() if frame != null else exp_bar.get_global_rect()
	var label_rect := ui.exp_label.get_global_rect()
	check(rect.size.y >= 3.0 and not rect.intersects(ui._tier_label.get_global_rect()) and rect.position.y >= label_rect.position.y + 22.0 and absf(rect.position.x - label_rect.position.x) < 1.0, "the EXP bar sits under the EXP text without covering the tier line")


func _first_card() -> Control:
	var cards: Array = ui._card_nodes()
	return cards[0] if not cards.is_empty() else null


func _test_cards() -> void:
	state.prepare_card_choices(3, 2, true)
	ui.show_card_choices()
	await frames(2)
	var cards: Array = ui._card_nodes()
	check(cards.size() == 3, "three cards open")
	check(ui.panel.scale.x < 0.99 and ui.panel.modulate.a < 1.0, "the panel opens: scale from 0.92 and fade")
	await wait(0.09)
	var first := (cards[0] as Control).modulate.a
	var last := (cards[2] as Control).modulate.a
	check(first > last, "cards fade in one after another (%.2f > %.2f)" % [first, last])
	await wait(0.4)
	check(is_equal_approx(ui.panel.scale.x, 1.0) and is_equal_approx((cards[2] as Control).modulate.a, 1.0), "all cards and the panel are fully shown")
	var picks_before := state.card_picks
	var chosen_name := String((cards[0] as Control).name)
	ui._select_card(0)
	await frames(1)
	var ghost := ui._fx_layer.find_child("GhostSelectionPanel", true, false) as Control
	check(state.card_picks == picks_before - 1, "the pick applies at once")
	check(ghost != null, "the pick animation plays on a copy of the screen")
	if ghost != null:
		# v0.8.4 flake fix: one sample at 0.12 s could miss the pop on a slow frame; track the
		# peak scale over the pick animation instead.
		var chosen := ghost.find_child(chosen_name, true, false) as Control
		var found := chosen != null
		var peak := 0.0
		var started := Time.get_ticks_msec()
		while chosen != null and is_instance_valid(chosen) and Time.get_ticks_msec() - started < 400:
			peak = maxf(peak, chosen.scale.x)
			await process_frame
		check(found and peak > 1.02, "the chosen card scales up (peak %.3f)" % peak)
	await wait(0.4)
	check(ui._fx_layer.find_child("GhostSelectionPanel", true, false) == null, "the pick copy is gone after the animation")
	# Last pick closes the screen with the close animation.
	ui._select_card(0)
	await frames(1)
	check(not ui.panel.visible and not paused, "the screen closes after the last pick")
	await wait(0.4)
	ui.show_pause_menu()
	await wait(0.3)
	ui.close_modal()
	await frames(1)
	check(ui._fx_layer.find_child("GhostSelectionPanel", true, false) != null, "closing a panel plays the reverse animation")
	await wait(0.3)


func _test_room_fade() -> void:
	scene.debug_defeat_room_enemies()
	state.clear_card_choices()
	state.discard_reward()
	state.finish_interaction()
	state.pending_levels = 0
	state.choices.clear()
	if state.path_choices.is_empty():
		state.make_path_choices(scene.current_room_index + 1)
	state.choose_path(0)
	scene.on_path_chosen()
	ui.force_close()
	var room_before: int = scene.current_room_index
	scene._on_exit_entered()
	await frames(1)
	var fade := ui.find_child("RoomFade", true, false) as ColorRect
	check(fade != null and fade.visible and scene.run_state == "transition", "leaving a room fades to black")
	await wait(0.3)
	check(scene.current_room_index == room_before + 1 and scene.run_state in ["spawning", "combat", "cleared"], "the next room is built behind the black")
	var pop := ui.find_child("RoomNumberPop", true, false) as Label
	check(pop != null and pop.visible and pop.text == "ROOM %d" % (room_before + 2), "the room number pops in (%s)" % (pop.text if pop != null else ""))
	await wait(0.35)
	check(not fade.visible, "then fades back in")


func _test_pickup() -> void:
	state.add_weapon("bow", 1)
	await frames(1)
	check(ui._fx_layer.find_child("FlyingIcon", true, false) != null, "a new weapon icon flies to the WEAPONS button")
	await wait(0.7)
	check(ui._fx_layer.find_child("FlyingIcon", true, false) == null, "the icon arrives")


func _test_boss_intro() -> void:
	ui.show_boss_intro(RoomTheme.boss("stone_ruins", false))
	await frames(1)
	var banner := ui.find_child("BossIntro", true, false) as Control
	check(banner.visible and banner.offset_top < 118.0, "the boss intro banner slides in from the top")
	await wait(0.45)
	check(is_equal_approx(banner.offset_top, 118.0), "it settles in place")


func _test_results() -> void:
	scene.new_record = true
	scene._finish_run(true)
	await frames(2)
	check(ui._result_stats.visible_characters == 0 and ui._result_stats.text.contains("GOLD"), "results: stats start hidden (text is complete)")
	await wait(0.3)
	var partial := ui._result_stats.visible_characters
	check(partial > 0 or partial == -1, "results: stats appear line by line (%d chars)" % partial)
	await wait(1.2)
	check(ui._result_stats.visible_characters == -1, "results: all lines shown")
	check(ui._new_record_label.visible and is_equal_approx(ui._new_record_label.modulate.a, 1.0) and is_equal_approx(ui._new_record_label.scale.x, 1.0), "results: NEW RECORD! stamps in")
	scene.new_record = false


func _test_settings_layout(language: String) -> void:
	Loc.set_language(language)
	scene.reset_combat()
	await frames(2)
	scene.select_character("warrior")
	await frames(2)
	ui.show_pause_menu()
	ui.show_settings()
	await wait(0.35)
	var toggle := ui._option_list.find_child("ReduceMotionToggle", true, false) as CheckButton
	var effects := ui._option_list.find_child("EffectsToggle", true, false) as CheckButton
	var panel_rect := ui.panel.get_global_rect()
	check(toggle != null and effects != null, "[%s] pause Settings has Reduce motion next to Combat effects" % language)
	if toggle != null:
		var inside := panel_rect.grow(1.0).encloses(toggle.get_global_rect()) and panel_rect.grow(1.0).encloses(effects.get_global_rect())
		check(inside and not toggle.get_global_rect().intersects(effects.get_global_rect()), "[%s] both toggles fit inside the panel" % language)
		var font_size := toggle.get_theme_font_size("font_size")
		check(font_size >= M55UiKit.MIN_TEXT, "[%s] toggle text is at least 15 px" % language)
		toggle.button_pressed = true
		check(UiAnim.reduce_motion, "[%s] the toggle turns Reduce motion on" % language)
		toggle.button_pressed = false
	var last := ui._option_list.get_child(ui._option_list.get_child_count() - 1) as Control
	check(panel_rect.grow(1.0).encloses(last.get_global_rect()), "[%s] the Settings content stays inside the panel" % language)
	ui.force_close()
	await frames(1)


func _test_menu() -> void:
	scene.queue_free()
	await frames(2)
	paused = false
	var menu := (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames(2)
	menu._show_upgrades("upgrades")
	await frames(1)
	var panel := menu._panel as Control
	check(panel.scale.x < 0.99 or panel.modulate.a < 1.0, "a menu panel opens with the scale and fade")
	await wait(0.3)
	menu._show_upgrades("market")
	await frames(1)
	var pages := panel.find_child("HallPages", true, false) as Control
	check(pages != null and pages.modulate.a < 1.0, "switching hall tabs slides the content")
	# The slide starts after the build frames (UiAnim.after_build); a slow build frame can use
	# up a pure time wait, so wait for the frames first, then the slide time.
	await frames(3)
	await wait(0.3)
	check(is_equal_approx(pages.modulate.a, 1.0), "the tab content settles")
	menu._show_settings()
	await wait(0.3)
	var toggle := panel.find_child("ReduceMotionToggle", true, false) as Control
	var back := panel.find_child("BackButton", true, false) as Control
	check(toggle != null and panel.get_global_rect().grow(1.0).encloses(toggle.get_global_rect()) and panel.get_global_rect().grow(1.0).encloses(back.get_global_rect()), "menu Settings shows Reduce motion inside the panel")
	menu._show_menu()
	await frames(1)
	check(not panel.visible and menu.find_child("GhostPanel", true, false) != null or menu.get_children().any(func(child: Node) -> bool: return String(child.name).begins_with("Ghost")), "closing a menu panel plays the reverse animation")
	menu.queue_free()
	await frames(1)


## A second slide that starts while the first is still moving must not leave the content
## shifted: it ends at its container's layout place.
func _test_interrupted_slide() -> void:
	var holder := MarginContainer.new()
	holder.size = Vector2(400, 200)
	root.add_child(holder)
	var content := Control.new()
	holder.add_child(content)
	await frames(2)
	var layout_x := content.position.x
	UiAnim.slide_content(content, 1)
	await frames(4)
	var moving := not is_equal_approx(content.position.x, layout_x)
	UiAnim.slide_content(content, -1)
	await frames(3)
	await wait(GameData.run_config().tab_slide_time + 0.15)
	await frames(2)
	check(moving and is_equal_approx(content.position.x, layout_x) and is_equal_approx(content.modulate.a, 1.0), "an interrupted slide ends at the layout place (x %s, expected %s)" % [content.position.x, layout_x])
	check(not holder.clip_contents, "the slide stops clipping its parent when it ends")
	holder.queue_free()
	await frames()
