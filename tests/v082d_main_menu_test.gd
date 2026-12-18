extends SceneTree
## v0.8.2d main menu skin (Batch 12): logo with its glow replaces the text title, menu_button
## art on every menu button (primary on PLAY, dark text), the read-only side_panel box
## (version, best Normal time, wins, language), EN/TH fit at 960x540, the glow pulse and
## Reduce motion, button behaviour, and the code-drawn fallback for every role.

const TEST_SAVE := "user://v082d_test_progress.cfg"
const TEST_MAP := "user://v082d_test_map.tres"
const SCREEN := Rect2(0, 0, 960, 540)
const BUTTONS := ["PlayButton", "UpgradesButton", "RecordsButton", "StoryButton", "SettingsButton", "HowToPlayButton"]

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


func frames(count := 2) -> void:
	for _i in range(count):
		await process_frame


func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _inside(outer: Rect2, inner: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 0.5 and inner.position.y >= outer.position.y - 0.5 and inner.end.x <= outer.end.x + 0.5 and inner.end.y <= outer.end.y + 0.5


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MAP))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	M55UiKit.set_reduce_motion(false)
	UiSkin.load_map()
	# One Normal win in 8:32 and one Hardcore win: best Normal 08:32, 2 wins.
	MetaProgress.record_run(10, true, 512.0, {"mode": "normal", "hero": "warrior", "floor": 12})
	MetaProgress.record_run(10, false, 200.0, {"mode": "normal", "hero": "archer", "floor": 4})
	MetaProgress.record_run(10, true, 700.0, {"mode": "hardcore", "hero": "warrior", "floor": 12})
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _test_skinned(language)
	Loc.set_language("en")
	await _test_pulse()
	await _test_behaviour()
	await _test_fallback()
	_test_gitignore()
	UiSkin.load_map()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MAP))
	M55UiKit.set_reduce_motion(false)
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _menu() -> Control:
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames(3)
	return menu


func _test_skinned(language: String) -> void:
	var menu := await _menu()
	var where := "[%s]" % language
	var logo := menu.find_child("Logo", true, false) as Control
	var glow := menu.find_child("LogoGlow", true, false) as TextureRect
	var art := menu.find_child("LogoArt", true, false) as TextureRect
	check(logo != null and art != null and glow != null and glow.get_index() < art.get_index(), "%s logo with logo_glow behind it" % where)
	check(art != null and art.size == Vector2(600, 200) and art.texture.get_size() == Vector2(1200, 400), "%s logo drawn at 0.5x (600x200)" % where)
	check(not (menu.find_child("Title", true, false) as Control).visible and not (menu.find_child("Subtitle", true, false) as Control).visible, "%s the logo replaces the text title" % where)
	var logo_rect := Rect2(art.global_position, art.size)
	var visible_logo := Rect2(logo.global_position, logo.size)
	check(_inside(SCREEN, visible_logo) and visible_logo.position.y < 60.0, "%s logo at the top, on screen %s" % [where, visible_logo])
	var column := menu.get_node("MenuButtons") as Control
	var fits := true
	var clipped := []
	var previous_bottom := visible_logo.end.y - 1.0
	for button_name in BUTTONS:
		var button := menu.find_child(button_name, true, false) as Button
		var rect := button.get_global_rect()
		fits = fits and _inside(SCREEN, rect) and rect.position.y >= previous_bottom
		previous_bottom = rect.end.y
		var font := button.get_theme_font("font")
		var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		var icon_width := 30.0 if button.icon != null else 0.0
		if text_width + icon_width > rect.size.x - 36.0:
			clipped.append("%s %.0f" % [button_name, text_width])
		var role := String(button.get_meta("ui_skin_role", ""))
		var expected := "menu_button_primary_normal" if button_name == "PlayButton" else "menu_button_normal"
		check(role == expected and button.get_theme_stylebox("normal") is SkinStyleBox and button.get_theme_stylebox("pressed") is SkinStyleBox, "%s %s uses %s (normal and pressed art)" % [where, button_name, expected.replace("_normal", "")])
	check(fits, "%s every button is on screen, under the logo, in order" % where)
	check(clipped.is_empty(), "%s button text fits %s" % [where, str(clipped)])
	var play := menu.find_child("PlayButton", true, false) as Button
	var dark := play.get_theme_color("font_color")
	check(dark.get_luminance() < 0.2, "%s PLAY has dark text (%s)" % [where, dark.to_html(false)])
	var side := menu.find_child("SidePanel", true, false) as PanelContainer
	check(side != null and side.visible and side.get_meta("ui_skin_role", "") == "side_panel" and side.get_theme_stylebox("panel") is SkinStyleBox, "%s side_panel box" % where)
	var side_rect := side.get_global_rect()
	check(_inside(SCREEN, side_rect) and side_rect.position.x > 700.0 and side_rect.position.y >= 380.0 and not side_rect.intersects(column.get_global_rect()), "%s box in the bottom-right, clear of the buttons %s" % [where, side_rect])
	var version := side.find_child("VersionLabel", true, false) as Label
	var best := side.find_child("SideBest", true, false) as Label
	var wins := side.find_child("SideWins", true, false) as Label
	var lang := side.find_child("SideLanguage", true, false) as Label
	check(version != null and version.text == Loc.t("menu.version", {"version": "0.8.5", "n": 3}), "%s box: version %s" % [where, version.text if version else ""])
	check(best.text == Loc.t("menu.side.best", {"time": "08:32"}), "%s box: best Normal time 08:32 (%s)" % [where, best.text])
	check(wins.text == Loc.t("menu.side.wins", {"wins": 2}), "%s box: wins in every mode (%s)" % [where, wins.text])
	check(lang.text.contains(Loc.LANGUAGE_NAMES[language]), "%s box: current language as text (%s)" % [where, lang.text])
	var lines_fit := true
	for line: Label in [version, best, wins, lang]:
		var font: Font = line.get_theme_font("font")
		var width: float = font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
		# Inside the frame border (64 art px x the role scale), not only the outer rect.
		var border := 64.0 * float(UiSkin.role("side_panel").get("scale", 0.5)) * 0.9
		lines_fit = lines_fit and width <= line.size.x + 1.0 and _inside(side_rect.grow(-border), line.get_global_rect()) and line.get_theme_font_size("font_size") >= M55UiKit.MIN_TEXT
	check(lines_fit, "%s box text fits inside the box at 15 px or more" % where)
	check(side.find_children("*", "BaseButton", true, false).is_empty(), "%s the box is read-only (no buttons)" % where)
	menu.queue_free()
	await frames(1)


func _test_pulse() -> void:
	var menu := await _menu()
	var glow := menu.find_child("LogoGlow", true, false) as TextureRect
	var samples: Array[float] = []
	for _i in range(8):
		await wait(0.2)
		samples.append(glow.modulate.a)
	var low := samples.min() as float
	var high := samples.max() as float
	check(high - low > 0.05 and low >= 0.69, "the logo glow pulses slowly and subtly (%.2f..%.2f)" % [low, high])
	M55UiKit.set_reduce_motion(true)
	samples.clear()
	for _i in range(5):
		await wait(0.2)
		samples.append(glow.modulate.a)
	check(samples.min() == 1.0 and samples.max() == 1.0, "Reduce motion: no logo pulse")
	M55UiKit.set_reduce_motion(false)
	menu.queue_free()
	await frames(1)


func _test_behaviour() -> void:
	var menu := await _menu()
	var side := menu.find_child("SidePanel", true, false) as Control
	(menu.find_child("RecordsButton", true, false) as Button).pressed.emit()
	await frames(2)
	check(menu._page == "records" and not side.visible, "RECORDS still opens its panel; the box hides under it")
	menu._show_menu()
	await frames(2)
	check(menu._page == "menu" and side.visible, "back to the menu shows the box again")
	(menu.find_child("UpgradesButton", true, false) as Button).pressed.emit()
	await frames(2)
	check(menu._page != "menu", "UPGRADES still opens the Training Hall")
	menu._show_menu()
	await frames(1)
	Loc.set_language("th")
	menu._apply_texts()
	check((menu.find_child("SideLanguage", true, false) as Label).text.contains("ภาษาไทย") and (menu.find_child("PlayButton", true, false) as Button).text == "เล่น", "a language change updates the box and buttons at once")
	Loc.set_language("en")
	menu.queue_free()
	await frames(1)


func _test_fallback() -> void:
	var map := (load(UiSkin.MAP_PATH) as UiSkinMap).duplicate(true) as UiSkinMap
	for role_name in map.roles.keys():
		if String(map.roles[role_name].get("file", "")).begins_with("main_menu/"):
			map.roles[role_name]["file"] = "missing/%s.png" % role_name
	ResourceSaver.save(map, TEST_MAP)
	UiSkin.load_map(TEST_MAP)
	var menu := await _menu()
	check(menu.find_child("Logo", true, false) == null and (menu.find_child("Title", true, false) as Control).visible and (menu.find_child("Subtitle", true, false) as Control).visible, "fallback: the text title")
	var play := menu.find_child("PlayButton", true, false) as Button
	var other := menu.find_child("StoryButton", true, false) as Button
	check(play.get_theme_stylebox("normal") is StyleBoxFlat and other.get_theme_stylebox("normal") is StyleBoxFlat and not play.has_meta("ui_skin_role"), "fallback: code-drawn buttons")
	var side := menu.find_child("SidePanel", true, false) as PanelContainer
	check(side.visible and side.get_theme_stylebox("panel") is StyleBoxFlat and side.find_child("VersionLabel", true, false) != null, "fallback: a code-drawn box with the same lines")
	var buttons_fit := true
	for button_name in BUTTONS:
		buttons_fit = buttons_fit and _inside(SCREEN, (menu.find_child(button_name, true, false) as Control).get_global_rect())
	check(buttons_fit and not side.get_global_rect().intersects(menu.get_node("MenuButtons").get_global_rect()), "fallback: layout still fits 960x540")
	menu.queue_free()
	await frames(1)
	UiSkin.load_map()


func _test_gitignore() -> void:
	check(FileAccess.get_file_as_string("res://.gitignore").contains("Dungeon10_Batch12_MainMenu_FINAL.zip"), "the Batch 12 ZIP is in .gitignore")
