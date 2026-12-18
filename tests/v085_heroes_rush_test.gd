extends SceneTree
## v0.8.5: new Archer frames (runtime atlas), Batch 13 Training Hall skin, per-hero levels
## (+1% HP / +1% damage per level, Lv5 colour skin), save version 3, Boss Rush mode (8 bosses,
## picks between bosses, 20 coins per boss + 100, its own records), 4 modes / 4 record columns.

const TEST_SAVE := "user://v085_test_progress.cfg"
const TOLERANCE := 1.0
const ANIMS := {"idle": 4, "walk": 8, "attack": 8, "dash": 4, "hurt": 4, "death": 8}
const DIRS := ["down", "left", "right", "up"]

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


func settle() -> void:
	await frames(3)
	await create_timer(0.4, true, false, true).timeout
	await frames()


func fresh_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)


func new_scene() -> Node2D:
	var scene: Node2D = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	scene._skip_room_fade = true
	root.add_child(scene)
	await frames()
	return scene


func _screen() -> Rect2:
	return root.get_visible_rect()


func _inside(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(TOLERANCE).encloses(inner)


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


func _check_panel(where: String, panel: Control) -> void:
	await settle()
	var rect := panel.get_global_rect()
	check(_inside(_screen(), rect), "%s: panel fits 960x540 %s" % [where, rect])
	var problems := []
	_escapes(panel, rect, problems)
	check(problems.is_empty(), "%s: content stays inside the panel %s" % [where, str(problems.slice(0, 4))])


func _run() -> void:
	Loc.set_language("en")
	fresh_save()
	_test_archer_frames()
	_test_tuning_keys()
	_test_hero_level_math()
	_test_save_v3()
	await _test_hero_bonus_and_skin()
	await _test_hero_xp_banked()
	_test_rush_generator()
	await _test_rush_heart_clock()
	await _test_boss_rush_run()
	await _test_boss_rush_death_and_records()
	await _test_mode_select()
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _test_hall(language)
		await _test_records_panel(language)
		await _test_rush_pick_screen(language)
	Loc.set_language("en")
	_test_docs()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


# --- 1. Archer frames (Dungeon10_Archer_Frames_FINAL.zip) -----------------------------------------

func _opaque_bottom(path: String) -> int:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null:
		return -1
	var used := image.get_used_rect()
	return used.end.y - 1


func _test_archer_frames() -> void:
	var source := load(PixelAnimator.SOURCE_FRAMES["archer"]) as SpriteFrames
	var counts_ok := source != null and source.get_animation_names().size() == 24
	var total := 0
	var size_ok := true
	var feet_ok := true
	var feet_report := []
	for state_name in ANIMS:
		for dir in DIRS:
			var anim: String = state_name + "_" + dir
			var count := source.get_frame_count(anim) if source != null and source.has_animation(anim) else -1
			counts_ok = counts_ok and count == int(ANIMS[state_name])
			for index in range(maxi(count, 0)):
				total += 1
				var texture := source.get_frame_texture(anim, index)
				size_ok = size_ok and texture.get_size() == Vector2(512, 288)
				if state_name in ["idle", "walk", "attack", "hurt"]:
					var bottom := _opaque_bottom(texture.resource_path)
					if absi(bottom - 255) > 1:
						feet_ok = false
						feet_report.append("%s/%d=%d" % [anim, index, bottom])
	check(counts_ok and total == 144, "Archer source: 24 animations, idle 4 / walk 8 / attack 8 / dash 4 / hurt 4 / death 8 = %d frames" % total)
	check(size_ok, "Archer source frames are 512x288 (same canvas as the Astral Blinker)")
	check(feet_ok, "Archer feet line on y 255 (within 1 px) in idle, walk, attack and hurt %s" % str(feet_report.slice(0, 4)))
	var astral_bottom := _opaque_bottom("res://assets/pixel/m58/astral_blinker/frames/idle_down/00.png")
	check(absi(_opaque_bottom("res://assets/pixel/m58/archer/frames/idle_down/00.png") - astral_bottom) <= 1, "Archer and Astral Blinker share the feet line")
	var runtime := load(PixelAnimator.PRODUCTION_FRAMES["archer"]) as SpriteFrames
	var runtime_total := 0
	for anim in runtime.get_animation_names():
		runtime_total += runtime.get_frame_count(anim)
	check(runtime.get_animation_names().size() == 24 and runtime_total == 144, "Archer runtime set: 24 animations, 144 frames")
	check(is_equal_approx(float(runtime.get_meta("frame_scale", 0.0)), 0.625) and String(runtime.get_meta("source", "")) == PixelAnimator.SOURCE_FRAMES["archer"], "Archer runtime frames are downscaled to 0.625 (hero factor, about 2x on screen)")
	var first := runtime.get_frame_texture("idle_down", 0)
	check(first is AtlasTexture and first.get_size().is_equal_approx(Vector2(320, 180)), "a runtime frame keeps the full canvas through its margin (320x180)")
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/pixel/m58/archer/frames_v07")), "the old Archer frames are kept (frames_v07)")
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	check(String(presets.get_value("preset.0", "exclude_filter", "")).contains("assets/pixel/m58/*/frames_v07/*"), "the old Archer frames are excluded from the APK")


# --- 2. Tuning ---------------------------------------------------------------------------------

func _test_tuning_keys() -> void:
	var missing := []
	for key in ["hero_level.xp_room", "hero_level.xp_boss", "hero_level.xp_win", "hero_level.max_level", "hero_level.xp_base", "hero_level.xp_step", "hero_level.hp_per_level", "hero_level.damage_per_level", "hero_level.skin_level", "mode.boss_rush.coins_per_boss", "mode.boss_rush.clear_bonus", "mode.boss_rush.heal", "mode.boss_rush.heart_clock", "mode.boss_rush.boss_hp", "hero.warrior.skin_hue", "hero.archer.skin_hue", "hero.vine_warden.skin_hue", "hero.astral_blinker.skin_hue"]:
		if not Tuning.has_key(key):
			missing.append(key)
	check(missing.is_empty(), "every v0.8.5 value is a tuning key (missing: %s)" % str(missing))
	var rows := Tuning.read_rows(Tuning.CSV_PATH)
	var in_csv := {}
	for row in rows:
		in_csv[String(row.get("key", ""))] = String(row.get("value", ""))
	var csv_missing := []
	for key in Tuning.keys():
		if (key.begins_with("hero_level.") or key.begins_with("mode.boss_rush.") or key.ends_with(".skin_hue") or key.ends_with(".skin_saturation")) and not in_csv.has(key):
			csv_missing.append(key)
	check(csv_missing.is_empty(), "the new keys are in config/tuning.csv (missing: %s)" % str(csv_missing))
	check(in_csv.get("hero_level.hp_per_level", "") == "0.01" and in_csv.get("hero_level.damage_per_level", "") == "0.01" and in_csv.get("hero_level.skin_level", "") == "5", "owner values: +1% HP and +1% damage per level, colour skin at level 5")
	check(in_csv.get("mode.boss_rush.coins_per_boss", "") == "20" and in_csv.get("mode.boss_rush.clear_bonus", "") == "100", "owner values: Boss Rush 20 coins per boss + 100 for all 8")


# --- 3. Hero levels ----------------------------------------------------------------------------

func _test_hero_level_math() -> void:
	var config := GameData.progress_config()
	check(config.hero_max_level == 10 and config.hero_xp_step_for(1) == 100 and config.hero_xp_step_for(2) == 150 and config.hero_xp_step_for(10) == 550, "level n needs 100 + 50 x (n - 1) XP (100, 150 .. 550)")
	check(config.hero_xp_total(10) == 3250, "level 10 needs 3250 XP in total")
	check(config.hero_level_for(0) == 0 and config.hero_level_for(99) == 0 and config.hero_level_for(100) == 1 and config.hero_level_for(249) == 1 and config.hero_level_for(250) == 2 and config.hero_level_for(3250) == 10 and config.hero_level_for(99999) == 10, "XP to level: 0 -> 0, 100 -> 1, 250 -> 2, 3250 -> 10 (cap)")
	check(config.hero_xp_for_run(12, 2, true) == 220 and config.hero_xp_for_run(3, 0, false) == 30 and config.hero_xp_for_run(8, 8, true) == 330, "run XP: 10 per room, 25 per boss, 50 for a win")


func _write_v2_save() -> void:
	var config := ConfigFile.new()
	config.set_value(MetaProgress.SECTION, "version", 2)
	config.set_value(MetaProgress.SECTION, "coins", 321)
	config.set_value(MetaProgress.SECTION, "unlocked_heroes", PackedStringArray(["vine_warden"]))
	config.set_value(MetaProgress.SECTION, "meta_levels", {"damage": 1})
	config.set_value(MetaProgress.SECTION, "mode_stats", {"normal": {"runs": 4, "wins": 2, "best_time": 300.0, "best_grade": "A"}})
	config.set_value(MetaProgress.SECTION, "results", [{"id": 1, "mode": "normal", "hero": "warrior", "victory": true, "time": 300.0, "floor": 12, "tier": 0, "used_stash_item": {}, "version": "0.8.4-alpha.1", "date": "2026-11-27"}])
	config.set_value(MetaProgress.SECTION, "result_next_id", 2)
	config.save(TEST_SAVE)


func _test_save_v3() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	_write_v2_save()
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "migrated" and MetaProgress.coins() == 321 and MetaProgress.is_hero_unlocked("vine_warden") and MetaProgress.level("damage") == 1, "a version 2 save migrates and keeps coins, unlocks and upgrades")
	check(MetaProgress.top_results("normal").size() == 1 and String(MetaProgress.mode_stats("normal").get("best_grade", "")) == "A", "version 2 records and the best grade survive")
	var all_zero := true
	for hero in GameData.HEROES:
		all_zero = all_zero and MetaProgress.hero_xp(hero.id) == 0 and MetaProgress.hero_level(hero.id) == 0 and not MetaProgress.hero_skin_on(hero.id)
	check(all_zero, "migrated save: every hero at level 0, no colour skin")
	var saved := ConfigFile.new()
	saved.load(TEST_SAVE)
	check(int(saved.get_value(MetaProgress.SECTION, "version", 0)) == 3 and MetaProgress.VERSION == 3, "the save is rewritten as version 3")
	MetaProgress.set_hero_xp_for_test("archer", 420)
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "loaded" and MetaProgress.hero_xp("archer") == 420 and MetaProgress.hero_level("archer") == 2, "hero XP is saved and loaded (420 XP = level 2)")
	var info := MetaProgress.hero_level_info("archer")
	check(int(info.level) == 2 and int(info.into) == 170 and int(info.need) == 200, "level info: level 2, 170 / 200 XP to level 3")
	var future := ConfigFile.new()
	future.set_value(MetaProgress.SECTION, "version", 4)
	future.set_value(MetaProgress.SECTION, "coins", 999)
	future.save(TEST_SAVE)
	MetaProgress.load_progress()
	check(MetaProgress.load_status == "corrupt" and MetaProgress.coins() == 0, "an unknown version starts fresh without crashing")
	fresh_save()


func _test_hero_bonus_and_skin() -> void:
	fresh_save()
	var scene := await new_scene()
	var state: M3RunState = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior", "normal")
	await frames()
	var base_hp: float = scene.player.health.max_health
	var base_damage := state.item_damage(state.slots[0])
	check(state.hero_level == 0 and is_equal_approx(base_hp, GameData.run_config().hero_max_hp), "level 0 warrior: base HP, no bonus")
	var config := GameData.progress_config()
	MetaProgress.set_hero_xp_for_test("warrior", config.hero_xp_total(5))
	check(MetaProgress.hero_level("warrior") == 5 and MetaProgress.hero_skin_unlocked("warrior"), "warrior reaches level 5: colour skin unlocked")
	scene.run_state = "select"
	scene.select_character("warrior", "normal")
	await frames()
	check(state.hero_level == 5 and is_equal_approx(scene.player.health.max_health, base_hp * 1.05), "level 5: +5%% max HP (%.1f)" % scene.player.health.max_health)
	var damage_ratio := state.item_damage(state.slots[0]) / base_damage
	check(is_equal_approx(damage_ratio, 1.05), "level 5: +5%% damage (x%.3f)" % damage_ratio)
	var material := scene.player.pixel_animator.material as ShaderMaterial
	check(material != null and is_zero_approx(float(material.get_shader_parameter("skin_on"))), "the colour skin is off until it is switched on")
	check(MetaProgress.set_hero_skin("warrior", true) and MetaProgress.hero_skin_on("warrior"), "the colour skin switches on")
	check(not MetaProgress.set_hero_skin("archer", true) and not MetaProgress.hero_skin_on("archer"), "a level 0 hero cannot switch the colour skin on")
	scene.run_state = "select"
	scene.select_character("warrior", "normal")
	await frames()
	material = scene.player.pixel_animator.material as ShaderMaterial
	var hero := GameData.hero("warrior")
	check(material != null and is_equal_approx(float(material.get_shader_parameter("skin_on")), 1.0) and is_equal_approx(float(material.get_shader_parameter("skin_hue")), hero.skin_hue) and hero.skin_hue > 0.0, "the run uses the warrior's colour skin (hue %.2f)" % hero.skin_hue)
	MetaProgress.set_hero_xp_for_test("warrior", config.hero_xp_total(10) + 5000)
	scene.run_state = "select"
	scene.select_character("warrior", "normal")
	await frames()
	check(state.hero_level == 10 and is_equal_approx(scene.player.health.max_health, base_hp * 1.1), "level 10 (cap): +10%% max HP (%.1f)" % scene.player.health.max_health)
	scene.queue_free()
	await frames(1)
	fresh_save()


func _test_hero_xp_banked() -> void:
	fresh_save()
	var scene := await new_scene()
	var state: M3RunState = scene.progression
	var ui: M3Interface = scene.m3_interface
	scene.run_state = "select"
	scene.select_character("archer", "normal")
	for _room in range(2):
		scene.debug_defeat_room_enemies()
		await frames(1)
		scene.debug_enter_exit()
		await frames(2)
	var rooms := state.rooms_cleared
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(100000.0)
	await frames(2)
	check(scene.run_state == "defeat" and rooms >= 2, "a Normal run ends after %d rooms" % rooms)
	var expected := GameData.progress_config().hero_xp_for_run(rooms, state.bosses_killed, false)
	check(MetaProgress.hero_xp("archer") == expected and expected == rooms * 10, "a death banks hero XP too (%d XP for %d rooms)" % [MetaProgress.hero_xp("archer"), rooms])
	check(int(scene.hero_xp_result.get("xp", 0)) == expected and ui._result_stats.get_parsed_text().contains("+%d XP" % expected), "results show the hero XP (%s)" % ui._result_stats.get_parsed_text().replace("\n", " / "))
	scene.queue_free()
	await frames(1)


# --- 4. Boss Rush -------------------------------------------------------------------------------

func _test_rush_generator() -> void:
	var rush := GameData.mode("boss_rush")
	check(rush != null and rush.boss_rush and not rush.endless and not rush.extraction, "Boss Rush mode data: no extraction, not Endless")
	var rooms := DungeonGenerator.new(rush).generate(1234)
	var types := []
	var themes := []
	var arenas := true
	for room in rooms:
		types.append(String(room.type))
		themes.append(String(room.theme))
		arenas = arenas and String(room.template) == GameData.arena_id(String(room.theme))
	check(rooms.size() == 8, "Boss Rush has 8 rooms")
	check(types == ["mini_boss", "mini_boss", "mini_boss", "mini_boss", "final_boss", "final_boss", "final_boss", "final_boss"], "the 4 Minis first, then the 4 Finals")
	check(themes == ["stone_ruins", "arcane_ruins", "forged_remnants", "rootbound", "stone_ruins", "arcane_ruins", "forged_remnants", "rootbound"], "theme order: stone, arcane, forged, root (twice)")
	check(arenas, "every boss fights in its theme's arena")
	var other := DungeonGenerator.new(rush).generate(98765)
	check(String(other[0].theme) == "stone_ruins", "the order does not depend on the seed")


## Owner review of 0.8.5-alpha.1: no Heart Clock in Boss Rush (mode.boss_rush.heart_clock = 0).
func _test_rush_heart_clock() -> void:
	check(GameData.mode("boss_rush").heart_clock == 0 and GameData.mode("normal").heart_clock == 1 and GameData.mode("hardcore").heart_clock == 1 and GameData.mode("endless").heart_clock == 1, "Heart Clock: off in Boss Rush, on in the other modes")
	var rows := Tuning.read_rows(Tuning.CSV_PATH)
	var value := ""
	for row in rows:
		if String(row.get("key", "")) == "mode.boss_rush.heart_clock":
			value = String(row.get("value", ""))
	check(value == "0", "config/tuning.csv: mode.boss_rush.heart_clock = 0")
	var difficulty := GameData.difficulty()
	for mode_id in ["boss_rush", "normal"]:
		var scene := await new_scene()
		scene.run_state = "select"
		scene.select_character("warrior", mode_id)
		await frames()
		scene.elapsed_time = 700.0
		var room: Dictionary = scene.get_current_room()
		var boss_room := room.duplicate()
		boss_room["type"] = "mini_boss"
		scene._spawn_room_enemy(boss_room, false)
		await frames()
		var boss: Node = null
		for enemy in scene.get_tree().get_nodes_in_group("enemies"):
			if enemy is BossEnemy:
				boss = enemy
		var hud: HudSkin = scene.m3_interface.hud_skin
		if mode_id == "boss_rush":
			check(is_zero_approx(scene.clock_time()), "Boss Rush at 11:40: the clock reads 0")
			check(boss != null and is_equal_approx(float(boss.hp_mult), scene.enemy_hp_mult(boss_room, true)) and is_equal_approx(float(boss.damage_mult), scene.enemy_damage_mult(boss_room, true)), "Boss Rush: boss HP and damage get no clock growth")
			check(hud == null or (hud.stage == 0 and not hud.frenzy), "Boss Rush: HUD heart at stage 0, no Frenzy")
		else:
			check(scene.clock_time() >= 700.0 and boss != null and is_equal_approx(float(boss.hp_mult), scene.enemy_hp_mult(boss_room, true) * difficulty.clock_hp_mult(700.0)) and difficulty.clock_hp_mult(700.0) > 1.0, "Normal at 11:40: the clock still grows boss HP (x%.2f)" % difficulty.clock_hp_mult(700.0))
			check(hud == null or hud.frenzy, "Normal at 11:40: Heart Frenzy on")
		scene.queue_free()
		await frames(1)


func _test_boss_rush_run() -> void:
	fresh_save()
	var bow_uid := MetaProgress.stash_add("bow", 3)
	MetaProgress.set_bring_next(bow_uid)
	var coins_before := MetaProgress.coins()
	var scene := await new_scene()
	var state: M3RunState = scene.progression
	var ui: M3Interface = scene.m3_interface
	scene.run_state = "select"
	scene.select_character("warrior", "boss_rush", bow_uid)
	check(state.mode.boss_rush and scene.dungeon.size() == 8 and not MetaProgress.stash_item(bow_uid).is_empty() and state.used_stash_item.is_empty(), "Boss Rush takes no stash item (the bow stays in the stash)")
	check(state.slots.size() == 1 and String(state.slots[0].type) == "sword", "Boss Rush starts with the hero's normal loadout")
	check(scene.room_label.text.begins_with("Room 1 / 8"), "HUD: Room 1 / 8 (%s)" % scene.room_label.text)
	var picks_ok := true
	var coins_ok := true
	for index in range(8):
		var expected_type := "mini_boss" if index < 4 else "final_boss"
		check(String(scene.get_current_room().type) == expected_type, "room %d is a %s" % [index + 1, expected_type])
		scene.debug_defeat_room_enemies()
		await frames(1)
		coins_ok = coins_ok and state.coins_earned == 20 * (index + 1) + (100 if index == 7 else 0)
		if index == 7:
			break
		picks_ok = picks_ok and scene.run_state == "cleared" and state.pending_interaction == "rush"
		# The room's grade reward (if any) comes first; the Boss Rush pick follows it.
		while not state.pending_reward.is_empty():
			state.discard_reward()
		match index:
			0:
				scene.player.health.current_health = 20.0
				check(state.rush_heal(scene.player) and is_equal_approx(scene.player.health.current_health, 20.0 + scene.player.health.max_health * 0.35), "heal pick: +35% max HP")
			1:
				check(state.rush_upgrade() and state.card_picks == 1 and not state.card_choices.is_empty(), "upgrade pick: choose 1 upgrade card")
			2:
				check(state.rush_weapon() and state.reward_choices.size() == 3 and int(state.pending_reward.rarity) >= GameData.run_config().boss_weapon_min_rarity, "weapon pick: 1 of 3 weapons at boss rarity")
		check(state.is_boss_choice() and String(state.path_choices[0].type) == String(scene.dungeon[index + 1].type), "room %d: the next card is the next boss" % (index + 1))
		scene.debug_enter_exit()
		await frames(2)
	check(picks_ok, "every boss but the last offers the pick (heal, upgrade, weapon)")
	check(coins_ok, "20 coins per boss, +100 for all 8 (run total %d)" % state.coins_earned)
	check(scene.run_state == "victory" and state.bosses_killed == 8, "beating the 8th boss wins the run")
	check(MetaProgress.coins() == coins_before + 260, "the win banks 8 x 20 + 100 = 260 coins")
	check(not scene.extraction_pending and ui.mode != "extract", "no extraction in Boss Rush")
	var top := MetaProgress.top_results("boss_rush")
	check(not top.is_empty() and int(top[0].bosses) == 8 and String(top[0].hero) == "warrior" and (top[0].used_stash_item as Dictionary).is_empty() and String(top[0].version) == GameData.GAME_VERSION and String(top[0].date) != "", "the Boss Rush result stores bosses, time, hero, used_stash_item, version and date")
	check(MetaProgress.hero_xp("warrior") == 330 and MetaProgress.hero_level("warrior") == 2, "8 bosses and a win: 330 hero XP (level 2)")
	var text := ui._result_stats.get_parsed_text()
	check(text.contains("BOSSES 8 / 8") and text.contains("+330 XP") and text.contains("LV 2!"), "results show bosses and the hero level-up (%s)" % text.replace("\n", " / "))
	check(scene.new_record, "the first Boss Rush result is a new record")
	await create_timer(3.0, true, false, true).timeout
	check(ui._result_stats.visible_characters == -1, "the results text finishes revealing (visible_characters %d)" % ui._result_stats.visible_characters)
	scene.queue_free()
	await frames(1)


func _test_boss_rush_death_and_records() -> void:
	var scene := await new_scene()
	var state: M3RunState = scene.progression
	scene.run_state = "select"
	scene.select_character("archer", "boss_rush")
	for _index in range(3):
		scene.debug_defeat_room_enemies()
		await frames(1)
		scene.debug_enter_exit()
		await frames(2)
	scene.player.health.post_hit_invincibility = 0.0
	scene.player.take_damage(100000.0)
	await frames(2)
	check(scene.run_state == "defeat" and state.bosses_killed == 3, "death ends Boss Rush (3 bosses beaten)")
	var top := MetaProgress.top_results("boss_rush")
	check(top.size() == 2 and int(top[0].bosses) == 8 and int(top[1].bosses) == 3, "Boss Rush board: most bosses first, a loss counts by bosses beaten")
	var stats := MetaProgress.mode_stats("boss_rush")
	check(int(stats.best_bosses) == 8 and int(stats.runs) == 2 and int(stats.wins) == 1, "Boss Rush stats: 2 runs, 1 win, best 8 bosses")
	scene.queue_free()
	await frames(1)


func _test_mode_select() -> void:
	fresh_save()
	MetaProgress.stash_add("whip", 1)
	var scene := await new_scene()
	var ui: M3Interface = scene.m3_interface
	for language in ["en", "th"]:
		Loc.set_language(language)
		scene.run_state = "select"
		ui.show_character_select()
		ui._choose_hero("warrior")
		ui._start_selected_run()
		await settle()
		check(ui.mode == "mode_select" and ui.options.get_child_count() == 4, "[%s] mode select shows 4 cards" % language)
		var panel_rect := ui.panel.get_global_rect()
		var cards_ok := _inside(_screen(), panel_rect)
		for mode_id in GameData.mode_ids():
			var card := ui.options.find_child("ModeCard_" + mode_id, false, false) as Control
			cards_ok = cards_ok and card != null and _inside(panel_rect, card.get_global_rect())
			var desc := card.find_child("ModeDesc", true, false) as Label if card != null else null
			cards_ok = cards_ok and desc != null and desc.get_line_count() <= M3Interface.MODE_DESC_LINES
		check(cards_ok, "[%s] 4 mode cards fit the modal, descriptions within %d lines" % [language, M3Interface.MODE_DESC_LINES])
		ui._choose_mode("boss_rush")
		check(ui._start_button.text == Loc.t("hero.start_run"), "[%s] Boss Rush starts at once even with stash items" % language)
		ui._choose_mode("normal")
		check(ui._start_button.text == Loc.t("mode.next"), "[%s] other modes still go to the stash pick" % language)
	Loc.set_language("en")
	ui._choose_mode("boss_rush")
	var stash_before := MetaProgress.stash()
	ui._start_selected_run()
	await frames(2)
	check(scene.progression.mode.boss_rush and MetaProgress.stash() == stash_before, "START RUN launches Boss Rush and keeps the stash")
	scene.queue_free()
	await frames(1)
	fresh_save()


# --- 5. Training Hall skin, Heroes tab and Records ----------------------------------------------

func _test_hall(language: String) -> void:
	fresh_save()
	MetaProgress.set_coins_for_test(600)
	var config := GameData.progress_config()
	MetaProgress.set_hero_xp_for_test("warrior", config.hero_xp_total(5) + 40)
	MetaProgress.set_hero_xp_for_test("archer", config.hero_xp_total(10))
	MetaProgress.set_hero_skin("warrior", true)
	var missing := []
	for role_name in ["hall_bg", "hall_panel", "hall_tab_active", "hall_tab_inactive", "hall_icon_upgrades", "hall_icon_heroes", "hall_icon_items", "hall_icon_market", "hall_shop_row", "hall_shop_row_owned", "hall_buy_normal", "hall_buy_pressed", "hall_buy_disabled", "hall_coin_plate", "hall_level_bar", "hall_xp_fill", "hall_pip_empty", "hall_pip_full", "hall_market_plate"]:
		if not UiSkin.has_role(role_name):
			missing.append(role_name)
	check(missing.is_empty(), "[%s] all 19 Batch 13 pieces load (missing: %s)" % [language, str(missing)])
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames()
	for tab in ["upgrades", "heroes", "items", "market"]:
		menu._show_upgrades(tab)
		await _check_panel("[%s] hall %s" % [language, tab], menu._panel)
		var backdrop := menu.find_child("HallBackdrop", false, false) as TextureRect
		check(backdrop != null and backdrop.visible and backdrop.texture == UiSkin.texture("hall_bg"), "[%s] hall %s: hall_bg behind the panel" % [language, tab])
		check(menu._panel.get_theme_stylebox("panel") is SkinStyleBox, "[%s] hall %s: hall_panel frame" % [language, tab])
		var tabs_ok := true
		for entry in menu.HALL_TABS:
			var tab_button := menu.find_child("Tab_" + entry[0], true, false) as Button
			var expected := "hall_tab_active" if entry[0] == tab else "hall_tab_inactive"
			tabs_ok = tabs_ok and tab_button != null and String(tab_button.get_meta("ui_skin_role", "")) == expected and tab_button.icon == UiSkin.texture("hall_icon_" + entry[0])
		check(tabs_ok, "[%s] hall %s: tabs use tab_active / tab_inactive and the Batch 13 icons" % [language, tab])
		var plate := menu.find_child("CoinPlate", true, false) as Control
		check(plate != null and plate.find_child("CoinsLabel", true, false) != null and _inside(menu._panel.get_global_rect(), plate.get_global_rect()), "[%s] hall %s: coins on the coin plate" % [language, tab])
	menu._show_upgrades("upgrades")
	await settle()
	var buy := menu.find_child("Upgrade_max_hp", true, false).find_child("BuyButton", true, false) as Button
	var text_color := buy.get_theme_color("font_color")
	check(String(buy.get_meta("ui_skin_role", "")) == "hall_buy_normal" and text_color.get_luminance() < 0.2, "[%s] buy button: gold art with dark text (%s)" % [language, text_color.to_html()])
	var row_frame := menu.find_child("Upgrade_max_hpFrame", true, false) as Control
	check(row_frame != null and String(row_frame.get_meta("ui_skin_role", "")) == "hall_shop_row", "[%s] upgrade rows use shop_row" % language)
	var icon := menu.find_child("Upgrade_max_hp", true, false).find_child("UpgradeIcon", true, false) as Control
	var well_left := row_frame.get_global_rect().position.x + 20.0
	check(icon.get_global_rect().position.x >= well_left - 1.0 and icon.get_global_rect().end.x <= row_frame.get_global_rect().position.x + 68.0, "[%s] the row icon sits in the art's icon well" % language)
	menu._show_upgrades("heroes")
	await settle()
	var warrior := menu.find_child("Hero_warrior", true, false)
	var pips := warrior.find_child("HeroPips", true, false)
	var full := 0
	for pip in pips.get_children():
		if bool(pip.get_meta("full", false)):
			full += 1
	check(pips.get_child_count() == 10 and full == 5, "[%s] warrior: 10 pips, 5 full (level 5)" % language)
	check((warrior.find_child("HeroLevel", true, false) as Label).text == Loc.t("hall.hero_level", {"level": 5}), "[%s] warrior: OWNED / LEVEL 5" % language)
	var bar := warrior.find_child("HeroXpBar", true, false) as Control
	check(bar != null and is_equal_approx(float(bar.get_meta("fraction", -1.0)), 40.0 / 350.0), "[%s] warrior XP bar: 40 / 350 to level 6" % language)
	check((warrior.find_child("HeroXp", true, false) as Label).text == Loc.t("hall.hero_xp", {"into": 40, "need": 350}), "[%s] warrior XP text" % language)
	check((warrior.find_child("HeroBonus", true, false) as Label).text == Loc.t("hall.hero_bonus", {"hp": 5, "dmg": 5}), "[%s] warrior bonus: +5%% HP +5%% damage" % language)
	var skin := warrior.find_child("SkinButton", true, false) as Button
	check(skin != null and not skin.disabled and bool(skin.get_meta("skin_on", false)) and skin.text == Loc.t("hall.skin_on"), "[%s] warrior colour skin: ON" % language)
	var portrait := warrior.find_child("HeroPortrait", true, false) as TextureRect
	check(portrait.material is ShaderMaterial and is_equal_approx(float((portrait.material as ShaderMaterial).get_shader_parameter("skin_on")), 1.0), "[%s] warrior portrait shows the colour skin" % language)
	var archer := menu.find_child("Hero_archer", true, false)
	check((archer.find_child("HeroXp", true, false) as Label).text == Loc.t("hall.hero_max") and is_equal_approx(float(archer.find_child("HeroXpBar", true, false).get_meta("fraction", 0.0)), 1.0), "[%s] archer at level 10: MAX and a full bar" % language)
	var astral := menu.find_child("Hero_astral_blinker", true, false)
	check((astral.find_child("HeroLevel", true, false) as Label).text == Loc.t("hall.hero_locked") and astral.find_child("HeroPips", true, false) == null and astral.find_child("Upgrade_hero_astral_blinker", true, false).find_child("BuyButton", true, false) != null, "[%s] locked hero: LOCKED and its unlock price" % language)
	var vine := menu.find_child("Hero_vine_warden", true, false)
	check(vine.find_child("HeroStory", true, false) != null, "[%s] the story line stays under the hero row" % language)
	check(String(menu.find_child("HeroRowFrame", true, false).get_meta("ui_skin_role", "")) == "hall_shop_row_owned", "[%s] owned heroes use shop_row_owned" % language)
	# Toggle off and on again from the Heroes tab.
	skin.pressed.emit()
	await frames(2)
	check(not MetaProgress.hero_skin_on("warrior"), "[%s] tapping COLOUR ON switches the skin off" % language)
	var level_zero := menu.find_child("Hero_vine_warden", true, false)
	check(level_zero.find_child("SkinButton", true, false) == null, "[%s] a locked hero has no skin button" % language)
	menu._show_upgrades("market")
	await settle()
	var market := menu.find_child("MarketPlate", true, false) as TextureRect
	var locked_text := menu.find_child("MarketLocked", true, false) as Label
	check(market != null and market.texture == UiSkin.texture("hall_market_plate") and locked_text != null and _inside(market.get_global_rect(), locked_text.get_global_rect()), "[%s] market: the locked plate with the v0.9 text inside it" % language)
	menu._show_menu()
	await frames()
	check(not (menu.find_child("HallBackdrop", false, false) as Control).visible, "[%s] the hall backdrop hides on the main menu" % language)
	menu._show_settings()
	await frames()
	check(not (menu.find_child("HallBackdrop", false, false) as Control).visible and not (menu._panel.get_theme_stylebox("panel") is SkinStyleBox), "[%s] other panels keep the old frame" % language)
	menu.queue_free()
	await frames(1)
	fresh_save()


func _test_records_panel(language: String) -> void:
	fresh_save()
	MetaProgress.record_run(20, false, 400.0, {"mode": "boss_rush", "hero": "warrior", "bosses": 5})
	MetaProgress.record_run(260, true, 900.0, {"mode": "boss_rush", "hero": "astral_blinker", "bosses": 8})
	MetaProgress.record_run(10, true, 650.0, {"mode": "normal", "hero": "vine_warden", "floor": 12})
	var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await frames()
	menu._show_records()
	await _check_panel("[%s] records" % language, menu._panel)
	var columns := menu.find_child("RecordColumns", true, false)
	check(columns.get_child_count() == 4 and menu.find_child("Records_boss_rush", true, false) != null, "[%s] Records: 4 columns with Boss Rush" % language)
	var first := (menu.find_child("Records_boss_rush", true, false).find_child("Record_0", true, false).find_child("Value", true, false) as RichTextLabel).get_parsed_text()
	check(first.contains("8 / 8") and first.contains("15:00"), "[%s] Boss Rush row: bosses and time (%s)" % [language, first])
	menu.queue_free()
	await frames(1)
	fresh_save()


func _test_rush_pick_screen(language: String) -> void:
	var scene := await new_scene()
	var state: M3RunState = scene.progression
	var ui: M3Interface = scene.m3_interface
	scene.run_state = "select"
	scene.select_character("warrior", "boss_rush")
	scene.debug_defeat_room_enemies()
	await frames(1)
	state.pending_levels = 0
	state.clear_card_choices()
	state.notices.clear()
	while not state.pending_reward.is_empty():
		state.discard_reward()
	state.pending_interaction = "rush"
	ui.advance_flow()
	await settle()
	check(ui.mode == "rush" and ui.title_label.text == Loc.t("rush.title"), "[%s] between bosses: the Boss Rush pick screen" % language)
	var buttons := ["RushHealButton", "RushUpgradeButton", "RushWeaponButton"]
	var found := true
	for button_name in buttons:
		var button := ui.options.find_child(button_name, true, false) as Button
		found = found and button != null and _inside(ui.panel.get_global_rect(), button.get_global_rect())
	check(found, "[%s] heal, upgrade and weapon buttons inside the modal" % language)
	check(_inside(_screen(), ui.panel.get_global_rect()), "[%s] the pick screen fits 960x540" % language)
	scene.player.health.current_health = 10.0
	(ui.options.find_child("RushHealButton", true, false) as Button).pressed.emit()
	await frames(2)
	check(scene.player.health.current_health > 10.0 and state.pending_interaction == "", "[%s] the heal button heals and closes the pick" % language)
	scene.queue_free()
	await frames(1)


func _test_docs() -> void:
	var agents := FileAccess.get_file_as_string("res://AGENTS.md")
	check(agents.contains("Boss Rush") and agents.contains("colour skin"), "AGENTS.md: Boss Rush and earned colour skins are in scope")
	check(FileAccess.file_exists("res://docs/v085-archetype-art-spec.md"), "the archetype art spec for the artist is in docs")
