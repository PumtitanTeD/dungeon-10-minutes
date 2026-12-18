extends SceneTree
## Layout at 960x540 in English and Thai: card content stays inside its card, and every modal
## (hero select, path cards, level-up, shop, rest, event, results) stays inside its panel and the
## screen. Scroll lists may overflow vertically only inside their scroll area.

const TOLERANCE := 1.0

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


func frames(count := 3) -> void:
	for _i in range(count):
		await process_frame


func _screen() -> Rect2:
	return root.get_visible_rect()


func _inside(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(TOLERANCE).encloses(inner)


func _inside_x(outer: Rect2, inner: Rect2) -> bool:
	return inner.position.x >= outer.position.x - TOLERANCE and inner.end.x <= outer.end.x + TOLERANCE


## Visible descendants of `node` that leave `bounds`. Inside a ScrollContainer only the
## horizontal extent is checked unless `strict_scroll` (cards must be fully visible).
func _escapes(node: Node, bounds: Rect2, strict_scroll: bool, out: Array, scroll_bounds := Rect2()) -> void:
	for child in node.get_children():
		if not (child is Control) or not (child as Control).is_visible_in_tree():
			continue
		var control := child as Control
		if control.name.begins_with("_v_scroll") or control is ScrollBar:
			continue
		# v0.8.1 skin ornaments sit outside the modal on purpose (checked in v082_ui_skin_test:
		# on screen, never overlapping the modal).
		if control.name == "SkinOrnaments":
			continue
		var rect := control.get_global_rect()
		var limit := bounds
		if scroll_bounds.has_area():
			limit = scroll_bounds
		if rect.has_area():
			var ok := _inside(limit, rect) if (strict_scroll or not scroll_bounds.has_area()) else _inside_x(limit, rect)
			if not ok:
				out.append("%s %s outside %s" % [control.name, rect, limit])
		var next_scroll := scroll_bounds
		if control is ScrollContainer:
			next_scroll = rect
		_escapes(control, bounds, strict_scroll, out, next_scroll)


func _check_modal(where: String, strict_scroll: bool) -> void:
	# Choice screens slide in; measure after the reveal has finished.
	await create_timer(GameData.run_config().choice_reveal_time + 0.1).timeout
	await frames()
	var problems := []
	check(_inside(_screen(), ui.panel.get_global_rect()), "%s: panel fits the screen %s" % [where, ui.panel.get_global_rect()])
	_escapes(ui.panel, ui.panel.get_global_rect(), strict_scroll, problems)
	check(problems.is_empty(), "%s: everything stays inside the panel %s" % [where, str(problems.slice(0, 4))])


## Cards (Buttons with a content box): content inside the card, card inside the screen.
func _check_cards(where: String, prefix: String) -> void:
	var cards := []
	for child in ui.options.get_children():
		if child is Button and String(child.name).begins_with(prefix):
			cards.append(child)
	check(not cards.is_empty(), "%s: cards found" % where)
	for card in cards:
		var problems := []
		var rect: Rect2 = card.get_global_rect()
		_escapes(card, rect, true, problems)
		check(problems.is_empty(), "%s: %s content stays inside the card %s" % [where, card.name, str(problems.slice(0, 4))])
		check(_inside(_screen(), rect), "%s: %s fits the screen %s" % [where, card.name, rect])


func _run() -> void:
	# Headless windows default to another shape; use the reference 960x540 (phones only get wider).
	root.size = Vector2i(960, 540)
	await frames(2)
	MetaProgress.set_coins_for_test(0)
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _check_language(language)
	Loc.set_language("en")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _check_language(language: String) -> void:
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	ui = scene.m3_interface
	state = scene.progression
	check(_screen().size == Vector2(960, 540), "[%s] screen is 960x540 (got %s)" % [language, _screen().size])

	# Hero select (Vine Warden locked: longest card).
	scene.run_state = "select"
	ui.show_character_select()
	await _check_modal("[%s] hero select" % language, true)
	await _check_cards("[%s] hero select" % language, "HeroCard_")
	var footer_ok := _inside(ui.panel.get_global_rect(), ui._start_button.get_global_rect()) and _inside(_screen(), ui._start_button.get_global_rect())
	check(footer_ok, "[%s] hero select: START RUN fits" % language)
	for card in ui.options.get_children():
		for label_name in ["HeroName", "HeroRole", "HeroStats", "HeroTrait", "HeroStory"]:
			var label := card.find_child(label_name, true, false) as Label
			if label != null:
				var size: int = label.get_theme_font_size("font_size")
				check(size >= M55UiKit.MIN_TEXT, "[%s] %s %s is %d px" % [language, card.name, label_name, size])
	scene.select_character("warrior")
	scene.clear_enemies()

	# Path cards: longest reward texts and a mystery card.
	scene.run_state = "cleared"
	scene.last_room_result = {"type": "challenge", "gold": 50, "coins": 15, "success": true, "upgrade": "sword"}
	state.path_choices = [
		{"type": "challenge", "skulls": 3, "reward_kind": "choose_upgrades"},
		{"type": "combat", "skulls": 1, "reward_kind": "upgrade", "weapon_type": "whip"},
		{"type": "mini_boss", "skulls": 3, "reward_kind": "boss_weapon", "mystery": true},
	]
	state.chosen_path = {}
	ui.show_path_choices()
	await _check_modal("[%s] path cards" % language, true)
	await _check_cards("[%s] path cards" % language, "PathCard_")
	ui.force_close()

	# Level-up: the three longest passive descriptions.
	state.choices = ["regen", "critical_chance", "move_speed"]
	state.pending_levels = 3
	ui.show_level_choices()
	await _check_modal("[%s] level-up" % language, true)
	await _check_cards("[%s] level-up" % language, "")
	state.pending_levels = 0
	ui.force_close()

	# Weapon upgrade cards (blue): large weapon icon and WEAPON UPGRADE label.
	state.slots.clear()
	for weapon_type in ["sword", "bow", "whip"]:
		state.add_weapon(weapon_type, 1)
	state.prepare_card_choices(3, 1, false)
	ui.show_card_choices()
	await _check_modal("[%s] upgrade cards" % language, true)
	await _check_cards("[%s] upgrade cards" % language, "Card_")
	state.clear_card_choices()
	ui.force_close()

	# Shop, rest and the three events.
	state.pending_interaction = "shop"
	state.reroll_shop()
	ui.show_shop()
	await _check_modal("[%s] shop" % language, false)
	ui.force_close()
	state.pending_interaction = "rest"
	ui.show_rest()
	await _check_modal("[%s] rest" % language, false)
	ui.force_close()
	for event_id in GameData.EVENT_IDS:
		state.event_id = event_id
		state.pending_interaction = "event"
		ui.show_event()
		await _check_modal("[%s] event %s" % [language, event_id], false)
		ui.force_close()

	# Results with six weapons (two fused names).
	state.slots.clear()
	for weapon_type in ["sword", "bow", "staff", "whip"]:
		state.add_weapon(weapon_type, 3)
	state.slots.append({"id": 900, "type": "arcane_barrage", "rarity": 4, "fused": true})
	state.slots.append({"id": 901, "type": "vinelash_bow", "rarity": 5, "fused": true})
	scene._finish_run(true)
	await frames()
	var result_rect := ui.result_panel.get_global_rect()
	check(_inside(_screen(), result_rect), "[%s] results: panel fits the screen %s" % [language, result_rect])
	var problems := []
	_escapes(ui.result_panel, result_rect, true, problems)
	check(problems.is_empty(), "[%s] results: everything stays inside the panel %s" % [language, str(problems.slice(0, 4))])
	scene.queue_free()
	await frames(1)
