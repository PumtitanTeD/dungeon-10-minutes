extends SceneTree

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, description: String) -> void:
	checks += 1
	if value:
		print("PASS ", description)
	else:
		print("FAIL ", description)
		failures.append(description)


func _frames(count := 2) -> void:
	for index in range(count):
		await process_frame


func _run() -> void:
	# Returning player: language chosen and intro seen.
	Loc.set_language("en")
	MetaProgress.mark_intro_seen()
	change_scene_to_file("res://scenes/main/main.tscn")
	await _frames(3)
	var game := current_scene
	var ui: M3Interface = game.m3_interface
	var camera := game.get_node("ViewportCamera") as Camera2D
	check(camera.enabled and camera.position == Vector2(480, 270), "fixed 960x540 arena stays centered on wide screens")
	check(ui.mode == "character" and paused and ui.options.get_child_count() == GameData.HEROES.size(), "hero cards appear before gameplay")
	var warrior := ui.options.get_child(0) as Button
	var archer := ui.options.get_child(1) as Button
	check(warrior.has_meta("hero") and archer.has_meta("hero") and warrior.size.x > 180 and archer.size.x > 180, "Warrior and Archer have distinct large cards (four in a row since v0.8.2c)")
	var warrior_preview := warrior.find_child("HeroPreview", true, false) as TextureRect
	var archer_preview := archer.find_child("HeroPreview", true, false) as TextureRect
	check(warrior_preview != null and archer_preview != null and is_equal_approx(warrior_preview.size.x, warrior_preview.size.y) and is_equal_approx(archer_preview.size.x, archer_preview.size.y), "both character previews occupy centered square areas")
	check(warrior_preview.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and archer_preview.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and warrior_preview.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and archer_preview.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "preview scaling preserves source pixel aspect and nearest filtering")
	check(warrior.find_child("*", true, false) != null and ui._start_button.visible and ui.close_button.visible, "character art, Start Run and Back remain reachable")
	ui._choose_hero("archer")
	ui._start_selected_run()
	# v0.8: hero select -> mode select (Normal) -> run (empty stash skips the stash pick).
	ui._start_selected_run()
	check(game.selected_character == "archer" and game.progression.slots[0].type == "bow" and not paused, "Archer starts with the real Bow")
	game.auto_spawn = false
	game.clear_enemies()
	check(ui._pause_button.visible and ui.inventory_button.visible and game.dash_button.visible, "HUD retains Pause, Weapons and Dash")
	ui._pause_button.pressed.emit()
	check(paused and ui.mode == "pause" and not game.dash_button.visible and not ui.close_button.visible and ui._option_list.get_child_count() == 4, "Pause has four actions, no duplicate Close, and blocks gameplay")
	ui.show_settings()
	check(ui.mode == "settings" and ui._option_list.find_child("EffectsToggle", true, false) != null, "paused Settings contains a working effects toggle")
	var previous_opacity: float = M55UiKit.joystick_opacity
	var slider := ui._option_list.find_child("JoystickOpacity", true, false) as HSlider
	slider.value = 0.6 if not is_equal_approx(previous_opacity, 0.6) else 0.7
	check(is_equal_approx(game.get_node("UI/Overlay/MovementJoystick").modulate.a, M55UiKit.joystick_opacity), "saved opacity applies to the touch controls")
	M55UiKit.set_joystick_opacity(previous_opacity, [game.get_node("UI/Overlay/MovementJoystick"), game.get_node("UI/Overlay/AimJoystick")])
	ui._on_close_pressed()
	check(ui.mode == "pause" and paused, "Settings Back returns to paused menu")
	ui.show_help()
	var body := ui._option_list.find_child("HelpBody", true, false) as Label
	check(ui.mode == "help" and body != null and body.text.contains("Mini Boss"), "How to Play opens with real dungeon rules")
	var tabs := body.get_parent().get_parent().get_parent().get_child(0) as VBoxContainer
	(tabs.get_child(1) as Button).pressed.emit()
	check(body.text.contains("Left joystick") and body.text.contains("attack automatically"), "How to Play tabs switch to current controls")
	ui._on_close_pressed()
	ui._confirm_quit()
	check(ui.mode == "confirm_quit" and paused, "Quit Run requires confirmation")
	ui._on_close_pressed()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	ui._unhandled_key_input(escape)
	check(not paused and game.player._touch_vector == Vector2.ZERO, "Android Back from Pause resumes with unstuck controls")

	game.progression.award_exp(game.progression.exp_threshold())
	# v0.7: a level-up mid-room only shows the badge; picks come after the room is cleared.
	check(ui.mode == "" and not paused and ui._level_badge.visible, "Level Up during combat shows a badge and does not interrupt")
	ui.show_level_choices()
	var choices: Array[String] = game.progression.choices.duplicate()
	check(ui.mode == "level" and paused and ui.options.get_child_count() == 3 and choices[0] != choices[1] and choices[1] != choices[2], "Level Up presents three distinct passive cards")
	(ui.options.get_child(0) as Button).pressed.emit()
	check(game.progression.passive_count(choices[0]) == 1 and not paused, "one passive applies and combat resumes")

	var state: M3RunState = game.progression
	state.add_weapon("bow", 0)
	state.add_weapon("sword", 0)
	state.add_weapon("sword", 0)
	ui.show_inventory()
	var grid := ui.options.get_child(0).get_child(1) as GridContainer
	check(ui.mode == "inventory" and grid.get_child_count() == 6 and ui.options.find_child("WeaponDetail", true, false) != null, "Inventory shows six slots and real details")
	ui._set_main(1)
	check(state.slots[0].type == "bow", "Inventory changes the aimed main weapon")
	# v0.7: old duplicate fusion removed; the WEAPONS panel opens the recipe book instead.
	var book := ui.options.find_child("RecipeBookButton", true, false) as Button
	check(book != null and ui.options.find_child("FuseButton", true, false) == null, "Inventory offers the recipe book instead of duplicate fusion")
	ui.close_modal()

	state.gold = 500
	# v0.7: Shop and Treasure are rooms; simulate a cleared Shop room.
	state.complete_room({"type": "shop"})
	game.run_state = "cleared"
	ui.refresh()
	ui.show_shop()
	var first_offer: Dictionary = state.shop_offers[0]
	# v0.8.2b: every offer is a card with its own BUY button showing the price.
	var first_card := ui.options.find_child("ShopCard_%d" % int(first_offer.id), true, false)
	var buy := first_card.find_child("BuyButton", true, false) as Button if first_card != null else null
	check(ui.mode == "shop" and buy != null and buy.text.contains(str(first_offer.price)), "Shop list and details show the real offer price")
	var old_gold: int = state.gold
	buy.pressed.emit()
	check(state.gold == old_gold - int(first_offer.price) and first_offer.sold, "Shop purchase deducts Gold exactly once")
	ui.close_modal()
	var treasure_gold_before: int = state.gold
	var treasure_slots_before: int = state.slots.size()
	var treasure_room: int = game.current_room_index
	state.pending_interaction = "chest"
	ui.show_treasure()
	# v0.8.2: the chest offers pick 1 of 3 first; the first card is taken.
	check(ui.mode == "treasure_pick" and ui._card_nodes().size() == 3, "Treasure offers a pick 1 of 3")
	(ui._card_nodes()[0] as Button).pressed.emit()
	check(ui.mode == "treasure" and not ui.close_button.visible and ui._option_list.get_child_count() == 1, "Treasure popup has Continue only")
	check(state.treasure_claimed and state.gold == treasure_gold_before + state.treasure_gold + state.treasure_bonus and state.slots.size() == treasure_slots_before + 1, "Treasure grants one real reward")
	var treasure_gold_after: int = state.gold
	ui.show_treasure()
	ui._unhandled_key_input(escape)
	check(ui.mode == "treasure" and state.gold == treasure_gold_after, "duplicate claim and Android Back cannot duplicate or skip Treasure")
	(ui._option_list.get_child(0) as Button).pressed.emit()
	check(ui.mode == "" and not paused and game.current_room_index == treasure_room and game.run_state == "cleared", "Continue dismisses Treasure without skipping the room")
	while state.slots.size() < state.MAX_SLOTS:
		state.add_weapon("sword", 0)
	var next_weapon: Dictionary = {}
	for offer in state.shop_offers:
		if offer.kind == "weapon" and not offer.sold:
			next_weapon = offer
			break
	var gold_before_replace: int = state.gold
	state.pending_interaction = "shop"
	ui.show_shop(int(next_weapon.id))
	ui._buy(int(next_weapon.id))
	check(ui.mode == "replace" and state.gold == gold_before_replace and state.slots.size() == 6, "full inventory defers purchase until replacement")
	ui._replace(0)
	check(next_weapon.sold and state.gold == gold_before_replace - int(next_weapon.price) and ui.mode == "shop", "confirmed replacement buys once and returns to the Shop room")
	ui.close_modal()

	game._finish_run(true)
	check(game.result_panel.visible and game.result_title.text == "VICTORY" and ui._result_stats.text.contains("GOLD %d" % state.gold), "Victory shows actual run stats")
	check(ui._result_items.get_child_count() == state.slots.size() and not game.dash_button.visible, "Result shows actual weapons without active controls")
	game.reset_combat()
	check(game.run_state == "select" and not game.result_panel.visible, "Play Again returns to clean character selection")
	game.select_character("warrior")
	game.auto_spawn = false
	game.clear_enemies()
	game._finish_run(false)
	check(game.result_title.text == "DEFEATED" and ui._result_menu_button.visible, "Defeat has a return-to-menu path")
	game.quit_run_to_menu()
	await _frames(3)
	check(current_scene != null and current_scene.name == "MainMenu" and not paused, "Results return to Main Menu safely")
	print("M5.5-B runtime: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
