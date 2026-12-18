extends SceneTree
## v0.7 art import Batch 4: UI icons on path cards, rewards, currency, level-up, UPGRADES and recipes.

const TEST_SAVE := "user://v07_art_ui_test_progress.cfg"
## Batch 4: 33 icons; Batch 6 (v0.8) adds 16.
const ICON_COUNT := 49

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


func icon(name: String) -> Texture2D:
	# v0.8.5c: the file the game shows (Batch 14 card icon first, else the Batch 4 icon).
	return load(UiIcons.path(name)) as Texture2D


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	_test_files_and_data()
	await _test_run_ui()
	await _test_menu()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_files_and_data() -> void:
	var files := Array(DirAccess.get_files_at(UiIcons.DIR)).filter(func(file: String) -> bool: return file.ends_with(".png"))
	var sized := files.size() == ICON_COUNT
	for file in files:
		var texture := load(UiIcons.DIR + file) as Texture2D
		sized = sized and texture != null and texture.get_size() == Vector2(64, 64)
	check(sized, "%d UI icons at 64x64 in assets/ui/icons" % ICON_COUNT)
	var rooms_ok := true
	for room in GameData.ROOM_TYPES:
		rooms_ok = rooms_ok and icon(UiIcons.room_name(room.id)) != null and (room.reward_icon == "" or icon(room.reward_icon) != null)
	check(rooms_ok and icon(UiIcons.MYSTERY_ROOM) != null, "every room type has a room icon and a valid reward icon")
	var passives_ok := true
	for passive_id in M3Interface.PASSIVE_DETAILS:
		passives_ok = passives_ok and icon(UiIcons.passive_name(passive_id)) != null
	check(passives_ok, "every level-up passive has an icon")
	var meta_ok := true
	for upgrade in GameData.META_UPGRADES:
		meta_ok = meta_ok and icon(UiIcons.meta_name(upgrade)) != null
	check(meta_ok and UiIcons.meta_name(GameData.meta_upgrade("card_regen")) == "meta_unlock_card" and UiIcons.meta_name(GameData.meta_upgrade("hero_vine_warden")) == "meta_hero_unlock", "every UPGRADES item has an icon (cards share one, hero unlock has its own)")
	var source := FileAccess.get_file_as_string("res://scripts/m3_interface.gd")
	check(not source.contains("PASSIVE_ICONS") and not source.contains("icon_text") and not source.contains("Image.create(14, 14"), "glyph icons and the generated skull are removed")
	var rect := UiIcons.rect(UiIcons.COIN, 24)
	check(rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and rect.custom_minimum_size == Vector2(24, 24), "icons display scaled with nearest filtering")
	rect.free()


func _test_run_ui() -> void:
	MetaProgress.set_coins_for_test(0)
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	var ui: M3Interface = scene.m3_interface
	var state: M3RunState = scene.progression

	# Character select: locked hero shows lock and coin icons.
	scene.run_state = "select"
	ui.show_character_select()
	var lock := ui.options.find_child("HeroCard_vine_warden", false, false).find_child("HeroLock", true, false) as RichTextLabel
	check(lock != null and lock.text.contains("lock.png") and lock.text.contains("coin.png"), "locked hero shows lock and coin icons")
	scene.select_character("warrior")
	scene.clear_enemies()

	# HUD gold icon.
	ui.refresh()
	check(ui._gold_icon.visible and ui._gold_icon.texture == icon(UiIcons.GOLD), "HUD gold uses reward_gold")

	# Path cards: room icon, skulls, reward icon; mystery card.
	ui._open("path", "CHOOSE YOUR PATH", "", false, 880, 440)
	check(not ui._gold_icon.visible, "HUD gold icon hides with the rest of the HUD under a modal")
	var combat := ui._path_card({"type": "combat", "skulls": 1, "reward_kind": "upgrade", "weapon_type": "sword"}, 0)
	var elite := ui._path_card({"type": "elite", "skulls": 3, "reward_kind": "weapon"}, 1)
	var mystery := ui._path_card({"type": "shop", "mystery": true}, 2)
	for card in [combat, elite, mystery]:
		ui.options.add_child(card)
	check((combat.find_child("RoomIcon", true, false) as TextureRect).texture == icon("room_combat") and (elite.find_child("RoomIcon", true, false) as TextureRect).texture == icon("room_elite"), "path cards use room_<type> icons")
	check((mystery.find_child("RoomIcon", true, false) as TextureRect).texture == icon(UiIcons.MYSTERY_ROOM) and mystery.find_child("RewardIcon", true, false) == null, "??? card uses room_mystery and hides the reward")
	var skulls := elite.find_child("Skulls", true, false)
	# v0.8.2b: a "Difficulty" label and a 5-slot SkullMeter that draws skull.png.
	var meter := skulls.find_child("SkullMeter", true, false) as SkullMeter
	check(meter != null and meter.filled() == 3 and UiIcons.texture(UiIcons.SKULL) == icon(UiIcons.SKULL) and skulls.find_child("DifficultyLabel", true, false) != null, "skulls use skull.png (5-slot meter, 3 filled)")
	check((combat.find_child("RewardIcon", true, false) as TextureRect).texture == icon(UiIcons.UPGRADE_CARD) and (elite.find_child("RewardIcon", true, false) as TextureRect).texture == icon(UiIcons.WEAPON), "path rewards use reward icons from room data")
	var reward_row := elite.find_child("Reward", true, false) as HBoxContainer
	var reward_icon := elite.find_child("RewardIcon", true, false) as TextureRect
	var reward_label := elite.find_child("RewardText", true, false) as Label
	check(reward_icon.custom_minimum_size == Vector2(32, 32) and SkullMeter.SKULL_PX >= 20.0 and meter.custom_minimum_size.y >= 20.0, "path reward icons are 32 px and skulls draw 22 px (v0.8.2b card layout)")
	check(reward_row.alignment == BoxContainer.ALIGNMENT_CENTER and reward_label.size_flags_horizontal == Control.SIZE_SHRINK_CENTER and reward_icon.get_index() == reward_label.get_index() - 1, "reward icon sits next to its text, centred")
	var rest_card := ui._path_card({"type": "rest", "skulls": 0, "reward_kind": "rest"}, 3)
	var empty_upgrade := ui._path_card({"type": "combat", "skulls": 1, "reward_kind": "upgrade", "weapon_type": ""}, 4)
	check((rest_card.find_child("RewardIcon", true, false) as TextureRect).texture == icon(UiIcons.HEAL) and (empty_upgrade.find_child("RewardIcon", true, false) as TextureRect).texture == icon(UiIcons.GOLD), "rest shows heal; nothing to upgrade shows gold")
	rest_card.free()
	empty_upgrade.free()

	# Room-clear subtitle: gold and coin icons.
	scene.last_room_result = {"type": "combat", "gold": 20, "coins": 5}
	ui._set_info_icons(ui._room_result_text(true))
	check(ui._info_rich.visible and not ui.info_label.visible and ui._info_rich.text.contains("reward_gold.png") and ui._info_rich.text.contains("coin.png") and ui._info_rich.text.contains("+20 Gold"), "room-clear popup shows gold and coin icons")

	# Level-up: passive icons (critical_chance maps to passive_critical).
	state.choices = ["critical_chance", "damage", "armor"]
	state.pending_levels = 1
	ui.show_level_choices()
	var level_icons := []
	for card in ui.options.get_children():
		level_icons.append((card.find_child("PassiveIcon", true, false) as TextureRect).texture)
	check(level_icons == [icon("passive_critical"), icon("passive_damage"), icon("passive_armor")], "level-up cards use passive_<id> icons")
	state.pending_levels = 0
	ui.force_close()

	# Reward popup: weapon icon in the subtitle.
	state.pending_reward = {"type": "bow", "rarity": 2}
	ui.show_weapon_reward()
	check(ui._info_rich.visible and ui._info_rich.text.contains("reward_weapon.png"), "weapon reward popup shows reward_weapon")
	state.pending_reward = {}
	ui.force_close()

	# Recipes: fusion icon on the RECIPES button; badge and FUSE icon once a recipe is ready.
	var recipe: FusionRecipe = GameData.RECIPES[0]
	scene.run_state = "combat"
	state.slots.clear()
	state.add_weapon(recipe.ingredient_a, 0)
	state.add_weapon(recipe.ingredient_b, 0)
	ui.refresh()
	check(not ui._fuse_badge.visible, "no fusion badge while nothing is ready")
	for _i in range(4):
		state.apply_upgrade(recipe.ingredient_a)
		state.apply_upgrade(recipe.ingredient_b)
	ui.refresh()
	check(state.recipe_ready(recipe) and ui._fuse_badge.visible and ui._fuse_badge.texture == icon(UiIcons.FUSION), "ready to fuse badge shows on the WEAPONS button")
	ui.show_inventory()
	var book := ui.options.find_child("RecipeBookButton", true, false) as Button
	check(book != null and book.icon == icon(UiIcons.FUSION), "RECIPES button uses fusion.png")
	ui.show_recipes()
	var row := ui.options.find_child("Recipe_" + recipe.id, true, false)
	check(row != null and (row.find_child("FuseButton", true, false) as Button).icon == icon(UiIcons.FUSION), "ready recipe shows the fusion badge")
	ui.force_close()

	# Results: gold and coin icons, text unchanged.
	ui.show_results(false)
	check(ui._result_stats.text.contains("reward_gold.png") and ui._result_stats.text.contains("coin.png") and ui._result_stats.text.contains("GOLD %d" % state.gold), "results show gold and coin icons")
	scene.queue_free()
	await process_frame


func _test_menu() -> void:
	MetaProgress.set_coins_for_test(100)
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	menu._show_upgrades()
	await process_frame
	var coins := menu.find_child("CoinsLabel", true, false) as RichTextLabel
	check(coins != null and coins.text.contains("coin.png") and coins.text.contains("100"), "UPGRADES coins use coin.png")
	var icons_ok := true
	for upgrade in GameData.META_UPGRADES:
		var row := menu.find_child("Upgrade_" + upgrade.id, true, false)
		icons_ok = icons_ok and row != null and (row.find_child("UpgradeIcon", true, false) as TextureRect).texture == icon(UiIcons.meta_name(upgrade))
	check(icons_ok, "every UPGRADES row shows its meta icon")
	var cheap := menu.find_child("Upgrade_max_hp", true, false).find_child("BuyButton", true, false) as Button
	var dear := menu.find_child("Upgrade_hero_vine_warden", true, false).find_child("BuyButton", true, false) as Button
	check(not cheap.disabled and cheap.icon == icon(UiIcons.COIN), "affordable item shows the coin icon")
	check(dear.disabled and dear.icon == icon(UiIcons.LOCK), "unaffordable item shows the lock icon")
	menu.queue_free()
	await process_frame
