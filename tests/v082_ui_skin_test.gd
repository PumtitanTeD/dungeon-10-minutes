extends SceneTree
## v0.8.1 UI skin system (Batch 8 art): mapping and Theme, fallback when a file is missing,
## 9-slice at 0.5x and 2x (corners exact, edges and centre tiled, not stretched), glow,
## ornaments, ribbons, buttons, rarity gems, nearest filtering, and EN/TH text fitting every
## card and button of the level-up, upgrade, path, reward, rest and event screens.
## Pixel-exact 9-slice checks need a renderer: they run without --headless and are skipped
## (reported) in headless runs; the geometry checks always run.

const TEST_SAVE := "user://v082_ui_skin_test_progress.cfg"
const TEST_MAP := "user://v082_ui_skin_test_map.tres"
const NINE_SLICE_ROLES := ["card_levelup", "card_upgrade", "card_path", "card_neutral", "card_selected_glow", "modal_panel", "button_normal", "button_pressed", "button_disabled", "button_primary", "button_primary_pressed", "ribbon_gold", "ribbon_blue", "ribbon_bronze", "ribbon_green", "ribbon_red", "ribbon_stone"]
const TOLERANCE := 0.51
## The modal art's inner gold line is ~30 UI px in; text starts past it.
const SUBTITLE_INSET := 36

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


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	M55UiKit.set_reduce_motion(false)
	Loc.set_language("en")
	UiSkin.load_map()
	_test_art_and_map()
	_test_nine_slice_geometry()
	_test_ornament_rule()
	await _test_pixels()
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _test_screens(language)
	Loc.set_language("en")
	await _test_fallback()
	UiSkin.load_map()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MAP))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


# --- art, map and Theme --------------------------------------------------------------------

func _test_art_and_map() -> void:
	check(UiSkin.missing.is_empty(), "every role in the map has its Batch 8 file (missing: %s)" % str(UiSkin.missing))
	check(UiSkin.role("card_levelup").get("margins") == [48, 48, 48, 48] and UiSkin.role("card_path").get("margins") == [48, 48, 48, 48], "card 9-slice margins are 48")
	check(UiSkin.role("modal_panel").get("margins") == [64, 64, 64, 64], "modal_panel 9-slice margins are 64")
	check(UiSkin.role("button_normal").get("margins") == [32, 32, 32, 32] and UiSkin.role("button_primary").get("margins") == [32, 32, 32, 32], "button 9-slice margins are 32")
	var ribbons_ok := true
	for ribbon in UiSkin.RIBBONS.values():
		ribbons_ok = ribbons_ok and UiSkin.role(ribbon).get("margins") == [64, 0, 64, 0] and UiSkin.has_role(ribbon)
	check(ribbons_ok, "ribbons are 9-slice 64 horizontal / 0 vertical")
	var tile_ok := true
	for role_name in NINE_SLICE_ROLES:
		var box := UiSkin.style_box(role_name)
		tile_ok = tile_ok and box != null and box.tile_horizontal and (box.tile_vertical or role_name.begins_with("ribbon_"))
	check(tile_ok, "every 9-slice tiles its edges and centre (ribbons: horizontal; they are drawn at their own height)")
	check(UiSkin.texture("card_selected_glow").get_size() == Vector2(400, 560) and is_equal_approx(UiSkin.style_box("card_selected_glow").expand, 20.0), "card_selected_glow is 400x560 and drawn 20 art px outside the card")
	var gems_ok := true
	for gem in UiSkin.RARITY_GEMS:
		gems_ok = gems_ok and UiSkin.texture(gem) != null and UiSkin.texture(gem).get_size() == Vector2(48, 48)
	check(gems_ok and UiSkin.RARITY_GEMS.size() == 7, "seven 48x48 rarity gems")
	var theme := UiSkin.theme()
	check(theme.has_stylebox("normal", UiSkin.variation("card_levelup")) and theme.has_stylebox("panel", UiSkin.variation("modal_panel")) and theme.has_stylebox("normal", UiSkin.variation("ribbon_gold")) and theme.has_stylebox("normal", UiSkin.variation("button_primary")), "one Theme holds a type variation per role")
	check(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", -1)) == 0, "project texture filter is Nearest")
	var import_ok := true
	var imports := 0
	for file in DirAccess.get_files_at("res://assets/ui/skin"):
		if file.ends_with(".png.import"):
			imports += 1
			var config := ConfigFile.new()
			import_ok = import_ok and config.load("res://assets/ui/skin/" + file) == OK and not bool(config.get_value("params", "mipmaps/generate", true))
	check(import_ok and imports == 26, "all 26 skin textures import without mipmaps (%d files)" % imports)
	# Drop-in: the map names files only; no code references a skin PNG path.
	var code := FileAccess.get_file_as_string("res://scripts/m3_interface.gd") + FileAccess.get_file_as_string("res://scripts/ui_skin.gd")
	check(not code.contains("assets/ui/skin/") and not code.contains("card_levelup.png"), "no skin file path is written in code (art is a file drop-in)")


# --- 9-slice geometry at 0.5x and 2x ---------------------------------------------------------

func _test_nine_slice_geometry() -> void:
	for role_name in NINE_SLICE_ROLES:
		var box := UiSkin.style_box(role_name)
		var natural := box.texture.get_size() * box.art_scale
		for factor in [0.5, 2.0]:
			var rect := Rect2(Vector2(13, 7), natural * factor)
			if role_name.begins_with("ribbon_"):
				rect.size.y = natural.y
			_check_slices("%s at %sx" % [role_name, factor], box, rect, factor)


func _check_slices(where: String, box: SkinStyleBox, rect: Rect2, factor: float) -> void:
	var area := rect.grow(box.expand * box.art_scale)
	var scale := box.effective_scale(area.size)
	var pieces := box.slices(rect)
	var tex := box.texture.get_size()
	var corners := 0
	var corners_ok := true
	var ratio_ok := true
	var inside := true
	var covered := 0.0
	var middle_tiles := 0
	for piece in pieces:
		var dest: Rect2 = piece[0]
		var src: Rect2 = piece[1]
		covered += dest.get_area()
		inside = inside and area.grow(0.01).encloses(dest)
		var corner_x := is_zero_approx(src.position.x) or is_equal_approx(src.end.x, tex.x)
		var corner_y := is_zero_approx(src.position.y) or is_equal_approx(src.end.y, tex.y)
		var edge_x := (box.margin_left > 0 and is_zero_approx(src.position.x)) or (box.margin_right > 0 and is_equal_approx(src.end.x, tex.x))
		var edge_y := (box.margin_top > 0 and is_zero_approx(src.position.y)) or (box.margin_bottom > 0 and is_equal_approx(src.end.y, tex.y))
		if edge_x and edge_y:
			corners += 1
			corners_ok = corners_ok and is_equal_approx(dest.size.x, src.size.x * scale) and is_equal_approx(dest.size.y, src.size.y * scale)
		# Tiled axes: every piece keeps the art scale (no stretch).
		if box.tile_horizontal or edge_x:
			ratio_ok = ratio_ok and is_equal_approx(dest.size.x, src.size.x * scale)
		if box.tile_vertical or edge_y:
			ratio_ok = ratio_ok and is_equal_approx(dest.size.y, src.size.y * scale)
		if not corner_x and is_equal_approx(src.position.y, box.margin_top) and box.margin_top > 0:
			middle_tiles += 1
	var expected_corners := 4 if box.margin_top > 0 else 0
	check(corners == expected_corners and corners_ok, "%s: corners keep their exact pixels at one scale (%d corners, scale %.3f)" % [where, corners, scale])
	check(ratio_ok, "%s: edges and centre tile at 1:1 art pixels (nothing stretched)" % where)
	check(inside and is_equal_approx(covered, area.get_area()), "%s: the pieces fill the frame exactly (%.1f of %.1f)" % [where, covered, area.get_area()])
	if factor >= 2.0 and box.margin_top > 0:
		var columns := ceili((area.size.x - (box.margin_left + box.margin_right) * scale) / ((tex.x - box.margin_left - box.margin_right) * scale) - 0.001)
		check(columns >= 2, "%s: the edge repeats (%d tiles across)" % [where, columns])


# --- ornaments -----------------------------------------------------------------------------

func _test_ornament_rule() -> void:
	var full := UiSkin.ornament_size(1400, 600)
	check(full.visible and is_equal_approx(full.width, 80) and is_equal_approx(full.height, 280), "ornaments are 80x280 UI px (160x560 art) when they fit")
	var shrunk := UiSkin.ornament_size(960, 815)
	check(shrunk.visible and is_equal_approx(shrunk.width, 72) and is_equal_approx(shrunk.height, 72 * 3.5), "ornaments scale down with the aspect kept to the free side space (%s)" % str(shrunk))
	check(UiSkin.ornament_size(960, 848).visible and is_equal_approx(UiSkin.ornament_size(960, 848).width, 56), "ornaments still show at 56 px of side space")
	check(not UiSkin.ornament_size(960, 850).visible and not UiSkin.ornament_size(960, 880).visible, "ornaments hide below 56 px of side space")


# --- pixel checks (renderer only) ------------------------------------------------------------

func _test_pixels() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP pixel-exact 9-slice checks (headless: no renderer); run without --headless")
		return
	for factor in [0.5, 2.0]:
		var box := UiSkin.style_box("card_levelup")
		var natural := box.texture.get_size() * box.art_scale
		var image := await _render(box, natural * factor)
		var source := box.texture.get_image()
		source.convert(Image.FORMAT_RGBA8)
		var corner_ok := _same(image, Vector2i.ZERO, source, Vector2i.ZERO, Vector2i(48, 48))
		var far := Vector2i(image.get_width() - 48, image.get_height() - 48)
		corner_ok = corner_ok and _same(image, far, source, Vector2i(312, 472), Vector2i(48, 48))
		check(corner_ok, "pixels: card corners at %sx are the exact art pixels" % factor)
		var middle := image.get_width() - 96
		var first := mini(middle, 264)
		var tiled := _same(image, Vector2i(48, 0), source, Vector2i(48, 0), Vector2i(first, 48))
		if middle > 264:
			tiled = tiled and _same(image, Vector2i(48 + 264, 0), source, Vector2i(48, 0), Vector2i(mini(middle - 264, 264), 48))
		check(tiled, "pixels: the top edge at %sx is the art tiled 1:1 (not stretched)" % factor)


## Draws `box` at `size` UI px with the canvas at 2x (1 art pixel = 1 screen pixel).
func _render(box: SkinStyleBox, size: Vector2) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size * 2.0)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var holder := Panel.new()
	holder.size = size
	holder.add_theme_stylebox_override("panel", box)
	viewport.add_child(holder)
	root.add_child(viewport)
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(2, 2))
	await frames(2)
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	return image


func _same(image: Image, at: Vector2i, source: Image, from: Vector2i, size: Vector2i) -> bool:
	for y in range(size.y):
		for x in range(size.x):
			var a := image.get_pixel(at.x + x, at.y + y)
			var b := source.get_pixel(from.x + x, from.y + y)
			if b.a < 0.5 and a.a < 0.5:
				continue
			if not a.is_equal_approx(b) and (absf(a.r - b.r) > 0.02 or absf(a.g - b.g) > 0.02 or absf(a.b - b.b) > 0.02 or absf(a.a - b.a) > 0.02):
				return false
	return true


# --- the six screens ---------------------------------------------------------------------------

func _new_scene(mode_id := "normal") -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames()
	paused = false
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	ui = scene.m3_interface
	state = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior", mode_id)
	scene.clear_enemies()
	await frames()


func _settle() -> void:
	await create_timer(GameData.run_config().choice_reveal_time + 0.15, true, false, true).timeout
	await frames(3)


func _test_screens(language: String) -> void:
	await _new_scene()
	scene.run_state = "cleared"
	# Level-up: gold ribbon, card_levelup, the three longest passive texts.
	state.choices = ["regen", "critical_chance", "move_speed"]
	state.pending_levels = 3
	ui.show_level_choices()
	await _settle()
	_check_screen(language, "level-up", "ribbon_gold", "card_levelup")
	_check_ornaments(language, "level-up", true)
	# The pick shows the selected glow on the chosen card (centred, 10 UI px around it).
	var first := ui._card_nodes()[0] as Button
	var glow := first.get_node_or_null("CardGlow") as Panel
	var glow_box: SkinStyleBox = glow.get_theme_stylebox("panel") as SkinStyleBox if glow != null else null
	var glow_rect: Rect2 = glow_box._get_draw_rect(Rect2(Vector2.ZERO, first.size)) if glow_box != null else Rect2()
	check(glow != null and glow.show_behind_parent and not glow.visible and glow_rect.is_equal_approx(Rect2(Vector2(-10, -10), first.size + Vector2(20, 20))), "[%s] the selected glow sits centred behind the card, 10 UI px (20 art px) out" % language)
	first.button_down.emit()
	check(glow != null and glow.visible, "[%s] the glow shows while a card is pressed" % language)
	first.button_up.emit()
	ui._play_pick(0)
	var ghost_glow := ui._fx_layer.find_child("CardGlow", true, false) as Control
	var shown := false
	for node in ui._fx_layer.find_children("CardGlow", "", true, false):
		shown = shown or (node as Control).visible
	check(ghost_glow != null and shown, "[%s] the picked card glows in the pick animation" % language)
	state.pending_levels = 0
	ui.force_close()
	await frames()

	# Upgrade cards: blue ribbon, card_upgrade (weapon) / card_levelup (passive).
	state.slots.clear()
	for weapon_type in ["sword", "bow", "whip"]:
		state.add_weapon(weapon_type, 1)
	state.prepare_card_choices(3, 1, false)
	ui.show_card_choices()
	await _settle()
	_check_screen(language, "upgrade", "ribbon_blue", "card_upgrade")
	state.clear_card_choices()
	ui.force_close()

	# Path: bronze ribbon, card_path; boss ahead: red.
	scene.last_room_result = {"type": "challenge", "gold": 50, "coins": 15, "success": true, "upgrade": "sword"}
	state.path_choices = [
		{"type": "challenge", "skulls": 3, "reward_kind": "choose_upgrades"},
		{"type": "combat", "skulls": 1, "reward_kind": "upgrade", "weapon_type": "whip"},
		{"type": "mini_boss", "skulls": 3, "reward_kind": "boss_weapon", "mystery": true},
	]
	state.chosen_path = {}
	ui.show_path_choices()
	await _settle()
	_check_screen(language, "path", "ribbon_red" if state.is_boss_choice() else "ribbon_bronze", "card_path")
	_check_ornaments(language, "path (880 px)", false)
	var normal_width := (ui._card_nodes()[0] as Control).size.x
	ui.force_close()
	state.path_choices = [{"type": "mini_boss", "skulls": 3, "reward_kind": "boss_weapon"}]
	ui.show_path_choices()
	await _settle()
	_check_screen(language, "boss ahead (1 card)", "ribbon_red", "card_path")
	var boss_card := ui._card_nodes()[0] as Control
	var modal := ui.panel.get_global_rect()
	check(absf(boss_card.size.x - normal_width) <= 1.0, "[%s] boss ahead: the single card has the normal path-card width (%.0f vs %.0f)" % [language, boss_card.size.x, normal_width])
	check(absf(boss_card.get_global_rect().get_center().x - modal.get_center().x) <= 1.0, "[%s] boss ahead: the single card is centred" % language)
	ui.force_close()

	# Reward: stone ribbon, primary TAKE button with the rarity gem.
	state.pending_reward = {"type": "bow", "rarity": 5}
	ui.show_weapon_reward()
	await _settle()
	_check_screen(language, "reward", "ribbon_stone", "")
	_check_fit(language, "reward")
	_check_ornaments(language, "reward", true)
	var take := ui.panel.find_child("TakeRewardButton", true, false) as Button
	var gem: TextureRect = take.find_child("RarityGem", true, false) as TextureRect if take != null else null
	check(take != null and String(take.get_meta("ui_skin_role", "")) == "button_primary" and take.get_theme_color("font_color").get_luminance() < 0.25, "[%s] reward TAKE is the gold primary button with dark text" % language)
	check(gem != null and gem.texture == UiSkin.texture("gem_mythic") and gem.size == Vector2(24, 24) and _inside(take.get_global_rect(), gem.get_global_rect()), "[%s] the reward shows the Mythic gem (24x24) on the button" % language)
	# Full slots: the replace step shows a gem on every held weapon.
	state.slots.clear()
	for weapon_type in ["sword", "bow", "staff", "whip"]:
		state.add_weapon(weapon_type, 2)
	state.slots.append({"id": 900, "type": "arcane_barrage", "rarity": 4, "fused": true})
	state.slots.append({"id": 901, "type": "vinelash_bow", "rarity": 6, "fused": true})
	ui._show_replacement({"source": "reward"})
	await _settle()
	var gems_ok := true
	var slot_count := 0
	for node in ui.options.find_children("*", "Button", true, false):
		var slot := node as Button
		var slot_gem := slot.get_node_or_null("RarityGem") as TextureRect
		if slot_gem == null:
			continue
		slot_count += 1
		gems_ok = gems_ok and slot_gem.texture == UiSkin.texture(UiSkin.RARITY_GEMS[int(slot_gem.get_meta("rarity"))])
	check(gems_ok and slot_count == 6, "[%s] the reward replace step shows a rarity gem on all 6 weapons" % language)
	_check_buttons(language, "reward replace")
	state.pending_reward = {}
	ui.force_close()

	# Rest: green ribbon.
	state.pending_interaction = "rest"
	ui.show_rest()
	await _settle()
	_check_screen(language, "rest", "ribbon_green", "")
	_check_fit(language, "rest")
	_check_ornaments(language, "rest", true)
	ui.force_close()

	# Events and the event result: stone ribbon.
	for event_id in GameData.EVENT_IDS:
		state.event_id = event_id
		state.pending_interaction = "event"
		ui.show_event()
		await _settle()
		_check_screen(language, "event " + event_id, "ribbon_stone", "")
		_check_fit(language, "event " + event_id)
		ui.force_close()
	state.event_id = "lost_pack"
	state.pending_interaction = "event"
	ui.show_event()
	await _settle()
	ui._resolve_event("gold")
	await _settle()
	_check_screen(language, "event result", "ribbon_stone", "")
	_check_fit(language, "event result")
	ui.force_close()

	# Hardcore: the path ribbon is red.
	await _new_scene("hardcore")
	scene.run_state = "cleared"
	scene.last_room_result = {"type": "combat", "gold": 20, "coins": 5, "success": true}
	state.path_choices = [{"type": "combat", "skulls": 1, "reward_kind": "choose_upgrades"}, {"type": "rest", "skulls": 0, "reward_kind": "rest"}]
	state.chosen_path = {}
	ui.show_path_choices()
	await _settle()
	check(String(ui.title_label.get_meta("ui_skin_role", "")) == "ribbon_red", "[%s] Hardcore path ribbon is red" % language)
	ui.force_close()
	# Screens outside this task keep the code-drawn style.
	state.pending_interaction = "shop"
	state.reroll_shop()
	ui.show_shop()
	await frames()
	# v0.8.2b (D): the shop uses the Batch 8 skin (modal, stone ribbon, card frames, buttons).
	var skinned_shop := ui.panel.get_theme_stylebox("panel") is SkinStyleBox and String(ui.title_label.get_meta("ui_skin_role", "")) == "ribbon_stone"
	check(skinned_shop or not UiSkin.has_role("modal_panel"), "[%s] the shop uses the Batch 8 skin (modal and stone ribbon)" % language)
	ui.force_close()
	scene.queue_free()
	await frames()


func _check_screen(language: String, where: String, ribbon: String, card_role: String) -> void:
	var label := "[%s] %s" % [language, where]
	check(ui.panel.get_theme_stylebox("panel") is SkinStyleBox and ui.panel.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s: modal_panel frame (nearest filter)" % label)
	check(String(ui.title_label.get_meta("ui_skin_role", "")) == ribbon and is_equal_approx(ui.title_label.size.y, 48.0), "%s: %s title ribbon, 48 px tall" % [label, ribbon])
	check(ui.title_label.get_minimum_size().x <= ui.title_label.size.x + TOLERANCE, "%s: the title fits its ribbon" % label)
	_check_subtitle(label)
	if card_role != "":
		var cards := ui._card_nodes()
		var problems: Array[String] = []
		var skinned := 0
		for node in cards:
			var card := node as Button
			if String(card.get_meta("ui_skin_role", "")).begins_with("card_"):
				skinned += 1
			if card.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
				problems.append(card.name + " filter")
			var content: Control = null
			for child in card.get_children():
				if child is VBoxContainer:
					content = child
			if content == null:
				problems.append(card.name + " no content")
				continue
			var inset: Array = UiSkin.role(String(card.get_meta("ui_skin_role", card_role))).get("content", [0, 0, 0, 0])
			var text_area := Rect2(card.global_position + Vector2(inset[0], inset[1]), card.size - Vector2(inset[0] + inset[2], inset[1] + inset[3]))
			if content.get_combined_minimum_size().y > content.size.y + TOLERANCE or content.get_combined_minimum_size().x > content.size.x + TOLERANCE:
				problems.append("%s content %s > %s" % [card.name, content.get_combined_minimum_size(), content.size])
			for item in content.find_children("*", "Control", true, false):
				var control := item as Control
				if not control.is_visible_in_tree() or not control.get_global_rect().has_area():
					continue
				if not _inside(text_area, control.get_global_rect()):
					problems.append("%s/%s outside the text area" % [card.name, control.name])
				if control is Label:
					var text_label := control as Label
					if text_label.get_visible_line_count() < text_label.get_line_count():
						problems.append("%s/%s clipped" % [card.name, text_label.name])
					if text_label.get_theme_font_size("font_size") < M55UiKit.MIN_TEXT:
						problems.append("%s/%s below 15 px" % [card.name, text_label.name])
					if language == "th":
						for bad in _bad_thai_breaks(text_label):
							problems.append("%s/%s breaks inside a word: %s" % [card.name, text_label.name, bad])
		check(skinned == cards.size() and cards.size() > 0, "%s: every card uses its card frame (%d/%d)" % [label, skinned, cards.size()])
		var level_cards := 0
		for node in cards:
			if String(node.get_meta("ui_skin_role", "")) == card_role:
				level_cards += 1
		check(level_cards > 0, "%s: cards use %s" % [label, card_role])
		check(problems.is_empty(), "%s: all text fits inside every card frame %s" % [label, str(problems.slice(0, 4))])
	_check_buttons(language, where, card_role == "")


## Skinned buttons fit their text. Card screens may have none (`require` false).
func _check_buttons(language: String, where: String, require := true) -> void:
	var problems: Array[String] = []
	var count := 0
	for node in ui.panel.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or not String(button.get_meta("ui_skin_role", "")).begins_with("button_"):
			continue
		count += 1
		if button.get_minimum_size().x > button.size.x + TOLERANCE or button.get_minimum_size().y > button.size.y + TOLERANCE:
			problems.append("%s min %s > %s" % [button.name, button.get_minimum_size(), button.size])
		if not _inside(ui.panel.get_global_rect(), button.get_global_rect()):
			problems.append(button.name + " outside the modal")
		if button.get_theme_font_size("font_size") < M55UiKit.MIN_TEXT:
			problems.append(button.name + " below 15 px")
		if button.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			problems.append(button.name + " filter")
	check((count > 0 or not require) and problems.is_empty(), "[%s] %s: %d skinned buttons, text fits %s" % [language, where, count, str(problems.slice(0, 4))])


func _check_ornaments(language: String, where: String, expect_visible: bool) -> void:
	var layer := ui.panel.get_node_or_null("SkinOrnaments") as Control
	var visible := layer != null and layer.is_visible_in_tree()
	check(visible == expect_visible, "[%s] %s: ornaments %s" % [language, where, "shown" if expect_visible else "hidden (side space below 56 px)"])
	if not visible:
		return
	var modal := ui.panel.get_global_rect()
	var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
	var left := (layer.get_node("Ornament_left") as Control).get_global_rect()
	var right := (layer.get_node("Ornament_right") as Control).get_global_rect()
	check(left.end.x <= modal.position.x + TOLERANCE and right.position.x >= modal.end.x - TOLERANCE, "[%s] %s: ornaments never overlap the modal" % [language, where])
	check(_inside(screen, left) and _inside(screen, right), "[%s] %s: ornaments stay on screen" % [language, where])
	check(absf(left.get_center().y - modal.get_center().y) <= 1.0 and absf(right.get_center().y - modal.get_center().y) <= 1.0, "[%s] %s: ornaments are vertically centred on the modal" % [language, where])
	check(is_equal_approx(left.size.y / left.size.x, 3.5) and left.size.x >= UiSkin.ORNAMENT_MIN_WIDTH, "[%s] %s: ornament aspect kept (%s)" % [language, where, left.size])


func _inside(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(TOLERANCE).encloses(inner)


# --- fallback --------------------------------------------------------------------------------

func _test_fallback() -> void:
	var map := (load(UiSkin.MAP_PATH) as UiSkinMap).duplicate(true) as UiSkinMap
	map.roles["card_levelup"]["file"] = "missing_card_levelup.png"
	map.roles["modal_panel"]["file"] = "missing_modal_panel.png"
	map.roles["button_normal"]["file"] = "missing_button_normal.png"
	ResourceSaver.save(map, TEST_MAP)
	UiSkin.load_map(TEST_MAP)
	check(UiSkin.missing.has("card_levelup") and UiSkin.missing.has("modal_panel") and UiSkin.missing.has("button_normal"), "fallback: missing files are reported")
	check(not UiSkin.theme().has_stylebox("normal", UiSkin.variation("card_levelup")), "fallback: a missing role is left out of the Theme")
	await _new_scene()
	scene.run_state = "cleared"
	state.choices = ["regen", "critical_chance", "move_speed"]
	state.pending_levels = 3
	ui.show_level_choices()
	await _settle()
	var card := ui._card_nodes()[0] as Button
	check(card.get_theme_stylebox("normal") is StyleBoxFlat and not card.has_meta("ui_skin_role"), "fallback: a card without its file keeps the code-drawn frame")
	check(ui.panel.get_theme_stylebox("panel") is StyleBoxFlat, "fallback: the modal without its file keeps the code-drawn panel")
	check(String(ui.title_label.get_meta("ui_skin_role", "")) == "ribbon_gold", "fallback: roles that still have art keep using it")
	state.pending_levels = 0
	ui.force_close()
	state.pending_interaction = "rest"
	ui.show_rest()
	await _settle()
	var heal := ui.panel.find_child("RestHealButton", true, false) as Button
	check(heal != null and heal.get_theme_stylebox("normal") is StyleBoxFlat and heal.visible, "fallback: buttons without art keep the code-drawn style and still work")
	ui.force_close()
	scene.queue_free()
	await frames()


## The subtitle (plain or with icons) stays inside the modal's text padding, clear of the frame
## line, and shows all of its text (wrapped, never clipped).
func _check_subtitle(label: String) -> void:
	var modal := ui.panel.get_global_rect()
	var subtitle: Control = ui._info_rich if ui._info_rich.visible else ui.info_label
	if not subtitle.visible or (subtitle == ui.info_label and ui.info_label.text == ""):
		return
	var rect := subtitle.get_global_rect()
	var clear := rect.position.x >= modal.position.x + SUBTITLE_INSET - TOLERANCE and rect.end.x <= modal.end.x - SUBTITLE_INSET + TOLERANCE
	var whole := true
	if subtitle is RichTextLabel:
		var rich := subtitle as RichTextLabel
		whole = rich.get_content_width() <= rich.size.x + TOLERANCE and rich.get_content_height() <= rich.size.y + TOLERANCE and not rich.clip_contents
	else:
		var plain := subtitle as Label
		whole = plain.get_visible_line_count() >= plain.get_line_count() and (plain.autowrap_mode != TextServer.AUTOWRAP_OFF or plain.get_minimum_size().x <= plain.size.x + TOLERANCE)
	check(clear and whole, "%s: the subtitle stays %d px inside the modal edge and is shown whole %s" % [label, SUBTITLE_INSET, rect])


## Modal height fits its content plus padding (not a fixed tall size), never below the
## minimum, and stays centred.
func _check_fit(language: String, where: String) -> void:
	var modal := ui.panel.get_global_rect()
	var needed := maxf(M3Interface.FIT_MIN_HEIGHT, ui.panel.get_combined_minimum_size().y)
	var last_bottom := 0.0
	for node in ui.panel.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree():
			last_bottom = maxf(last_bottom, button.get_global_rect().end.y)
	var padding: float = ui.panel.get_theme_stylebox("panel").content_margin_bottom
	var gap := modal.end.y - last_bottom
	check(absf(ui.panel.size.y - needed) <= 1.0, "[%s] %s: the modal height fits its content (%.0f px, needed %.0f)" % [language, where, ui.panel.size.y, needed])
	check(ui.panel.size.y <= M3Interface.FIT_MIN_HEIGHT + 0.5 or gap <= padding + 20.0, "[%s] %s: no empty space under the last button (%.0f px)" % [language, where, gap])
	check(absf(modal.get_center().y - 270.0) <= 1.0, "[%s] %s: the modal stays centred" % [language, where])


## Thai has no spaces between words and ICU splits some words by syllable (e.g. "วินา / ที").
## A card label may only wrap at a space, a zero-width space or after punctuation. The line
## breaks are rebuilt with the TextServer at the label's width and font.
func _bad_thai_breaks(label: Label) -> Array[String]:
	var bad: Array[String] = []
	var text := label.text
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF or text == "" or label.size.x <= 1.0:
		return bad
	var ts := TextServerManager.get_primary_interface()
	var font := label.get_theme_font("font")
	var shaped := ts.create_shaped_text()
	ts.shaped_text_add_string(shaped, text, font.get_rids(), label.get_theme_font_size("font_size"), {}, "th")
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var breaks := ts.shaped_text_get_line_breaks(shaped, label.size.x, 0, flags)
	ts.free_rid(shaped)
	for index in range(0, breaks.size(), 2):
		var end := breaks[index + 1]
		if end <= 0 or end >= text.length():
			continue
		var before := text[end - 1]
		var after := text[end]
		var breaks_ok := [" ", char(0x200b), char(10)]
		if before in breaks_ok or after in breaks_ok or before in [",", ".", ":", ";", "!", "?", ")", "-", "/", "%"]:
			continue
		bad.append("%s|%s" % [text.substr(maxi(0, end - 6), 6), text.substr(end, 6)])
	return bad

