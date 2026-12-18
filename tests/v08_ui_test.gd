extends SceneTree
## v0.8 UI and feel: Batch 6 art, dash and hit effects respecting the Combat effects setting,
## and layout at 960x540 in EN and TH (hall tabs, records, mode select, stash pick,
## extraction, results, Endless HUD): content stays inside its panel, text >= 15 px.

const TEST_SAVE := "user://v08_ui_test_progress.cfg"
const TOLERANCE := 1.0
const ICONS := ["mode_normal", "mode_hardcore", "mode_endless", "trophy", "medal_gold", "medal_silver", "medal_bronze", "timer", "floor_counter", "tab_upgrades", "tab_heroes", "tab_items", "tab_market", "stash", "extract", "sell"]

var failures: Array[String] = []
var checks := 0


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


func physics(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	Loc.set_language("en")
	await frames(2)
	_test_art()
	await _test_feel(true)
	await _test_feel(false)
	M55UiKit.set_effects(true)
	_fill_progress()
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _test_menu_layout(language)
		await _test_game_layout(language)
	Loc.set_language("en")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_art() -> void:
	var icons_ok := []
	for icon_name in ICONS:
		# v0.8.5 Batch 14 card icons show in game now; these old files stay as the fallback.
		var texture := load("res://assets/ui/icons/%s.png" % icon_name) as Texture2D
		if texture == null or texture.get_size() != Vector2(64, 64) or not FileAccess.file_exists("res://assets/ui/icons/%s.png" % icon_name):
			icons_ok.append(icon_name)
	check(icons_ok.is_empty(), "16 Batch 6 icons load at 64x64 from assets/ui/icons %s" % str(icons_ok))
	for entry in [["dash_dust", 6], ["player_hit", 4]]:
		var frames_resource: SpriteFrames = CombatFeel.FRAMES[entry[0]]
		var count := frames_resource.get_frame_count("default")
		var size := frames_resource.get_frame_texture("default", 0).get_size()
		check(count == entry[1] and size == Vector2(128, 128) and not frames_resource.get_animation_loop("default"), "vfx/%s: %d frames at 128x128, plays once" % [entry[0], count])
	check(is_equal_approx(CombatFeel.VFX_SCALE * 128.0, 64.0), "VFX art is shown at half size (art at most 2x on screen)")


func _test_feel(effects: bool) -> void:
	# The scene reads the saved setting, so save it like the Settings toggle does.
	M55UiKit.set_effects(effects)
	var tag := "effects on" if effects else "effects off"
	var config := GameData.run_config()
	check(is_equal_approx(config.hit_flash_time, 0.08) and is_equal_approx(config.hit_shake_pixels, 3.0) and is_equal_approx(config.hit_shake_time, 0.12) and config.dash_afterimages == 3 and is_equal_approx(config.dash_afterimage_time, 0.15), "feel tuning in RunConfig: flash 0.08 s, shake 3 px / 0.12 s, 3 after-images of 0.15 s")
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	# v0.8.4: new layouts changed the seeded room 1; the dash needs the open room.
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	var player: CharacterBody2D = scene.player
	var spawned := {"DashDust": 0, "DashAfterimage": 0}
	var counter := func(node: Node) -> void:
		if node.is_in_group(CombatFeel.AFTERIMAGE_GROUP):
			spawned["DashAfterimage"] += 1
		elif node is AnimatedSprite2D and (node as AnimatedSprite2D).sprite_frames == CombatFeel.FRAMES["dash_dust"]:
			spawned["DashDust"] += 1
	node_added.connect(counter)
	player.position = Vector2(300, 270)
	check(player.request_dash(Vector2.RIGHT), "[%s] dash starts" % tag)
	await physics(20)
	node_added.disconnect(counter)
	if effects:
		check(spawned.DashDust == 1, "[%s] dash_dust plays at the start point" % tag)
		check(spawned.DashAfterimage == 3, "[%s] 3 after-images along the dash path (%d)" % [tag, spawned.DashAfterimage])
	else:
		check(spawned.DashDust == 0 and spawned.DashAfterimage == 0, "[%s] no dust and no after-images" % tag)
	await create_timer(0.3).timeout
	check(get_nodes_in_group(CombatFeel.AFTERIMAGE_GROUP).is_empty(), "[%s] after-images fade out" % tag)
	player.health.post_hit_invincibility = 0.0
	scene.camera.offset = Vector2.ZERO
	player.take_damage(5.0)
	await frames(2)
	var material := player.pixel_animator.material as ShaderMaterial
	check(player.is_flashing() and material != null and is_equal_approx(float(material.get_shader_parameter("flash")), 1.0), "[%s] the hit flash is always shown" % tag)
	var hit := player.get_node_or_null(CombatFeel.HIT_NODE)
	var vignette: TextureRect = scene.m3_interface._vignette
	if effects:
		check(hit != null and hit is AnimatedSprite2D, "[%s] player_hit plays on the hero" % tag)
		check(vignette.visible and vignette.modulate.a > 0.0, "[%s] red edge vignette shows" % tag)
		check(scene.camera.offset.length() > 0.0 and scene.camera.offset.length() <= config.hit_shake_pixels + 0.01, "[%s] small screen shake (%.2f px)" % [tag, scene.camera.offset.length()])
	else:
		check(hit == null, "[%s] no player_hit burst" % tag)
		check(not vignette.visible, "[%s] no vignette" % tag)
		check(scene.camera.offset == Vector2.ZERO, "[%s] no screen shake" % tag)
	await create_timer(0.4).timeout
	check(not player.is_flashing() and is_equal_approx(float(material.get_shader_parameter("flash")), 0.0) and scene.camera.offset == Vector2.ZERO and not vignette.visible, "[%s] flash, shake and vignette end" % tag)
	scene.queue_free()
	await frames(1)


## Coins, a full stash and results in every mode, so the longest content is on screen.
func _fill_progress() -> void:
	MetaProgress.set_coins_for_test(12345)
	while not MetaProgress.stash_full():
		var index := MetaProgress.stash().size()
		if index % 5 == 4:
			MetaProgress.stash_add(["arcane_barrage", "vinelash_bow", "thunder_lash"][index % 3], index % 7, true)
		else:
			MetaProgress.stash_add(["sword", "bow", "staff", "whip"][index % 4], index % 7)
	for index in range(6):
		MetaProgress.record_run(0, true, 600.0 + index * 37.0, {"mode": "normal", "hero": GameData.hero_ids()[index % 3], "floor": 12})
		MetaProgress.record_run(0, true, 3599.0 - index, {"mode": "hardcore", "hero": "vine_warden", "floor": 12})
		MetaProgress.record_run(0, false, 3599.0, {"mode": "endless", "hero": "vine_warden", "floor": 120 + index, "tier": 11})


func _screen() -> Rect2:
	return root.get_visible_rect()


func _inside(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(TOLERANCE).encloses(inner)


## Visible descendants leaving `bounds`. Inside a ScrollContainer only the horizontal extent counts.
func _escapes(node: Node, bounds: Rect2, out: Array, scroll_bounds := Rect2()) -> void:
	for child in node.get_children():
		if not (child is Control) or not (child as Control).is_visible_in_tree():
			continue
		var control := child as Control
		if control is ScrollBar:
			continue
		var rect := control.get_global_rect()
		if rect.has_area():
			var ok := _inside(bounds, rect)
			if scroll_bounds.has_area():
				ok = rect.position.x >= scroll_bounds.position.x - TOLERANCE and rect.end.x <= scroll_bounds.end.x + TOLERANCE
			if not ok:
				out.append("%s %s" % [control.name, rect])
		_escapes(control, bounds, out, rect if control is ScrollContainer else scroll_bounds)


func _small_text(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is CanvasItem and not (child as CanvasItem).is_visible_in_tree():
			continue
		var size := 99
		if child is Label or child is Button:
			if (child is Label and (child as Label).text != "") or (child is Button and (child as Button).text != ""):
				size = (child as Control).get_theme_font_size("font_size")
		elif child is RichTextLabel and (child as RichTextLabel).text != "":
			size = (child as Control).get_theme_font_size("normal_font_size")
		if size < M55UiKit.MIN_TEXT:
			out.append("%s %dpx" % [child.name, size])
		_small_text(child, out)


func _check_panel(where: String, panel: Control) -> void:
	# v0.8.1: measure the settled screen (panel open and tab/mode slides take up to 0.35 s).
	# Animations start after the build frames (UiAnim.after_build), so wait for those first.
	await frames(3)
	await create_timer(0.4, true, false, true).timeout
	await frames()
	var rect := panel.get_global_rect()
	check(_inside(_screen(), rect), "%s: panel fits 960x540 %s" % [where, rect])
	var problems := []
	_escapes(panel, rect, problems)
	check(problems.is_empty(), "%s: content stays inside the panel %s" % [where, str(problems.slice(0, 4))])
	var small := []
	_small_text(panel, small)
	check(small.is_empty(), "%s: text is at least 15 px %s" % [where, str(small.slice(0, 4))])


func _test_menu_layout(language: String) -> void:
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames()
	var buttons := menu.get_node("MenuButtons") as Control
	var last := buttons.get_child(buttons.get_child_count() - 1) as Control
	check(_inside(_screen(), last.get_global_rect()), "[%s] main menu buttons fit with Records added" % language)
	for tab in ["upgrades", "heroes", "items", "market"]:
		menu._show_upgrades(tab)
		var where := "[%s] hall %s" % [language, tab]
		await _check_panel(where, menu._panel)
		var coins := menu.find_child("CoinsLabel", true, false) as RichTextLabel
		check(coins != null and coins.is_visible_in_tree() and coins.get_parsed_text().contains(str(MetaProgress.coins())) and coins.size.x > 60 and _inside(menu._panel.get_global_rect(), coins.get_global_rect()), "%s: coin total visible %s %s" % [where, coins.get_global_rect() if coins else Rect2(), coins.get_parsed_text() if coins else ""])
		var tabs := menu.find_child("HallTabs", true, false)
		var icons_ok := tabs != null and tabs.get_child_count() == 4
		for entry in menu.HALL_TABS:
			var tab_button := tabs.find_child("Tab_" + entry[0], false, false) as Button
			# v0.8.5: the Batch 13 tab icons replace the Batch 6 ones (Batch 6 without the art).
			var tab_icon: Texture2D = UiSkin.texture("hall_icon_" + entry[0]) if UiSkin.has_role("hall_icon_" + entry[0]) else UiIcons.texture(entry[1])
			icons_ok = icons_ok and tab_button != null and tab_button.icon == tab_icon
		check(icons_ok, "%s: 4 tabs with their icons" % where)
		for page_name in ["Page_upgrades", "Page_heroes", "Page_items", "Page_market"]:
			var page := menu.find_child(page_name, true, false) as Control
			check(page != null and page.visible == (page_name == "Page_" + tab), "%s: only the %s page is shown (%s)" % [where, tab, page_name])
	check(menu.find_child("SkinButton", true, false) != null and menu.find_child("Hero_vine_warden", true, false) != null, "[%s] Heroes tab: hero unlocks and the colour skin buttons (v0.8.5)" % language)
	check(menu.find_child("MarketLocked", true, false) != null and (menu.find_child("MarketLocked", true, false) as Label).text == Loc.t("hall.market_locked"), "[%s] Market tab is locked with the v0.9 text" % language)
	menu._show_upgrades("items")
	await frames()
	(menu.find_child("SellButton", true, false) as Button).pressed.emit()
	await frames()
	await _check_panel("[%s] sell confirmation" % language, menu.find_child("SellBox", true, false))
	menu._close_sell_confirm()
	menu._show_menu()
	menu._show_records()
	await _check_panel("[%s] records" % language, menu._panel)
	menu.queue_free()
	await frames(1)


func _test_game_layout(language: String) -> void:
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	scene.run_state = "select"
	ui.show_character_select()
	ui._start_selected_run()
	await create_timer(0.1).timeout
	await _check_panel("[%s] mode select" % language, ui.panel)
	check(_inside(ui.panel.get_global_rect(), ui._start_button.get_global_rect()), "[%s] mode select: NEXT fits" % language)
	ui._start_selected_run()
	await _check_panel("[%s] stash pick (20 items)" % language, ui.panel)
	ui._on_close_pressed()
	ui._on_close_pressed()
	scene.select_character("vine_warden" if MetaProgress.is_hero_unlocked("vine_warden") else "warrior", "endless")
	scene.clear_enemies()
	scene.current_room_index = 23
	state.bosses_beaten = 2
	ui.refresh()
	scene._update_run_hud()
	await frames()
	var hud_problems := []
	for control in [ui._mode_icon, ui._tier_label, scene.room_label]:
		if not _inside(_screen(), control.get_global_rect()):
			hud_problems.append(control.name)
	check(hud_problems.is_empty() and ui._tier_label.visible and ui._mode_icon.visible, "[%s] Endless HUD: mode icon, tier and floor fit %s" % [language, str(hud_problems)])
	var portrait_rect: Rect2 = ui._portrait.get_global_rect()
	var exp_rect: Rect2 = ui.exp_label.get_global_rect()
	print("HUD rects: icon ", ui._mode_icon.get_global_rect(), " tier ", ui._tier_label.get_global_rect(), " exp ", exp_rect, " badge ", ui._level_badge.get_global_rect(), " portrait ", portrait_rect)
	check(not ui._mode_icon.get_global_rect().intersects(portrait_rect) and not ui._tier_label.get_global_rect().intersects(exp_rect) and not ui._tier_label.get_global_rect().intersects(ui._level_badge.get_global_rect()), "[%s] mode icon and tier do not cover the portrait, EXP or LEVEL UP badge" % language)
	# Hardcore victory with six weapons (two fused) and a full stash -> extraction -> replace -> results.
	scene.run_state = "select"
	while not MetaProgress.stash_full():
		MetaProgress.stash_add("thunder_lash", 6, true)
	scene.select_character("warrior", "hardcore")
	for weapon_type in ["bow", "staff", "whip"]:
		state.add_weapon(weapon_type, 4)
	state.slots.append({"id": 900, "type": "arcane_barrage", "rarity": 5, "fused": true})
	state.slots.append({"id": 901, "type": "vinelash_bow", "rarity": 6, "fused": true})
	# Each language beats the previous best, so NEW RECORD! shows in both.
	scene.elapsed_time = 61.0 if language == "en" else 50.0
	scene._finish_run(true)
	await create_timer(GameData.run_config().choice_reveal_time + 0.1).timeout
	await _check_panel("[%s] extraction (full stash)" % language, ui.panel)
	(ui.options.find_child("Extract_5", true, false) as Button).pressed.emit()
	await frames()
	check(ui.mode == "extract_replace", "[%s] full stash opens the replace screen" % language)
	await _check_panel("[%s] replace a stash item (20 items)" % language, ui.panel)
	var footer := ui.options.find_child("ExtractSkip", true, false) as Button
	var scroll_rect := ui.scroll.get_global_rect()
	check(footer != null and _inside(_screen(), footer.get_global_rect()) and footer.get_global_rect().position.x >= scroll_rect.position.x, "[%s] Don't keep anything is reachable (in the scroll list)" % language)
	(ui.options.find_child("ReplaceGrid", true, false).get_child(0) as Button).pressed.emit()
	await frames()
	check(ui._new_record_label.visible, "[%s] results show NEW RECORD!" % language)
	await _check_panel("[%s] results (record + replaced)" % language, ui.result_panel)
	scene.queue_free()
	await frames(1)
