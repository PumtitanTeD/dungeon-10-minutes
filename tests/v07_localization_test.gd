extends SceneTree
## v0.7 localization: CSV completeness, placeholders, no hard-coded UI text, first-launch picker,
## live language switch, font coverage, and a full run in Thai with no raw keys on screen.

const CSV_PATH := "res://localization/strings.csv"
const FONT_PATH := "res://assets/fonts/NotoSansThaiLooped-Variable.ttf"
const UI_SCRIPTS := ["res://scripts/m3_interface.gd", "res://scripts/main_menu.gd", "res://scripts/m55_ui_kit.gd", "res://scripts/combat_controller.gd", "res://scripts/intro.gd", "res://scripts/m3_run_state.gd"]
## Literals allowed in UI calls: symbols, not words.
const ALLOWED_LITERALS := ["II", "???"]

var failures: Array[String] = []
var checks := 0
var rows := {}
var key_regex := RegEx.new()
var raw_key_regex := RegEx.new()
var placeholder_regex := RegEx.new()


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
	key_regex.compile("^[a-z0-9_]+(\\.[a-z0-9_]+)+$")
	raw_key_regex.compile("(^|\\s)[a-z][a-z0-9_]*\\.[a-z0-9_]+(\\.[a-z0-9_]+)*($|\\s)")
	placeholder_regex.compile("\\{[a-z_]+\\}")
	_load_csv()
	_test_csv()
	_test_code_keys()
	_test_data_keys()
	_test_font()
	await _test_first_launch()
	await _test_switch_in_menu()
	await _test_thai_run()
	Loc.set_language("en")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _load_csv() -> void:
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	var header := file.get_csv_line()
	check(Array(header) == ["keys", "en", "th"], "strings.csv has columns keys,en,th")
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() < 3 or line[0] == "":
			continue
		rows[line[0]] = [line[1], line[2]]


func _placeholders(text: String) -> Array:
	var found := []
	for match in placeholder_regex.search_all(text):
		if not found.has(match.get_string()):
			found.append(match.get_string())
	found.sort()
	return found


func _test_csv() -> void:
	check(rows.size() > 250, "strings.csv has %d keys" % rows.size())
	var empty := []
	var mismatched := []
	var bad_keys := []
	for key in rows:
		if String(rows[key][0]).strip_edges() == "" or String(rows[key][1]).strip_edges() == "":
			empty.append(key)
		if _placeholders(rows[key][0]) != _placeholders(rows[key][1]):
			mismatched.append(key)
		if not key_regex.search(key):
			bad_keys.append(key)
	check(empty.is_empty(), "every key has non-empty en and th %s" % str(empty))
	check(mismatched.is_empty(), "placeholders match between en and th %s" % str(mismatched))
	check(bad_keys.is_empty(), "keys are lowercase dotted ids %s" % str(bad_keys))
	check(TranslationServer.get_loaded_locales().has("th") and TranslationServer.get_loaded_locales().has("en"), "en and th translations are registered")
	var text_server_data := bool(ProjectSettings.get_setting("internationalization/locale/include_text_server_data", false))
	check(text_server_data, "Thai line-break data is included in exports")


## Scans UI scripts: literals passed to labels/buttons must be keys, and every Loc.t key exists.
func _test_code_keys() -> void:
	var call_regex := RegEx.new()
	# _open's first argument is the internal mode id; its heading (second argument) is checked.
	call_regex.compile("(?:label|button|rich_label|_option|_menu_button|_open\\(\\s*\"[a-z_]+\",)\\(?\\s*\"([^\"]*)\"")
	var assign_regex := RegEx.new()
	assign_regex.compile("\\.text\\s*=\\s*\"([^\"]*)\"")
	var loc_regex := RegEx.new()
	loc_regex.compile("Loc\\.t\\(\"([a-z0-9_.]+)\"")
	var letters := RegEx.new()
	letters.compile("[A-Za-z]")
	var hard_coded := []
	var missing := []
	for path in UI_SCRIPTS:
		var source := FileAccess.get_file_as_string(path)
		var line_number := 0
		for line in source.split("\n"):
			line_number += 1
			if line.strip_edges().begins_with("#") or line.contains("print(") or line.contains("push_error"):
				continue
			for regex in [call_regex, assign_regex]:
				for match in regex.search_all(line):
					var literal: String = match.get_string(1)
					if literal == "" or not letters.search(literal) or literal in ALLOWED_LITERALS or key_regex.search(literal):
						continue
					hard_coded.append("%s:%d %s" % [path.get_file(), line_number, literal])
			for match in loc_regex.search_all(line):
				if not rows.has(match.get_string(1)):
					missing.append(match.get_string(1))
	check(hard_coded.is_empty(), "no hard-coded player-visible English in UI scripts %s" % str(hard_coded))
	check(missing.is_empty(), "every Loc.t key in code exists in strings.csv %s" % str(missing))


func _test_data_keys() -> void:
	var keys := []
	for weapon in GameData.WEAPONS:
		keys.append(weapon.display_name)
	for recipe in GameData.RECIPES:
		keys.append_array([recipe.display_name, recipe.description])
	for hero in GameData.HEROES:
		keys.append_array([hero.display_name, hero.role_label, hero.trait_text])
	for upgrade in GameData.META_UPGRADES:
		keys.append_array([upgrade.display_name, upgrade.description])
	for room in GameData.ROOM_TYPES:
		keys.append_array([room.display_name, room.reward_text])
	for card in GameData.UPGRADE_CARDS:
		keys.append(card.description)
	var story := GameData.story()
	keys.append_array(story.intro_panels)
	keys.append_array(story.hero_lines.values())
	keys.append_array(story.hero_locked_lines.values())
	keys.append_array(story.boss_names.values())
	keys.append_array(story.boss_lines.values())
	keys.append_array([story.victory_line, story.defeat_line, story.upgrades_subtitle])
	for passive_id in M3Interface.PASSIVE_DETAILS:
		keys.append_array(["passive.%s.name" % passive_id, M3Interface.PASSIVE_DETAILS[passive_id]])
	for rarity in range(M3RunState.RARITIES.size()):
		keys.append("rarity.%d" % rarity)
	var bad := []
	for key in keys:
		if not key_regex.search(String(key)) or not rows.has(String(key)):
			bad.append(key)
	check(bad.is_empty() and keys.size() > 100, "data resources store keys that exist in strings.csv (%d) %s" % [keys.size(), str(bad)])


func _test_font() -> void:
	var font := load(FONT_PATH) as FontFile
	check(font != null and String(ProjectSettings.get_setting("gui/theme/custom_font", "")) == FONT_PATH, "Noto Sans Thai Looped is the project font")
	var missing := ""
	for key in rows:
		for column in [0, 1]:
			for character in String(rows[key][column]):
				var code := character.unicode_at(0)
				if code > 32 and not font.has_char(code) and not missing.contains(character):
					missing += character
	check(missing == "", "the bundled font has every character used in en and th [%s]" % missing)


func _settings() -> ConfigFile:
	var config := ConfigFile.new()
	config.load(M55UiKit.settings_file())
	return config


func _test_first_launch() -> void:
	# An old settings file (no language) must load and then show the picker once.
	var old := ConfigFile.new()
	old.set_value("visuals", "combat_effects", false)
	old.set_value("audio", "sound_volume", 0.4)
	old.save(M55UiKit.settings_file())
	M55UiKit.read_settings()
	check(Loc.needs_picker() and not PixelVFX.effects_enabled, "old settings file loads; language is missing")
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames(2)
	menu.run_launch_flow()
	var picker := menu.find_child("LanguagePicker", true, false)
	check(picker != null and menu._page == "language", "first launch shows the language picker")
	var english := picker.find_child("Language_en", true, false) as Button
	var thai := picker.find_child("Language_th", true, false) as Button
	check(english.text == "English" and thai.text == "ภาษาไทย", "each language button is written in its own language")
	thai.pressed.emit()
	await frames(2)
	check(Loc.saved_language() == "th" and Loc.current() == "th", "picking Thai saves and applies it")
	check(_settings().get_value("visuals", "combat_effects", true) == false, "other settings are kept")
	check(menu._page == "intro", "after the picker the intro plays (not yet seen)")
	check(not Loc.needs_picker(), "the picker only appears once")
	var invalid := _settings()
	invalid.set_value(Loc.SECTION, Loc.KEY, "fr")
	invalid.save(M55UiKit.settings_file())
	check(Loc.needs_picker(), "an invalid saved language shows the picker again")
	Loc.set_language("en")
	PixelVFX.effects_enabled = true
	menu.queue_free()
	await frames(1)


func _test_switch_in_menu() -> void:
	MetaProgress.mark_intro_seen()
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames(2)
	check((menu.find_child("PlayButton", true, false) as Button).text == "PLAY", "menu starts in English")
	menu._show_settings()
	var thai := menu.find_child("Language_th", true, false) as Button
	check(thai != null, "Settings has a Language row")
	thai.pressed.emit()
	await frames(2)
	check((menu.find_child("PlayButton", true, false) as Button).text == "เล่น", "switching to Thai updates the menu at once")
	var heading := menu.find_child("Heading", true, false) as Label
	check(heading != null and heading.text == "ตั้งค่า" and menu._page == "settings", "the open Settings page is rebuilt in Thai")
	(menu.find_child("Language_en", true, false) as Button).pressed.emit()
	await frames(2)
	check((menu.find_child("PlayButton", true, false) as Button).text == "PLAY", "switching back to English applies at once")
	menu.queue_free()
	await frames(1)


## Visible texts that still show a raw key or an unfilled placeholder.
func _raw_texts(node: Node, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	var text := ""
	if node is RichTextLabel:
		text = (node as RichTextLabel).get_parsed_text()
	elif node is Label:
		text = (node as Label).text
	elif node is Button:
		text = (node as Button).text
	if text != "" and (raw_key_regex.search(text) != null or text.contains("{") or text.contains("}")):
		out.append("%s: %s" % [node.name, text])
	for child in node.get_children():
		_raw_texts(child, out)


func _scan(scene: Node, where: String, problems: Array) -> void:
	var found := []
	_raw_texts(scene, found)
	for entry in found:
		problems.append("%s -> %s" % [where, entry])


func _test_thai_run() -> void:
	Loc.set_language("th")
	MetaProgress.set_coins_for_test(0)
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames(2)
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression
	var problems := []
	scene.run_state = "select"
	ui.show_character_select()
	_scan(scene, "character select", problems)
	scene.select_character("warrior")
	_scan(scene, "hud", problems)
	ui.show_pause_menu()
	_scan(scene, "pause", problems)
	ui.show_settings()
	_scan(scene, "settings", problems)
	ui.force_close()
	ui.show_inventory()
	_scan(scene, "inventory", problems)
	ui.show_recipes()
	_scan(scene, "recipes", problems)
	ui.force_close()
	var guard := 0
	var screens := {}
	while scene.run_state != "victory" and guard < 40:
		guard += 1
		# v0.8.2: an instant hitless clear is grade S (extra weapon pick); 3 hits = grade A keeps this flow.
		scene.room_hits = 3
		scene.debug_defeat_room_enemies()
		await frames(1)
		screens[ui.mode] = true
		_scan(scene, "room %d %s" % [scene.current_room_index + 1, ui.mode], problems)
		if scene.run_state == "victory":
			break
		if ui.mode == "path":
			ui._select_path(0)
			await frames(1)
			_scan(scene, "after path", problems)
		scene.debug_enter_exit()
		await frames(2)
		_scan(scene, "room %d start" % (scene.current_room_index + 1), problems)
	_scan(scene, "results", problems)
	check(scene.run_state == "victory", "a full run in Thai reaches victory")
	check(screens.has("path"), "the Thai run showed path cards (%s)" % ",".join(screens.keys()))
	check(ui._result_stats.get_parsed_text().contains("ทอง") and ui._result_story.text == Loc.t("story.victory") and Loc.t("story.victory").begins_with("หัวใจ"), "results are in Thai")
	# Other modals the run may not reach.
	scene.run_state = "cleared"
	state.event_id = "gambler"
	state.pending_interaction = "event"
	ui.show_event()
	_scan(scene, "event", problems)
	state.pending_interaction = "rest"
	ui.show_rest()
	_scan(scene, "rest", problems)
	state.pending_interaction = "shop"
	state.reroll_shop()
	ui.show_shop()
	_scan(scene, "shop", problems)
	state.pending_levels = 1
	state.choices = ["damage", "critical_chance", "armor"]
	ui.show_level_choices()
	_scan(scene, "level up", problems)
	state.pending_levels = 0
	ui.force_close()
	check(problems.is_empty(), "no raw keys or placeholders on screen in Thai %s" % str(problems))
	scene.queue_free()
	await frames(1)
