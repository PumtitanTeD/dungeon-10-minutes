extends SceneTree

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS ", label)
	else:
		print("FAIL ", label)
		failures.append(label)


func _frames(count: int = 2) -> void:
	for index in range(count):
		await process_frame


func _run() -> void:
	var configured: String = ProjectSettings.get_setting("application/run/main_scene")
	check(configured == "res://scenes/menu/main_menu.tscn", "app launch targets the main menu")
	# Returning player: language chosen and intro seen (first launch is covered by v07_localization_test).
	Loc.set_language("en")
	MetaProgress.mark_intro_seen()
	change_scene_to_file(configured)
	await _frames()
	var menu := current_scene
	check(menu != null and menu.name == "MainMenu" and menu.get_node("MenuButtons/PlayButton").visible, "main menu and buttons render")
	var background := menu.get_node("ApprovedBackground") as TextureRect
	check(background != null and background.get_index() == 0 and background.texture.get_size() == Vector2(1672, 941), "approved image fills menu behind controls")
	check(background.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED and background.mouse_filter == Control.MOUSE_FILTER_IGNORE, "background keeps aspect ratio and does not block touch")
	menu._show_settings()
	check(menu._page == "settings" and menu._panel.visible and menu._effects_toggle != null, "Settings opens with a real control")
	var old_effects: bool = PixelVFX.effects_enabled
	menu._effects_toggle.button_pressed = not old_effects
	check(PixelVFX.effects_enabled != old_effects, "Settings changes combat VFX immediately")
	menu._set_effects(old_effects)
	menu._load_settings()
	check(PixelVFX.effects_enabled == old_effects, "Settings value persists on reload")
	menu._show_menu()
	menu._show_help()
	check(menu._page == "help" and menu._panel.visible, "How to Play opens")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	menu._unhandled_key_input(escape)
	check(menu._page == "menu" and menu.get_node("MenuButtons/PlayButton").has_focus(), "Android Back / Escape returns to focused menu")
	menu._play()
	menu._play()
	await _frames(3)
	var game := current_scene
	check(game != null and game.name == "M3Main" and game.run_state == "select", "Play opens character select once")
	check(paused and game.m3_interface.mode == "character" and not game.player.gameplay_enabled, "character select blocks gameplay input")
	game.m3_interface._on_close_pressed()
	await _frames(3)
	check(current_scene != null and current_scene.name == "MainMenu" and not paused, "character Back returns to menu safely")
	current_scene._play()
	await _frames(3)
	game = current_scene
	game.m3_interface._choose_hero("archer")
	game.m3_interface._start_selected_run()
	# v0.8: hero select -> mode select (Normal) -> run (empty stash skips the stash pick).
	game.m3_interface._start_selected_run()
	check(game.selected_character == "archer" and game.run_state in ["spawning", "combat"] and game.player.gameplay_enabled, "Start Run enters Archer dungeon")
	check(not paused and not game.m3_interface.panel.visible, "run clears menu pause and overlay")
	game.m3_interface._unhandled_key_input(escape)
	check(paused and game.m3_interface.mode == "pause" and not game.dash_button.visible, "Back pause keeps touch controls inactive")
	game.m3_interface.close_modal()
	check(not paused and game.dash_button.visible, "Resume restores active controls")
	game.m3_interface.show_pause_menu()
	game.m3_interface._confirm_quit()
	check(paused and game.m3_interface.mode == "confirm_quit", "Quit Run asks for confirmation")
	game.quit_run_to_menu()
	await _frames(3)
	check(current_scene != null and current_scene.name == "MainMenu" and not paused, "confirmed quit returns safely to menu")
	print("M5.5-A runtime: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
