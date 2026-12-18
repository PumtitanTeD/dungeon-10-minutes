extends SceneTree
## v0.7 intro story: slideshow, first-launch only, STORY replay, hero lines, boss intros, results.

const INTRO_SCENE := "res://scenes/menu/intro.tscn"
const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
const BOSS_IDS := ["stone_guardian", "arcane_bishop", "steam_juggernaut", "grove_warden", "temple_colossus", "astral_nexus", "forge_lord", "elder_treant"]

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


func fresh_progress() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MetaProgress.TEST_PATH))
	MetaProgress.load_progress()


func _run() -> void:
	Loc.set_language("en")
	fresh_progress()
	await _test_first_launch_and_skip()
	await _test_tap_and_placeholders()
	await _test_story_button()
	_test_old_save()
	_test_story_data()
	await _test_in_game_story()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_first_launch_and_skip() -> void:
	check(not MetaProgress.intro_seen(), "a new save has not seen the intro")
	# Launch: the menu sends a first-time player to the intro.
	change_scene_to_file(MENU_SCENE)
	await frames(4)
	check(current_scene != null and current_scene.name == "Intro", "first launch plays the intro")
	var intro := current_scene
	var skip := intro.find_child("SkipButton", true, false) as Button
	check(skip != null and skip.text == "SKIP", "SKIP button is shown")
	skip.pressed.emit()
	await create_timer(0.9).timeout
	await frames(3)
	check(current_scene != null and current_scene.name == "MainMenu", "SKIP goes to the main menu")
	check(MetaProgress.intro_seen(), "intro_seen is set")
	MetaProgress.load_progress()
	check(MetaProgress.intro_seen(), "intro_seen is saved and loaded")
	# Next launch goes straight to the menu.
	change_scene_to_file(MENU_SCENE)
	await frames(4)
	check(current_scene.name == "MainMenu" and current_scene._page == "menu", "later launches skip the intro")


func _test_tap_and_placeholders() -> void:
	var intro: Control = (load(INTRO_SCENE) as PackedScene).instantiate()
	root.add_child(intro)
	await frames(2)
	check(intro.panel_index == 0 and intro.typing, "panel 1 starts typing")
	var text := intro.find_child("StoryText", true, false) as RichTextLabel
	check(text.text == Loc.t("intro.panel_1") and text.visible_characters < text.get_total_character_count(), "text appears with a typewriter effect")
	intro.advance()
	check(intro.panel_index == 0 and not intro.typing and text.visible_characters == -1, "first tap finishes the line")
	intro.advance()
	check(intro.panel_index == 1 and intro.typing, "second tap goes to the next panel")
	var panel := intro.find_child("Panel_2", true, false)
	check(panel is TextureRect and not bool(panel.get_meta("placeholder")) and (panel as TextureRect).texture.get_size() == Vector2(1920, 1080), "panel 2 shows the intro art (1920x1080)")
	check((panel as TextureRect).stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED, "art covers the screen, cropping the overflow")
	# A missing art file still works: dark placeholder panel.
	var real_story: StoryText = intro.story
	var no_art := real_story.duplicate() as StoryText
	no_art.intro_art = ["res://assets/story/missing.png"]
	intro.story = no_art
	var placeholder: Control = intro._make_panel(0)
	check(bool(placeholder.get_meta("placeholder")), "placeholder panel works without art")
	placeholder.free()
	intro.story = real_story
	# Two taps per panel: finish the line, then go on.
	for _i in range(4):
		intro.advance()
	check(intro.panel_index == 3 and (intro.find_child("PlaceLine", true, false) as Label).visible, "panel 4 shows the place line")
	for _i in range(4):
		intro.advance()
	check(intro.finished, "after panel 5 the intro ends")
	intro.queue_free()
	await frames(1)


func _test_story_button() -> void:
	change_scene_to_file(MENU_SCENE)
	await frames(4)
	var story := current_scene.find_child("StoryButton", true, false) as Button
	check(story != null and story.text == "STORY", "main menu has a STORY button")
	story.pressed.emit()
	await frames(4)
	check(current_scene != null and current_scene.name == "Intro", "STORY replays the intro")
	current_scene.skip()
	await create_timer(0.9).timeout
	await frames(3)
	check(current_scene.name == "MainMenu", "the replay returns to the menu")


func _test_old_save() -> void:
	var config := ConfigFile.new()
	config.set_value(MetaProgress.SECTION, "version", MetaProgress.VERSION)
	config.set_value(MetaProgress.SECTION, "coins", 77)
	config.save(MetaProgress.TEST_PATH)
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "loaded" and MetaProgress.coins() == 77 and not MetaProgress.intro_seen(), "old save without intro_seen loads and shows the intro once")
	MetaProgress.mark_intro_seen()
	MetaProgress.load_progress()
	check(MetaProgress.intro_seen() and MetaProgress.coins() == 77, "marking the intro keeps the old progress")


func _test_story_data() -> void:
	var story := GameData.story()
	check(story.intro_panels.size() == 5 and story.intro_art.size() == 5, "five intro panels are defined")
	var bosses_ok := true
	for boss_id in BOSS_IDS:
		bosses_ok = bosses_ok and Loc.has_key(story.boss_name(boss_id)) and Loc.has_key(story.boss_line(boss_id))
	check(bosses_ok, "all 8 boss names and lines exist")
	check(Loc.has_key(story.victory_line) and Loc.has_key(story.defeat_line) and Loc.has_key(story.upgrades_subtitle), "victory, defeat and UPGRADES subtitle lines exist")


func _test_in_game_story() -> void:
	MetaProgress.set_coins_for_test(0)
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames(2)
	var ui: M3Interface = scene.m3_interface
	scene.run_state = "select"
	ui.show_character_select()
	# v0.8.2c: the story lines moved from the hero cards to the Training Hall Heroes tab
	# (shown there in EN and TH; checked in tests/v082c_astral_ui_test.gd).
	var story := GameData.story()
	check(ui.options.find_child("HeroCard_warrior", false, false).find_child("HeroStory", true, false) == null and Loc.t(String(story.hero_lines["warrior"])) == "Aldric's grandchild. Wears the red scarf he left behind.", "the Warrior story line is kept (Training Hall), not on the card")
	check(Loc.t(String(story.hero_locked_lines["vine_warden"])) == "Restore the grove shrine to call him home.", "locked Vine Warden keeps the shrine line")
	scene.select_character("warrior")
	scene.clear_enemies()
	# Boss intro: shown at the top, never pauses or blocks touch, then fades.
	ui.show_boss_intro("forge_lord")
	var banner := ui.find_child("BossIntro", true, false) as Control
	check(banner.visible and (banner.find_child("BossName", true, false) as Label).text == "Molten Forge Lord" and (banner.find_child("BossLine", true, false) as Label).text == "\"The Heart wears the face of the Iron King.\"", "boss intro shows name and line")
	check(not paused and banner.mouse_filter == Control.MOUSE_FILTER_IGNORE and banner.get_rect().position.y < 200.0, "boss intro does not pause or block touch")
	await create_timer(GameData.story().boss_intro_time + 0.7).timeout
	check(not banner.visible, "boss intro hides after about 2.5 s")
	# Spawning a boss room shows its intro.
	var boss_room := {"type": DungeonGenerator.ROOM_MINI_BOSS, "theme": "arcane_ruins"}
	scene._spawn_room_enemy(boss_room)
	check(banner.visible and banner.get_meta("boss") == "arcane_bishop", "a Mini Boss spawn shows its intro")
	scene.clear_enemies()
	# Results lines.
	ui.show_results(true)
	check(ui._result_story.text == "The Heart skipped a beat… but it will beat again.", "victory story line")
	ui.show_results(false)
	check(ui._result_story.text == "The Gate spat you back out. The Heart beats on.", "defeat story line")
	scene.queue_free()
	await frames(1)
