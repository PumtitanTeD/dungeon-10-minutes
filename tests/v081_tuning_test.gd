extends SceneTree
## v0.8.1 tuning config (config/tuning.csv): the shipped file is clean (no warnings, every key
## known, every data key listed), overrides reach the data, bad values fall back to defaults
## without a crash, unknown keys are flagged, and the file is exported as-is.
## A wrong value in config/tuning.csv fails "the shipped tuning.csv loads with no warnings".

const TEST_CSV := "user://v081_tuning_test.csv"
const REQUIRED_PREFIXES := [
	"weapon.sword.damage", "weapon.bow.rate", "weapon.staff.range", "weapon.whip.damage",
	"fusion.runeblade.damage", "fusion.storm_edge.blade_count", "fusion.thunder_lash.chain_count", "fusion.vinelash_bow.bounces", "fusion.arcane_barrage.rate", "fusion.chain_blade.range",
	"card.sword.2.value", "card.whip.5.value", "card.staff.5.duration",
	"passive.damage.value", "passive.armor.max_picks", "passive.regen.value", "passive.gold_rush.value",
	"rarity.common.damage_mult", "rarity.divine.weight", "rarity.epic.elite_weight",
	"enemy.bone_knight.hp_mult", "enemy.root_walker.speed_mult", "enemy.base.hp", "boss.stone_guardian.hp", "boss.temple_colossus.hammer_slam.damage", "boss.mini.speed",
	"room.enemy_count_start", "room.spawn_interval_start",
	"mode.hardcore.player_damage", "mode.hardcore.boss_hp", "mode.hardcore.rare_weight", "mode.endless.tier_hp", "mode.endless.enemy_cap", "mode.endless.boss_every",
	"room.combat.gold", "room.elite.coins", "shop.card_price", "shop.heal_price", "stash.sell.common", "meta.damage.price", "meta.damage.effect",
	"hero.base.hp", "hero.base.speed", "hero.base.dash_cooldown", "hero.vine_warden.trait",
	"exp.base", "exp.growth",
	"fx.hit.shake_px", "fx.hit.shake_time", "fx.hit.flash_time", "fx.hit.vignette_strength", "fx.levelup.freeze_time",
	"fx.room_clear.slowmo_time", "fx.room_clear.banner_time", "fx.card.stagger", "fx.card.pick_time", "fx.panel.open_time", "fx.tap_lock",
]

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


func _run() -> void:
	_test_shipped_file()
	_test_coverage()
	_test_override_and_restore()
	_test_bad_values()
	_test_formats()
	_test_enemy_tuning()
	_test_export_settings()
	Tuning.load_from(Tuning.CSV_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CSV))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _write(lines: Array, bom := false) -> void:
	var file := FileAccess.open(TEST_CSV, FileAccess.WRITE)
	if bom:
		file.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	file.store_string("\n".join(lines) + "\n")
	file.close()


func _test_shipped_file() -> void:
	var report := Tuning.load_from(Tuning.CSV_PATH)
	for warning in report.warnings:
		print("  tuning warning: ", warning)
	check(report.warnings.is_empty(), "the shipped tuning.csv loads with no warnings (no bad numbers, no out-of-range values, no unknown or duplicate keys)")
	check(report.unknown.is_empty(), "every key in tuning.csv is a known override key")
	var rows := Tuning.read_rows(Tuning.CSV_PATH)
	var header_ok := false
	var file := FileAccess.open(Tuning.CSV_PATH, FileAccess.READ)
	if file != null:
		var header := file.get_csv_line()
		var names: Array[String] = []
		for cell in header:
			names.append(String(cell).replace("﻿", "").strip_edges())
		header_ok = names == ["key", "value", "min", "max", "description_th", "description_en"]
	check(header_ok, "columns are key,value,min,max,description_th,description_en")
	var thai_ok := true
	var min_max_ok := true
	for row in rows:
		var th := String(row.get("description_th", ""))
		var has_thai := false
		for index in range(th.length()):
			var code := th.unicode_at(index)
			if code >= 0x0E00 and code <= 0x0E7F:
				has_thai = true
				break
		if not has_thai or String(row.get("description_en", "")).strip_edges() == "":
			thai_ok = false
			print("  missing description: ", row.get("key", ""))
		if not String(row.get("min", "")).is_valid_float() or not String(row.get("max", "")).is_valid_float():
			min_max_ok = false
	check(thai_ok, "every row has a Thai and an English description")
	check(min_max_ok, "every row has numeric min and max")
	check(report.applied.size() == rows.size(), "every row was applied (%d rows)" % rows.size())


func _test_coverage() -> void:
	var csv_keys := {}
	for row in Tuning.read_rows(Tuning.CSV_PATH):
		csv_keys[String(row.get("key", ""))] = true
	var missing: Array[String] = []
	for key in Tuning.keys():
		if not csv_keys.has(key):
			missing.append(key)
	check(missing.is_empty(), "every override key exists in tuning.csv (missing: %s)" % ", ".join(missing))
	var required_missing: Array[String] = []
	for key in REQUIRED_PREFIXES:
		if not Tuning.has_key(key):
			required_missing.append(key)
	check(required_missing.is_empty(), "spec groups are covered: weapons, fusions, cards, passives, rarity, enemies, modes, economy, hero, EXP, effects (missing: %s)" % ", ".join(required_missing))
	var cards := 0
	for card in GameData.UPGRADE_CARDS:
		if Tuning.has_key("card.%s.%d.value" % [card.weapon_type, card.level]):
			cards += 1
	check(cards == 16, "all 16 weapon card values are in the config")
	var passives_ok := true
	for passive in M3RunState.PASSIVES + M3RunState.UNLOCKABLE_PASSIVES:
		passives_ok = passives_ok and Tuning.has_key("passive.%s.value" % passive) and Tuning.has_key("passive.%s.max_picks" % passive)
	check(passives_ok, "every level-up passive has an effect and a max picks value")
	var enemies_ok := true
	for enemy_type in EnemyTuning.ENEMY_TYPES:
		for stat in ["hp_mult", "damage_mult", "speed_mult"]:
			enemies_ok = enemies_ok and Tuning.has_key("enemy.%s.%s" % [enemy_type, stat])
	check(enemies_ok, "every enemy type has HP, damage and speed multipliers")


func _test_override_and_restore() -> void:
	var sword_default: float = GameData.weapon("sword").base_damage
	var growth_default: float = GameData.run_config().exp_growth
	var caps_default: int = int(GameData.run_config().passive_caps.damage)
	var sell_default: int = GameData.progress_config().sell_prices[0]
	var hp_mult_default: float = float(GameData.enemy_tuning().type_hp_mult.get("bone_knight", 1.0))
	_write(["key,value,min,max,description_th,description_en", "weapon.sword.damage,99,0.1,1000,ทดสอบ,test", "exp.growth,1.5,1,5,ทดสอบ,test", "passive.damage.max_picks,9,0,100,ทดสอบ,test", "stash.sell.common,7,0,1000000,ทดสอบ,test", "enemy.bone_knight.hp_mult,2,0.05,100,ทดสอบ,test", "fx.levelup.freeze_time,0.9,0,5,ทดสอบ,test"])
	var report := Tuning.load_from(TEST_CSV)
	check(report.warnings.is_empty() and report.applied.size() == 6, "a valid override file loads without warnings")
	check(is_equal_approx(GameData.weapon("sword").base_damage, 99.0), "weapon.sword.damage overrides the Sword resource")
	check(is_equal_approx(GameData.run_config().exp_growth, 1.5) and M3RunState.exp_needed(2) == 30, "exp.growth overrides the EXP curve")
	check(int(GameData.run_config().passive_caps.damage) == 9, "passive max picks override a dictionary value")
	check(GameData.progress_config().sell_prices[0] == 7, "stash sell price overrides a packed array value")
	check(is_equal_approx(float(GameData.enemy_tuning().type_hp_mult.bone_knight), 2.0), "enemy type multiplier override applies")
	check(is_equal_approx(GameData.run_config().levelup_freeze_time, 0.9), "effect timing override applies")
	var state := M3RunState.new()
	check(int(state.passive_caps.damage) == 9, "a new run state copies the overridden values")
	state.free()
	Tuning.restore_defaults()
	check(is_equal_approx(GameData.weapon("sword").base_damage, sword_default) and is_equal_approx(GameData.run_config().exp_growth, growth_default) and int(GameData.run_config().passive_caps.damage) == caps_default and GameData.progress_config().sell_prices[0] == sell_default and is_equal_approx(float(GameData.enemy_tuning().type_hp_mult.get("bone_knight", 1.0)), hp_mult_default), "restoring puts every .tres default back")
	# The .tres files on disk are never changed by an override.
	var on_disk := ResourceLoader.load("res://data/weapons/sword.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as WeaponDefinition
	check(on_disk != null and is_equal_approx(on_disk.base_damage, 12.0), "sword.tres on disk keeps its default (12)")


func _test_bad_values() -> void:
	var sword_default: float = GameData.weapon("sword").base_damage
	var rate_default: float = GameData.weapon("bow").attacks_per_second
	var gold_default: int = GameData.room_type("combat").gold
	_write(["key,value,min,max,description_th,description_en", "weapon.sword.damage,abc,0.1,1000,x,x", "weapon.bow.rate,-3,0.05,20,x,x", "room.combat.gold,999999,0,1000,x,x", "weapon.laser.damage,5,0,10,x,x", "weapon.staff.range,150,10,1500,x,x", "weapon.staff.range,200,10,1500,x,x", "exp.base,,1,100000,x,x"])
	var report := Tuning.load_from(TEST_CSV)
	check(is_equal_approx(GameData.weapon("sword").base_damage, sword_default), "a value that is not a number keeps the default")
	check(is_equal_approx(GameData.weapon("bow").attacks_per_second, rate_default), "a value below min keeps the default")
	check(GameData.room_type("combat").gold == gold_default, "a value above max keeps the default")
	check(report.unknown.has("weapon.laser.damage"), "an unknown key is flagged")
	check(is_equal_approx(GameData.weapon("staff").attack_range, 150.0), "a duplicate key keeps the first value")
	check(report.warnings.size() == 6, "each bad row logs one warning (%d)" % report.warnings.size())
	_write(["key,value,min,max,description_th,description_en", "exp.growth,7,1,10,x,x"])
	Tuning.load_from(TEST_CSV)
	check(is_equal_approx(GameData.run_config().exp_growth, 7.0), "min/max come from the CSV columns")
	var missing := Tuning.load_from("user://does_not_exist.csv")
	check(missing.warnings.size() == 1 and is_equal_approx(GameData.weapon("sword").base_damage, sword_default), "a missing file logs a warning and keeps every default")
	_write(["value,key", "1,2"])
	var bad_header := Tuning.load_from(TEST_CSV)
	check(bad_header.applied.is_empty() and bad_header.warnings.size() >= 1, "a file without a key column is read as nothing (warning only)")
	Tuning.restore_defaults()


func _test_formats() -> void:
	_write(["key,value,min,max,description_th,description_en", "weapon.whip.damage,13,0.1,1000,\"ดาเมจ, แส้\",\"whip, damage\""], true)
	var report := Tuning.load_from(TEST_CSV)
	check(report.warnings.is_empty() and is_equal_approx(GameData.weapon("whip").base_damage, 13.0), "Excel CSV UTF-8 (BOM, quoted commas) loads")
	_write(["key;value;min;max;description_th;description_en", "weapon.whip.damage;14;0.1;1000;x;x"])
	report = Tuning.load_from(TEST_CSV)
	check(report.warnings.is_empty() and is_equal_approx(GameData.weapon("whip").base_damage, 14.0), "a semicolon CSV (some Excel locales) loads")
	_write(["key,value,min,max,description_th,description_en", "passive.damage.max_picks,3.6,0,100,x,x"])
	Tuning.load_from(TEST_CSV)
	check(GameData.run_config().passive_caps.damage is int and int(GameData.run_config().passive_caps.damage) == 4, "whole-number values are rounded")
	Tuning.restore_defaults()


func _test_enemy_tuning() -> void:
	var scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	var plain := scene.instantiate()
	root.add_child(plain)
	var base_hp: float = plain.health.max_health
	var base_speed: float = plain.move_speed
	plain.queue_free()
	_write(["key,value,min,max,description_th,description_en", "enemy.bone_knight.hp_mult,2,0.05,100,x,x", "enemy.base.speed,46,0,2000,x,x", "boss.stone_guardian.hp,300,1,1000000,x,x"])
	Tuning.load_from(TEST_CSV)
	var tuned := scene.instantiate()
	tuned.visual_type = "bone_knight"
	root.add_child(tuned)
	check(is_equal_approx(tuned.health.max_health, base_hp * 2.0) and is_equal_approx(tuned.move_speed, base_speed * 0.5), "enemy HP multiplier and base speed reach a spawned enemy")
	tuned.queue_free()
	var boss := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate()
	boss.boss_kind = "mini"
	root.add_child(boss)
	check(is_equal_approx(boss.health.max_health, 300.0), "boss HP comes from the tuning")
	boss.queue_free()
	Tuning.restore_defaults()
	var again := scene.instantiate()
	root.add_child(again)
	check(is_equal_approx(again.health.max_health, base_hp), "defaults leave enemy stats unchanged")
	again.queue_free()


func _test_export_settings() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	check(String(presets.get_value("preset.0", "include_filter", "")).contains("config/tuning.csv"), "the Android export includes config/tuning.csv")
	var import_file := ConfigFile.new()
	var loaded := import_file.load("res://config/tuning.csv.import")
	check(loaded == OK and String(import_file.get_value("remap", "importer", "")) == "keep", "tuning.csv is kept as a plain file (not imported as a translation)")
	check(FileAccess.file_exists("res://docs/tuning-guide.md"), "the Thai tuning guide exists")
