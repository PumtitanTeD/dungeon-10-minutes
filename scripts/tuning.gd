class_name Tuning
extends RefCounted
## v0.8.1 tuning config. config/tuning.csv (columns key,value,min,max,description_th,description_en)
## overrides matching data values at startup. The .tres files stay the defaults.
## A wrong row (not a number, outside min/max, unknown key, duplicate) never crashes the game:
## it logs a warning and the default stays. tests/v081_tuning_test.gd fails on any warning.
## tools/tuning_export.gd writes the CSV from the registry below (defaults + descriptions).

const CSV_PATH := "res://config/tuning.csv"
const COLUMNS := ["key", "value", "min", "max", "description_th", "description_en"]
const RARITY_IDS := ["common", "uncommon", "rare", "epic", "legendary", "mythic", "divine"]
const RARITY_TH := ["ธรรมดา", "ดี", "หายาก", "มหากาพย์", "ตำนาน", "ปรัมปรา", "เทพ"]
const WEAPON_TH := {"sword": "ดาบ", "bow": "ธนู", "staff": "ไม้เท้า", "whip": "แส้เถาวัลย์"}
const PASSIVE_TH := {"damage": "พลังโจมตี", "attack_speed": "ความเร็วโจมตี", "max_hp": "HP สูงสุด", "move_speed": "ความเร็วเดิน", "critical_chance": "โอกาสคริติคอล", "regen": "ฟื้นฟู HP", "gold_rush": "ทองเพิ่ม", "armor": "เกราะ"}
const ROOM_TH := {"combat": "ต่อสู้", "elite": "ศัตรูชั้นยอด", "challenge": "ท้าทาย", "treasure": "สมบัติ", "shop": "ร้านค้า", "rest": "พักผ่อน", "event": "เหตุการณ์", "mini_boss": "มินิบอส", "final_boss": "บอสใหญ่"}
const MODE_TH := {"normal": "ปกติ", "hardcore": "ฮาร์ดคอร์", "endless": "ไม่สิ้นสุด", "boss_rush": "บอสรัช"}
const HERO_TH := {"warrior": "นักรบ", "archer": "นักธนู", "vine_warden": "ผู้พิทักษ์เถาวัลย์", "astral_blinker": "นักเวทดวงดาว"}

static var _entries: Array[Dictionary] = []
static var _by_key: Dictionary = {}
static var _defaults: Dictionary = {}
static var _loaded := false
## Last load: {"path", "applied": {key: value}, "warnings": [String], "unknown": [key]}.
static var last_report: Dictionary = {}


## Loads config/tuning.csv once per process (menu, game scene and run state call this).
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_from(CSV_PATH)


## Restores every default, then applies the CSV at `path`. Returns the report.
static func load_from(path: String) -> Dictionary:
	_loaded = true
	_capture_defaults()
	restore_defaults()
	var report := {"path": path, "applied": {}, "warnings": [], "unknown": []}
	last_report = report
	var rows := read_rows(path, report)
	var seen := {}
	for row in rows:
		var key := String(row.get("key", "")).strip_edges()
		if key == "" or key.begins_with("#"):
			continue
		var line := int(row.get("_line", 0))
		if seen.has(key):
			_warn(report, "line %d: duplicate key '%s' (the first one is used)" % [line, key])
			continue
		seen[key] = true
		if not _by_key.has(key):
			report.unknown.append(key)
			_warn(report, "line %d: unknown key '%s'" % [line, key])
			continue
		var entry: Dictionary = _by_key[key]
		var text := String(row.get("value", "")).strip_edges()
		if not text.is_valid_float():
			_warn(report, "line %d: '%s' value '%s' is not a number (default %s kept)" % [line, key, text, str(_defaults[key])])
			continue
		var value := text.to_float()
		var low := _bound(row.get("min", ""), float(entry.min))
		var high := _bound(row.get("max", ""), float(entry.max))
		if value < low or value > high:
			_warn(report, "line %d: '%s' value %s is outside %s..%s (default %s kept)" % [line, key, text, str(low), str(high), str(_defaults[key])])
			continue
		_set_value(entry, value)
		report.applied[key] = value
	for warning in report.warnings:
		push_warning("Tuning: " + String(warning))
	return report


## Reads the CSV into row dictionaries keyed by column name. Missing file = warning, no rows.
## Excel "CSV UTF-8" adds a BOM; some Excel locales save with ';' — both are accepted.
static func read_rows(path: String, report: Dictionary = {}) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		_warn(report, "file not found: %s (defaults used)" % path)
		return rows
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_warn(report, "cannot open %s (defaults used)" % path)
		return rows
	var first_line := file.get_line()
	var delimiter := ";" if first_line.count(";") > first_line.count(",") else ","
	file.seek(0)
	var header := file.get_csv_line(delimiter)
	var columns: Array[String] = []
	for cell in header:
		columns.append(String(cell).replace("﻿", "").strip_edges().to_lower())
	for required in ["key", "value"]:
		if not columns.has(required):
			_warn(report, "header must have '%s' (found: %s)" % [required, ", ".join(columns)])
			return rows
	var line := 1
	while not file.eof_reached():
		var cells := file.get_csv_line(delimiter)
		line += 1
		if cells.size() == 1 and String(cells[0]).strip_edges() == "":
			continue
		var row := {"_line": line}
		for index in range(mini(cells.size(), columns.size())):
			row[columns[index]] = String(cells[index])
		rows.append(row)
	return rows


## Puts every tuned value back to its .tres / code default.
static func restore_defaults() -> void:
	_capture_defaults()
	for entry in _entries:
		_set_value(entry, _defaults[entry.key])


static func keys() -> Array[String]:
	_build()
	var result: Array[String] = []
	for entry in _entries:
		result.append(String(entry.key))
	return result


static func has_key(key: String) -> bool:
	_build()
	return _by_key.has(key)


static func entry(key: String) -> Dictionary:
	_build()
	return _by_key.get(key, {})


static func default_value(key: String) -> Variant:
	_capture_defaults()
	return _defaults.get(key)


static func current_value(key: String) -> Variant:
	_build()
	return _get_value(_by_key[key]) if _by_key.has(key) else null


## CSV text with the default value of every key (tools/tuning_export.gd).
static func export_csv() -> String:
	_capture_defaults()
	var lines: Array[String] = [",".join(COLUMNS)]
	for entry in _entries:
		var cells := [entry.key, _number(_defaults[entry.key]), _number(entry.min), _number(entry.max), entry.th, entry.en]
		var quoted: Array[String] = []
		for cell in cells:
			quoted.append(_csv_cell(String(cell)))
		lines.append(",".join(quoted))
	return "\n".join(lines) + "\n"


# --- internals ------------------------------------------------------------------------

static func _warn(report: Dictionary, message: String) -> void:
	if report.has("warnings"):
		report.warnings.append(message)


static func _bound(text: Variant, fallback: float) -> float:
	var value := String(text).strip_edges()
	return value.to_float() if value.is_valid_float() else fallback


static func _number(value: Variant) -> String:
	if value is int:
		return str(value)
	var number := float(value)
	if is_equal_approx(number, roundf(number)) and absf(number) < 1.0e9:
		return str(int(roundf(number)))
	return String.num(number, 4)


static func _csv_cell(text: String) -> String:
	if text.contains(",") or text.contains("\"") or text.contains("\n"):
		return "\"" + text.replace("\"", "\"\"") + "\""
	return text


static func _capture_defaults() -> void:
	_build()
	if not _defaults.is_empty():
		return
	for entry in _entries:
		_defaults[entry.key] = _get_value(entry)


static func _get_value(entry: Dictionary) -> Variant:
	var holder: Variant = entry.target.get(entry.property)
	if entry.sub == null:
		return holder
	if holder is Dictionary:
		return holder.get(entry.sub, entry.get("fallback", 1.0))
	return holder[int(entry.sub)]


static func _set_value(entry: Dictionary, value: Variant) -> void:
	var typed: Variant = value
	if bool(entry.is_int):
		typed = int(roundf(float(value)))
	else:
		typed = float(value)
	if entry.sub == null:
		entry.target.set(entry.property, typed)
		return
	var holder: Variant = entry.target.get(entry.property)
	if holder is Dictionary:
		holder[entry.sub] = typed
		return
	holder[int(entry.sub)] = typed
	entry.target.set(entry.property, holder)


## One tunable value. min/max are the defaults for the CSV columns.
static func _add(key: String, target: Object, property: String, sub: Variant, low: float, high: float, en: String, th: String, is_int := false) -> void:
	var value: Variant = target.get(property)
	if sub != null and value is Dictionary:
		value = value.get(sub, 1.0)
	elif sub != null:
		value = value[int(sub)]
	var item := {"key": key, "target": target, "property": property, "sub": sub, "min": low, "max": high, "en": en, "th": th, "is_int": is_int or value is int}
	_entries.append(item)
	_by_key[key] = item


static func _build() -> void:
	if not _entries.is_empty():
		return
	var config := GameData.run_config()
	var enemies := GameData.enemy_tuning()
	var progress := GameData.progress_config()
	# Weapons
	for weapon in GameData.WEAPONS:
		var id: String = weapon.weapon_type
		var th: String = WEAPON_TH.get(id, id)
		_add("weapon.%s.damage" % id, weapon, "base_damage", null, 0.1, 1000, "%s base damage per hit (HP)" % id.capitalize(), "ดาเมจพื้นฐานของ%s ต่อการโจมตี 1 ครั้ง (หน่วย: HP)" % th)
		_add("weapon.%s.rate" % id, weapon, "attacks_per_second", null, 0.05, 20, "%s attacks per second" % id.capitalize(), "%s โจมตีกี่ครั้งต่อวินาที (ครั้ง/วินาที)" % th)
		_add("weapon.%s.range" % id, weapon, "attack_range", null, 10, 1500, "%s range (px)" % id.capitalize(), "ระยะโจมตีของ%s (หน่วย: px)" % th)
		_add("weapon.%s.price" % id, weapon, "gold_price", null, 0, 100000, "%s price in the shop (Gold)" % id.capitalize(), "ราคา%sในร้านค้า (หน่วย: Gold)" % th)
	# Fusion weapons
	var param_text := {
		"blast_radius": ["blast radius (px)", "รัศมีระเบิด (px)"],
		"projectile_speed": ["projectile speed (px/s)", "ความเร็วกระสุน (px/วินาที)"],
		"wave_travel": ["wave travel distance (px)", "ระยะที่คลื่นพุ่งไป (px)"],
		"wave_speed": ["wave speed (px/s)", "ความเร็วคลื่น (px/วินาที)"],
		"swing_width": ["swing width (px)", "ความกว้างของการฟัน (px)"],
		"blade_count": ["blades per attack", "จำนวนใบมีดต่อการโจมตี (ใบ)"],
		"spread_deg": ["spread angle (degrees)", "มุมกระจาย (องศา)"],
		"blade_range": ["blade range (px)", "ระยะใบมีด (px)"],
		"pierce": ["enemies a shot passes through", "ทะลุศัตรูได้กี่ตัว (ตัว)"],
		"blade_speed": ["blade speed (px/s)", "ความเร็วใบมีด (px/วินาที)"],
		"chain_count": ["chain jumps", "สายฟ้ากระโดดกี่ครั้ง (ครั้ง)"],
		"chain_radius": ["chain jump radius (px)", "ระยะกระโดดของสายฟ้า (px)"],
		"chain_ratio": ["damage kept per jump (0.7 = 70%)", "ดาเมจที่เหลือต่อการกระโดด (0.7 = 70%)"],
		"line_width": ["lash width (px)", "ความกว้างของแส้ (px)"],
		"bounces": ["bounces", "เด้งกี่ครั้ง (ครั้ง)"],
		"bounce_radius": ["bounce radius (px)", "ระยะเด้ง (px)"],
		"lifesteal": ["lifesteal (0.03 = 3% of damage)", "ดูดเลือด (0.03 = 3% ของดาเมจ)"],
	}
	for recipe in GameData.RECIPES:
		var id: String = recipe.id
		_add("fusion.%s.damage" % id, recipe, "base_damage", null, 0.1, 1000, "%s base damage per hit (HP)" % id, "ดาเมจพื้นฐานของอาวุธฟิวชัน %s ต่อการโจมตี (HP)" % id)
		_add("fusion.%s.rate" % id, recipe, "attacks_per_second", null, 0.05, 20, "%s attacks per second" % id, "%s โจมตีกี่ครั้งต่อวินาที" % id)
		_add("fusion.%s.range" % id, recipe, "attack_range", null, 10, 1500, "%s range (px)" % id, "ระยะโจมตีของ %s (px)" % id)
		var param_keys: Array = recipe.params.keys()
		param_keys.sort()
		for param in param_keys:
			var text: Array = param_text.get(param, [String(param), String(param)])
			_add("fusion.%s.%s" % [id, param], recipe, "params", param, 0, 10000, "%s %s" % [id, text[0]], "%s: %s" % [id, text[1]])
	# Weapon upgrade cards
	var stat_text := {
		"damage": ["damage bonus (0.2 = +20%)", "โบนัสดาเมจ (0.2 = +20%)"],
		"attack_speed": ["attack speed bonus (0.2 = +20%)", "โบนัสความเร็วโจมตี (0.2 = +20%)"],
		"area": ["area bonus (0.25 = +25%)", "โบนัสพื้นที่โจมตี (0.25 = +25%)"],
		"reach": ["range bonus (0.25 = +25%)", "โบนัสระยะ (0.25 = +25%)"],
		"projectiles": ["extra arrows", "ลูกธนูเพิ่ม (ลูก)"],
		"lifesteal": ["lifesteal (0.03 = 3% of damage)", "ดูดเลือด (0.03 = 3% ของดาเมจ)"],
		"pierce": ["enemies an arrow passes through", "ลูกธนูทะลุศัตรูได้กี่ตัว (ตัว)"],
		"double_swing": ["second swing (1 = on)", "ฟันซ้ำครั้งที่สอง (1 = เปิด)"],
		"burn": ["burn damage per tick (0.25 = 25% of hit)", "ดาเมจไฟต่อครั้ง (0.25 = 25% ของดาเมจ)"],
		"front_back": ["hit front and back (1 = on)", "ฟาดหน้าและหลัง (1 = เปิด)"],
	}
	var card_param_text := {
		"spread_deg": ["arrow spread (degrees)", "มุมกระจายลูกธนู (องศา)"],
		"duration": ["burn time (seconds)", "เวลาไฟลุก (วินาที)"],
		"tick": ["seconds between burn hits", "ไฟลุกทุกกี่วินาที (วินาที)"],
		"delay": ["delay before the second swing (seconds)", "เวลาก่อนฟันครั้งที่สอง (วินาที)"],
	}
	for card in GameData.UPGRADE_CARDS:
		var prefix := "card.%s.%d" % [card.weapon_type, card.level]
		var th_name: String = WEAPON_TH.get(card.weapon_type, card.weapon_type)
		var text: Array = stat_text.get(card.stat, [card.stat, card.stat])
		_add(prefix + ".value", card, "amount", null, 0, 100, "%s Lv%d card: %s" % [card.weapon_type.capitalize(), card.level, text[0]], "การ์ด%s Lv%d: %s" % [th_name, card.level, text[1]])
		var params: Array = card.params.keys()
		params.sort()
		for param in params:
			var param_label: Array = card_param_text.get(param, [String(param), String(param)])
			_add("%s.%s" % [prefix, param], card, "params", param, 0, 1000, "%s Lv%d card: %s" % [card.weapon_type.capitalize(), card.level, param_label[0]], "การ์ด%s Lv%d: %s" % [th_name, card.level, param_label[1]])
	# Level-up passives
	var passives := [
		["damage", "passive_damage", 0, 5, "damage per pick (0.12 = +12%)", "ดาเมจเพิ่มต่อการเลือก 1 ครั้ง (0.12 = +12%)"],
		["attack_speed", "passive_attack_speed", 0, 5, "attack speed per pick (0.1 = +10%)", "ความเร็วโจมตีเพิ่มต่อครั้ง (0.1 = +10%)"],
		["max_hp", "passive_max_hp", 0, 1000, "max HP per pick (HP)", "HP สูงสุดเพิ่มต่อครั้ง (หน่วย: HP)"],
		["move_speed", "passive_move_speed", 0, 5, "move speed per pick (0.08 = +8%)", "ความเร็วเดินเพิ่มต่อครั้ง (0.08 = +8%)"],
		["critical_chance", "passive_crit_chance", 0, 1, "crit chance per pick (0.05 = +5%)", "โอกาสคริติคอลเพิ่มต่อครั้ง (0.05 = +5%)"],
		["regen", "passive_regen", 0, 1, "HP regen per pick, per 3 s tick (0.01 = 1% max HP)", "ฟื้น HP เพิ่มต่อครั้ง ทุก 3 วินาที (0.01 = 1% ของ HP สูงสุด)"],
		["gold_rush", "passive_gold_rush", 0, 10, "gold gain per pick (0.15 = +15%)", "ทองที่ได้เพิ่มต่อครั้ง (0.15 = +15%)"],
		["armor", "passive_armor", 0, 1, "damage taken reduction per pick (0.06 = -6%)", "ลดดาเมจที่โดนต่อครั้ง (0.06 = -6%)"],
	]
	for passive in passives:
		var th_name: String = PASSIVE_TH[passive[0]]
		_add("passive.%s.value" % passive[0], config, passive[1], null, passive[2], passive[3], "%s passive: %s" % [passive[0], passive[4]], "การ์ด%s: %s" % [th_name, passive[5]])
		_add("passive.%s.max_picks" % passive[0], config, "passive_caps", passive[0], 0, 100, "%s passive: max picks per run" % passive[0], "การ์ด%s: เลือกได้สูงสุดกี่ครั้งต่อรอบ (ครั้ง)" % th_name, true)
	_add("passive.critical_chance.base", config, "crit_base_chance", null, 0, 1, "Crit chance with no picks (0.05 = 5%)", "โอกาสคริติคอลตอนเริ่ม (0.05 = 5%)")
	_add("passive.critical_chance.max", config, "crit_max_chance", null, 0, 1, "Highest crit chance (0.75 = 75%)", "โอกาสคริติคอลสูงสุด (0.75 = 75%)")
	_add("passive.critical_chance.damage_mult", config, "crit_damage_mult", null, 1, 10, "Crit damage multiplier (1.5 = x1.5)", "ดาเมจคริติคอล (1.5 = x1.5)")
	_add("passive.armor.max", config, "armor_max_reduction", null, 0, 0.95, "Highest damage reduction (0.8 = 80%)", "ลดดาเมจได้สูงสุด (0.8 = 80%)")
	# Rarity
	for index in range(RARITY_IDS.size()):
		var rarity: String = RARITY_IDS[index]
		_add("rarity.%s.damage_mult" % rarity, config, "rarity_damage_mults", index, 0.1, 20, "%s weapon damage multiplier" % rarity.capitalize(), "ตัวคูณดาเมจของอาวุธระดับ%s (1.18 = x1.18)" % RARITY_TH[index])
		_add("rarity.%s.weight" % rarity, config, "rarity_weights", index, 0, 100000, "%s drop weight (normal drops and shop)" % rarity.capitalize(), "น้ำหนักการดรอประดับ%s (ดรอปทั่วไปและร้านค้า; ยิ่งมากยิ่งออกบ่อย)" % RARITY_TH[index], true)
		_add("rarity.%s.elite_weight" % rarity, config, "elite_rarity_weights", index, 0, 100000, "%s drop weight (elite rooms)" % rarity.capitalize(), "น้ำหนักการดรอประดับ%s ในห้องศัตรูชั้นยอด" % RARITY_TH[index], true)
	_add("rarity.boss_min", config, "boss_weapon_min_rarity", null, 0, 6, "Lowest rarity of a boss weapon (0 Common .. 6 Divine)", "ระดับต่ำสุดของอาวุธจากบอส (0 ธรรมดา .. 6 เทพ)")
	# Enemies
	_add("enemy.base.hp", enemies, "base_hp", null, 1, 100000, "Normal enemy HP", "HP ของศัตรูทั่วไป (หน่วย: HP)")
	_add("enemy.base.damage", enemies, "base_damage", null, 0, 10000, "Normal enemy damage per hit", "ดาเมจของศัตรูทั่วไปต่อครั้ง (หน่วย: HP)")
	_add("enemy.base.speed", enemies, "base_speed", null, 0, 2000, "Normal enemy move speed (px/s)", "ความเร็วเดินของศัตรูทั่วไป (px/วินาที)")
	_add("enemy.base.attack_cooldown", enemies, "base_attack_cooldown", null, 0.05, 30, "Seconds between enemy attacks", "ศัตรูโจมตีทุกกี่วินาที (วินาที)")
	for enemy_type in EnemyTuning.ENEMY_TYPES:
		_add("enemy.%s.hp_mult" % enemy_type, enemies, "type_hp_mult", enemy_type, 0.05, 100, "%s HP multiplier" % enemy_type, "ตัวคูณ HP ของ %s (1 = ปกติ)" % enemy_type)
		_add("enemy.%s.damage_mult" % enemy_type, enemies, "type_damage_mult", enemy_type, 0, 100, "%s damage multiplier" % enemy_type, "ตัวคูณดาเมจของ %s (1 = ปกติ)" % enemy_type)
		_add("enemy.%s.speed_mult" % enemy_type, enemies, "type_speed_mult", enemy_type, 0, 10, "%s speed multiplier" % enemy_type, "ตัวคูณความเร็วของ %s (1 = ปกติ)" % enemy_type)
	_add("enemy.elite.hp_mult", config, "elite_hp_mult", null, 0.1, 100, "Elite enemy HP multiplier", "ตัวคูณ HP ของศัตรูชั้นยอด")
	_add("enemy.elite.damage_mult", config, "elite_damage_mult", null, 0, 100, "Elite enemy damage multiplier", "ตัวคูณดาเมจของศัตรูชั้นยอด")
	for boss in [["mini", "มินิบอส"], ["final", "บอสใหญ่"]]:
		_add("boss.%s.speed" % boss[0], enemies, "%s_boss_speed" % boss[0], null, 0, 2000, "%s boss move speed (px/s)" % boss[0].capitalize(), "ความเร็วเดินของ%s (px/วินาที)" % boss[1])
	# v0.8.3 boss skills: HP, shared rules and every skill value (docs/v082-boss-skills-spec.md).
	# Boss HP and damage now come from boss.<id>.hp and the skill damage values.
	var boss_skills := GameData.boss_skills()
	for key in BossSkillConfig.DEFAULTS:
		var meta: Array = BossSkillConfig.info(key)
		_add("boss." + key, boss_skills, "values", key, meta[0], meta[1], meta[2], meta[3])
	# v0.8.4 Living Dungeons: map look, lighting, breakables, gimmicks and boss arenas.
	var map_config := GameData.map_config()
	for key in MapConfig.DEFAULTS:
		var info: Array = MapConfig.info(key)
		_add("map." + key, map_config, "values", key, info[0], info[1], info[2], info[3], MapConfig.DEFAULTS[key] is int)
	_add("room.enemy_count_start", config, "enemy_count_start", null, 1, 100, "Enemies in the first combat room", "จำนวนศัตรูในห้องต่อสู้แรก (ตัว)")
	_add("room.enemy_count_cap", config, "enemy_count_cap", null, 1, 100, "Most enemies in a combat room", "จำนวนศัตรูสูงสุดต่อห้อง (ตัว)")
	_add("room.spawn_interval_start", config, "spawn_interval_start", null, 0.05, 10, "Seconds between spawns in the first room", "ศัตรูเกิดทุกกี่วินาทีในห้องแรก (วินาที)")
	_add("room.spawn_interval_min", config, "spawn_interval_min", null, 0.05, 10, "Shortest seconds between spawns", "ศัตรูเกิดเร็วที่สุดทุกกี่วินาที (วินาที)")
	_add("room.spawn_interval_step", config, "spawn_interval_step", null, 0, 5, "Spawn interval shortens by this per step (s)", "เวลาเกิดศัตรูลดลงทีละเท่านี้ต่อขั้น (วินาที)")
	_add("room.max_active_start", config, "max_active_start", null, 1, 100, "Enemies alive at once in the first room", "ศัตรูอยู่พร้อมกันได้กี่ตัวในห้องแรก (ตัว)")
	_add("room.max_active_cap", config, "max_active_cap", null, 1, 100, "Most enemies alive at once", "ศัตรูอยู่พร้อมกันได้สูงสุด (ตัว)")
	_add("room.elite_enemy_min", config, "elite_enemy_min", null, 1, 100, "Fewest enemies in an elite room", "จำนวนศัตรูน้อยสุดในห้องศัตรูชั้นยอด (ตัว)")
	_add("room.elite_enemy_max", config, "elite_enemy_max", null, 1, 100, "Most enemies in an elite room", "จำนวนศัตรูมากสุดในห้องศัตรูชั้นยอด (ตัว)")
	_add("room.treasure_enemy_count", config, "treasure_enemy_count", null, 0, 100, "Enemies guarding a treasure room", "จำนวนศัตรูเฝ้าห้องสมบัติ (ตัว)")
	_add("room.challenge_time_limit", config, "challenge_time_limit", null, 1, 600, "Challenge room time limit (s)", "เวลาจำกัดของห้องท้าทาย (วินาที)")
	# Modes
	var mode_fields := [
		["player_damage", "player_damage_mult", "Player damage multiplier", "ตัวคูณดาเมจของผู้เล่น"],
		["enemy_hp", "enemy_hp_mult", "Enemy HP multiplier", "ตัวคูณ HP ของศัตรู"],
		["enemy_damage", "enemy_damage_mult", "Enemy damage multiplier", "ตัวคูณดาเมจของศัตรู"],
		["boss_hp", "boss_hp_mult", "Boss HP multiplier", "ตัวคูณ HP ของบอส"],
		["boss_damage", "boss_damage_mult", "Boss damage multiplier", "ตัวคูณดาเมจของบอส"],
		["rare_weight", "rare_weight_mult", "Rare drop weight multiplier", "ตัวคูณโอกาสดรอประดับหายาก"],
		["epic_up_weight", "epic_up_weight_mult", "Epic and higher drop weight multiplier", "ตัวคูณโอกาสดรอประดับมหากาพย์ขึ้นไป"],
	]
	for run_mode in GameData.MODES:
		var th_mode: String = MODE_TH.get(run_mode.id, run_mode.id)
		for field in mode_fields:
			_add("mode.%s.%s" % [run_mode.id, field[0]], run_mode, field[1], null, 0, 100, "%s mode: %s" % [run_mode.id.capitalize(), field[2]], "โหมด%s: %s (1 = ปกติ)" % [th_mode, field[3]])
	var endless := GameData.mode("endless")
	_add("mode.endless.tier_hp", endless, "tier_enemy_hp_mult", null, 1, 100, "Endless: enemy HP x this per tier", "โหมดไม่สิ้นสุด: HP ศัตรูคูณเท่านี้ทุกเทียร์")
	_add("mode.endless.tier_damage", endless, "tier_enemy_damage_mult", null, 1, 100, "Endless: enemy damage x this per tier", "โหมดไม่สิ้นสุด: ดาเมจศัตรูคูณเท่านี้ทุกเทียร์")
	_add("mode.endless.tier_enemy_add", endless, "tier_enemy_count_add", null, 0, 100, "Endless: extra enemies per room per tier", "โหมดไม่สิ้นสุด: ศัตรูเพิ่มต่อห้องทุกเทียร์ (ตัว)")
	_add("mode.endless.enemy_cap", endless, "tier_enemy_count_cap", null, 1, 200, "Endless: most enemies per room", "โหมดไม่สิ้นสุด: ศัตรูสูงสุดต่อห้อง (ตัว)")
	_add("mode.endless.tier_spawn_speed", endless, "tier_spawn_speed_add", null, 0, 10, "Endless: spawn speed per tier (0.1 = +10%)", "โหมดไม่สิ้นสุด: ศัตรูเกิดเร็วขึ้นต่อเทียร์ (0.1 = +10%)")
	# v0.8.5 Boss Rush
	var rush := GameData.mode("boss_rush")
	_add("mode.boss_rush.coins_per_boss", rush, "rush_coins_per_boss", null, 0, 100000, "Boss Rush: coins per boss beaten", "บอสรัช: Coin ต่อบอสที่ชนะ")
	_add("mode.boss_rush.clear_bonus", rush, "rush_clear_bonus", null, 0, 100000, "Boss Rush: bonus coins for beating all 8 bosses", "บอสรัช: Coin โบนัสเมื่อชนะบอสครบ 8 ตัว")
	_add("mode.boss_rush.heart_clock", rush, "heart_clock", null, 0, 1, "Boss Rush: Heart Clock (1 = on, 0 = off)", "บอสรัช: นาฬิกาหัวใจ (1 = เปิด 0 = ปิด)", true)
	_add("mode.boss_rush.heal", rush, "rush_heal_fraction", null, 0, 1, "Boss Rush: heal pick between bosses (0.35 = 35% max HP)", "บอสรัช: ตัวเลือกฟื้น HP ระหว่างบอส (0.35 = 35% ของ HP สูงสุด)")
	_add("mode.endless.boss_every", endless, "boss_every", null, 2, 100, "Endless: a boss every N rooms", "โหมดไม่สิ้นสุด: เจอบอสทุกกี่ห้อง (ห้อง)")
	# Economy
	for room in GameData.ROOM_TYPES:
		var th_room: String = ROOM_TH.get(room.id, room.id)
		_add("room.%s.gold" % room.id, room, "gold", null, 0, 100000, "%s room clear Gold" % room.id, "Gold ที่ได้เมื่อผ่านห้อง%s (หน่วย: Gold)" % th_room)
		_add("room.%s.coins" % room.id, room, "coins", null, 0, 100000, "%s room clear Coins" % room.id, "Coin ที่ได้เมื่อผ่านห้อง%s (เก็บข้ามรอบ)" % th_room)
	var challenge := GameData.room_type("challenge")
	_add("room.challenge.fail_gold", challenge, "fail_gold", null, 0, 100000, "Challenge failed: Gold", "ห้องท้าทายไม่สำเร็จ: Gold ที่ได้")
	_add("room.challenge.fail_coins", challenge, "fail_coins", null, 0, 100000, "Challenge failed: Coins", "ห้องท้าทายไม่สำเร็จ: Coin ที่ได้")
	_add("economy.enemy_gold", config, "enemy_gold", null, 0, 10000, "Gold per enemy killed", "Gold ต่อศัตรู 1 ตัว (หน่วย: Gold)")
	_add("economy.treasure_gold", config, "treasure_gold", null, 0, 10000, "Gold from a treasure chest", "Gold จากหีบสมบัติ (หน่วย: Gold)")
	_add("economy.healing_drop_chance", config, "healing_drop_chance", null, 0, 1, "Chance an enemy drops healing (0.14 = 14%)", "โอกาสศัตรูดรอปยาฟื้น HP (0.14 = 14%)")
	_add("economy.empty_reward_gold", config, "empty_reward_gold", null, 0, 10000, "Gold when a reward has nothing to upgrade", "Gold ที่ได้แทนเมื่อไม่มีอะไรให้อัปเกรด")
	_add("economy.empty_choice_gold", config, "empty_choice_gold", null, 0, 10000, "Gold when a card choice has nothing to offer", "Gold ที่ได้แทนเมื่อไม่มีการ์ดให้เลือก")
	_add("shop.card_price", config, "shop_card_price", null, 0, 100000, "Shop: upgrade card price (Gold)", "ร้านค้า: ราคาการ์ดอัปเกรด (Gold)")
	_add("shop.reroll_price", config, "shop_reroll_price", null, 0, 100000, "Shop: first reroll price (Gold)", "ร้านค้า: ราคาสุ่มของใหม่ครั้งแรก (Gold)")
	_add("shop.reroll_step", config, "shop_reroll_step", null, 0, 100000, "Shop: reroll price increase per reroll (Gold)", "ร้านค้า: ราคาสุ่มใหม่เพิ่มขึ้นทีละ (Gold)")
	_add("shop.passive_price", config, "shop_passive_price", null, 0, 100000, "Shop: passive card price (Gold)", "ร้านค้า: ราคาการ์ดพาสซีฟ (Gold)")
	_add("shop.heal_price", config, "shop_heal_price", null, 0, 100000, "Shop: heal price (Gold)", "ร้านค้า: ราคายาฟื้น HP (Gold)")
	_add("shop.heal_amount", config, "shop_heal_amount", null, 0, 10000, "Shop: HP healed", "ร้านค้า: ยาฟื้น HP เท่าไร (HP)")
	_add("shop.charm_price", config, "shop_charm_price", null, 0, 100000, "Shop: fortune charm price (Gold)", "ร้านค้า: ราคาเครื่องรางนำโชค (Gold)")
	_add("shop.charm_bonus", config, "shop_charm_bonus", null, 0, 100000, "Fortune charm: extra treasure Gold", "เครื่องรางนำโชค: Gold จากหีบเพิ่มขึ้น (Gold)")
	_add("event.rest_heal", config, "rest_heal_fraction", null, 0, 1, "Rest room heal (0.4 = 40% max HP)", "ห้องพัก: ฟื้น HP (0.4 = 40% ของ HP สูงสุด)")
	_add("event.blood_altar_hp_cost", config, "blood_altar_hp_cost", null, 0, 0.99, "Blood altar HP cost (0.2 = 20% of current HP)", "แท่นบูชาเลือด: เสีย HP (0.2 = 20% ของ HP ตอนนี้)")
	_add("event.gambler_price", config, "gambler_price", null, 0, 100000, "Gambler price (Gold)", "นักพนัน: ราคา (Gold)")
	_add("event.gambler_win_chance", config, "gambler_win_chance", null, 0, 1, "Gambler win chance (0.5 = 50%)", "นักพนัน: โอกาสชนะ (0.5 = 50%)")
	_add("event.lost_pack_gold", config, "lost_pack_gold", null, 0, 100000, "Lost pack Gold", "กระเป๋าหาย: Gold ที่ได้")
	for index in range(RARITY_IDS.size()):
		_add("stash.sell.%s" % RARITY_IDS[index], progress, "sell_prices", index, 0, 1000000, "Stash sell price, %s (Coins)" % RARITY_IDS[index], "ราคาขายของในคลัง ระดับ%s (Coin)" % RARITY_TH[index], true)
	_add("stash.fused_sell_mult", progress, "fused_sell_mult", null, 0, 100, "Fused weapons sell for x this", "อาวุธฟิวชันขายได้คูณเท่านี้")
	for upgrade in GameData.META_UPGRADES:
		_add("meta.%s.price" % upgrade.id, upgrade, "base_price", null, 0, 1000000, "Meta %s: first level price (Coins)" % upgrade.id, "อัปเกรดถาวร %s: ราคาระดับแรก (Coin)" % upgrade.id)
		_add("meta.%s.price_step" % upgrade.id, upgrade, "price_step", null, 0, 1000000, "Meta %s: price added per level owned (Coins)" % upgrade.id, "อัปเกรดถาวร %s: ราคาเพิ่มต่อระดับที่มี (Coin)" % upgrade.id)
	_add("meta.damage.effect", config, "meta_damage_per_level", null, 0, 5, "Meta Damage per level (0.04 = +4%)", "อัปเกรดพลังโจมตี: เพิ่มต่อระดับ (0.04 = +4%)")
	_add("meta.max_hp.effect", config, "meta_max_hp_per_level", null, 0, 5, "Meta Max HP per level (0.05 = +5%)", "อัปเกรด HP สูงสุด: เพิ่มต่อระดับ (0.05 = +5%)")
	_add("meta.starting_gold.effect", config, "meta_starting_gold_per_level", null, 0, 100000, "Meta Starting gold per level (Gold)", "อัปเกรดทองเริ่มต้น: Gold ต่อระดับ")
	_add("meta.second_wind.effect", config, "second_wind_hp", null, 0.01, 1, "Second wind revive HP (0.5 = 50% max HP)", "ลมหายใจที่สอง: ฟื้นด้วย HP (0.5 = 50% ของ HP สูงสุด)")
	# Hero
	_add("hero.base.hp", config, "hero_max_hp", null, 1, 100000, "Hero base max HP", "HP สูงสุดเริ่มต้นของฮีโร่ (HP)")
	_add("hero.base.speed", config, "hero_move_speed", null, 10, 2000, "Hero move speed (px/s)", "ความเร็วเดินของฮีโร่ (px/วินาที)")
	_add("hero.base.dash_cooldown", config, "hero_dash_cooldown", null, 0.05, 30, "Dash cooldown (s)", "คูลดาวน์แดช (วินาที)")
	for hero in GameData.HEROES:
		if hero.trait_id == "astral_charge":
			continue
		var trait_text := {"damage_taken": ["damage taken reduction (0.1 = -10%)", "ลดดาเมจที่โดน (0.1 = -10%)"], "weapon_range": ["weapon range bonus (0.1 = +10%)", "ระยะอาวุธเพิ่ม (0.1 = +10%)"], "regen": ["HP regen per tick (0.01 = 1% max HP)", "ฟื้น HP ต่อครั้ง (0.01 = 1% ของ HP สูงสุด)"]}
		var text: Array = trait_text.get(hero.trait_id, [hero.trait_id, hero.trait_id])
		_add("hero.%s.trait" % hero.id, hero, "trait_value", null, 0, 1, "%s trait: %s" % [hero.id, text[0]], "ความสามารถ %s: %s" % [hero.id, text[1]])
		if hero.trait_id == "regen":
			_add("hero.%s.trait_interval" % hero.id, hero, "trait_interval", null, 0.1, 60, "%s trait: seconds per regen tick" % hero.id, "ความสามารถ %s: ฟื้น HP ทุกกี่วินาที" % hero.id)
	# v0.8.2c Astral Blinker (docs/v082c-mage-ui-spec.md)
	var astral := GameData.hero("astral_blinker")
	var astral_keys := [
		["hero.astral.hp", "max_hp", 1, 100000, "Astral Blinker base max HP", "HP สูงสุดเริ่มต้นของนักเวทดวงดาว (HP)"],
		["hero.astral.charge_bonus", "trait_value", 0, 5, "Astral Charge: the next attack after a blink deals + this (0.3 = +30%)", "พลังดวงดาว: การโจมตีครั้งถัดไปหลังวาร์ปแรงขึ้น (0.3 = +30%)"],
		["hero.astral.charge_time", "charge_time", 0.1, 60, "Astral Charge expires after (s)", "พลังดวงดาวหายไปหลังกี่วินาทีถ้าไม่ได้ใช้"],
		["hero.astral.charge_glow", "charge_glow", 0, 1, "Astral Charge: crystal glow strength (0..1)", "พลังดวงดาว: คริสตัลเรืองแสงแรงแค่ไหน (0 ถึง 1)"],
		["hero.astral.charge_impact_scale", "charge_impact_scale", 0.5, 4, "Astral Charge: charged hit impact size x this", "พลังดวงดาว: ขนาดแสงตอนโดนตีที่ชาร์จแล้ว คูณเท่านี้"],
		["hero.astral.bolt_speed", "bolt_speed", 50, 5000, "Star bolt speed (px/s); the blast lands when it arrives", "ความเร็วดาวพุ่ง (px/วินาที) ระเบิดเมื่อไปถึง"],
		["hero.astral.blink_vanish", "blink_vanish_time", 0, 1, "Blink: vanish time (s)", "วาร์ป: เวลาหายตัว (วินาที)"],
		["hero.astral.blink_gone", "blink_gone_time", 0, 1, "Blink: hidden time between the two points (s)", "วาร์ป: เวลาที่มองไม่เห็นระหว่างสองจุด (วินาที)"],
		["hero.astral.blink_appear", "blink_appear_time", 0, 1, "Blink: appear time (s)", "วาร์ป: เวลาปรากฏตัว (วินาที)"],
		["hero.astral.blink_iframe_tail", "blink_iframe_tail", 0, 2, "Blink: still invulnerable this long after it ends (s)", "วาร์ป: ยังอมตะต่ออีกกี่วินาทีหลังวาร์ปจบ"],
	]
	for item in astral_keys:
		_add(item[0], astral, item[1], null, item[2], item[3], item[4], item[5])
	# v0.8.5 per-hero levels and colour skins
	var hero_level_keys := [
		["hero_level.xp_room", "hero_xp_room", 0, 10000, "Hero XP per room cleared", "XP ฮีโร่ต่อห้องที่ผ่าน"],
		["hero_level.xp_boss", "hero_xp_boss", 0, 10000, "Hero XP per boss killed", "XP ฮีโร่ต่อบอสที่ล้มได้"],
		["hero_level.xp_win", "hero_xp_win", 0, 10000, "Hero XP for a victory", "XP ฮีโร่เมื่อชนะรอบ"],
		["hero_level.max_level", "hero_max_level", 1, 100, "Highest hero level", "เลเวลฮีโร่สูงสุด"],
		["hero_level.xp_base", "hero_xp_base", 1, 100000, "Hero XP for level 1 (from level 0)", "XP ฮีโร่ที่ต้องใช้จากเลเวล 0 ไป 1"],
		["hero_level.xp_step", "hero_xp_step", 0, 100000, "Extra hero XP needed per level after that", "XP ฮีโร่ที่ต้องใช้เพิ่มทุกเลเวลถัดไป"],
		["hero_level.hp_per_level", "hero_hp_per_level", 0, 1, "Max HP per hero level (0.01 = +1%)", "HP สูงสุดเพิ่มต่อเลเวลฮีโร่ (0.01 = +1%)"],
		["hero_level.damage_per_level", "hero_damage_per_level", 0, 1, "Damage per hero level (0.01 = +1%)", "ดาเมจเพิ่มต่อเลเวลฮีโร่ (0.01 = +1%)"],
		["hero_level.skin_level", "hero_skin_level", 0, 100, "Hero level that unlocks the colour skin", "เลเวลฮีโร่ที่ปลดล็อกสกินสี"],
	]
	for item in hero_level_keys:
		_add(item[0], progress, item[1], null, item[2], item[3], item[4], item[5])
	for hero in GameData.HEROES:
		var hero_th: String = HERO_TH.get(hero.id, hero.id)
		_add("hero.%s.skin_hue" % hero.id, hero, "skin_hue", null, 0, 1, "%s colour skin: hue turn (0..1 of the colour wheel)" % hero.id, "สกินสีของ%s: หมุนสี (0 ถึง 1 รอบวงล้อสี)" % hero_th)
		_add("hero.%s.skin_saturation" % hero.id, hero, "skin_saturation", null, 0, 3, "%s colour skin: saturation x this" % hero.id, "สกินสีของ%s: ความสดของสีคูณเท่านี้" % hero_th)
	# EXP
	_add("exp.base", config, "exp_base", null, 1, 100000, "EXP for Lv1 -> Lv2", "EXP ที่ต้องใช้จาก Lv1 ไป Lv2")
	_add("exp.growth", config, "exp_growth", null, 1, 5, "Each level needs this many times the EXP of the one before (1.25 = +25%)", "แต่ละเลเวลใช้ EXP มากกว่าเลเวลก่อนเท่านี้ (1.25 = +25%)")
	_add("exp.per_kill", config, "enemy_exp", null, 0, 100000, "EXP per enemy killed", "EXP ต่อศัตรู 1 ตัว")
	# Effects
	var fx := [
		["fx.hit.shake_px", "hit_shake_pixels", 0, 50, "Hit: screen shake strength (px)", "โดนตี: จอสั่นแรงแค่ไหน (px)"],
		["fx.hit.shake_time", "hit_shake_time", 0, 2, "Hit: screen shake time (s)", "โดนตี: จอสั่นนานแค่ไหน (วินาที)"],
		["fx.hit.flash_time", "hit_flash_time", 0, 1, "Hit: white flash time (s)", "โดนตี: ตัวกระพริบขาวนานแค่ไหน (วินาที)"],
		["fx.hit.vignette_strength", "hit_vignette_alpha", 0, 1, "Hit: red screen edge strength (0..1)", "โดนตี: ขอบจอแดงเข้มแค่ไหน (0 ถึง 1)"],
		["fx.hit.vignette_time", "hit_vignette_time", 0, 3, "Hit: red screen edge fade time (s)", "โดนตี: ขอบจอแดงจางหายในกี่วินาที"],
		["fx.dash.afterimages", "dash_afterimages", 0, 10, "Dash: after-images", "แดช: จำนวนเงาตามตัว (ภาพ)"],
		["fx.dash.afterimage_time", "dash_afterimage_time", 0, 2, "Dash: after-image fade time (s)", "แดช: เงาจางหายในกี่วินาที"],
		["fx.levelup.freeze_time", "levelup_freeze_time", 0, 5, "Level-up: world stops for (s)", "เลเวลอัป: หยุดเกมนานกี่วินาที"],
		["fx.levelup.freeze_time_reduced", "levelup_freeze_time_reduced", 0, 5, "Level-up stop with Reduce motion (s)", "เลเวลอัป: หยุดเกมกี่วินาทีเมื่อเปิด ลดการเคลื่อนไหว"],
		["fx.levelup.cooldown", "levelup_freeze_cooldown", 0, 30, "No new level-up stop within this time (s)", "ไม่หยุดเกมซ้ำภายในกี่วินาทีหลังหยุดครั้งก่อน"],
		["fx.room_clear.slowmo_speed", "room_clear_slowmo_scale", 0.05, 1, "Room clear: slow motion speed (0.3 = 30%)", "เคลียร์ห้อง: ความเร็วเกมตอนสโลว์ (0.3 = 30%)"],
		["fx.room_clear.slowmo_time", "room_clear_slowmo_time", 0, 5, "Room clear: slow motion time (s)", "เคลียร์ห้อง: สโลว์นานกี่วินาที"],
		["fx.boss_clear.slowmo_time", "boss_clear_slowmo_time", 0, 5, "Boss kill: slow motion time (s)", "ฆ่าบอส: สโลว์นานกี่วินาที"],
		["fx.boss_clear.shake_px", "boss_clear_shake_pixels", 0, 50, "Boss kill: screen shake strength (px)", "ฆ่าบอส: จอสั่นแรงแค่ไหน (px)"],
		["fx.boss_clear.shake_time", "boss_clear_shake_time", 0, 3, "Boss kill: screen shake time (s)", "ฆ่าบอส: จอสั่นนานกี่วินาที"],
		["fx.room_clear.wave_time", "room_clear_wave_time", 0.05, 5, "Room clear: ring grows and fades in (s)", "เคลียร์ห้อง: วงแสงขยายจนจางหายในกี่วินาที"],
		["fx.room_clear.wave_max_scale", "room_clear_wave_max_scale", 0.5, 10, "Room clear: largest ring size (x the 256 px art)", "เคลียร์ห้อง: วงแสงใหญ่สุดกี่เท่าของภาพ 256 px"],
		["fx.room_clear.dissolve_time", "room_clear_dissolve_time", 0, 3, "Room clear: leftover shots fade in (s)", "เคลียร์ห้อง: กระสุนที่ค้างจางหายในกี่วินาที"],
		["fx.room_clear.banner_time", "room_clear_banner_time", 0, 10, "Room clear: banner hold time (s)", "เคลียร์ห้อง: ป้ายค้างอยู่กี่วินาที"],
		["fx.card.stagger", "card_stagger", 0, 1, "Cards: delay between cards sliding in (s)", "การ์ด: การ์ดแต่ละใบเลื่อนขึ้นห่างกันกี่วินาที"],
		["fx.card.reveal_time", "choice_reveal_time", 0, 2, "Cards: slide-in time per card (s)", "การ์ด: เวลาเลื่อนขึ้นของการ์ดแต่ละใบ (วินาที)"],
		["fx.card.pick_time", "card_pick_time", 0, 2, "Cards: pick animation before the screen closes (s)", "การ์ด: แอนิเมชันตอนเลือกก่อนหน้าจอปิด (วินาที)"],
		["fx.panel.open_time", "panel_open_time", 0, 2, "Panels: open time (s)", "หน้าต่าง: เวลาเปิด (วินาที)"],
		["fx.panel.close_time", "panel_close_time", 0, 2, "Panels: close time (s)", "หน้าต่าง: เวลาปิด (วินาที)"],
		["fx.tab.slide_time", "tab_slide_time", 0, 2, "Tabs and mode select: slide time (s)", "แท็บและเลือกโหมด: เวลาเลื่อน (วินาที)"],
		["fx.tab.slide_px", "tab_slide_pixels", 0, 500, "Tabs and mode select: slide distance (px)", "แท็บและเลือกโหมด: ระยะเลื่อน (px)"],
		["fx.room.fade_time", "room_fade_time", 0, 3, "Room change: fade to black time (s)", "เปลี่ยนห้อง: เวลาจอมืดลง (วินาที)"],
		["fx.count_up_time", "count_up_time", 0, 3, "Gold and coins: count-up time (s)", "Gold และ Coin: เวลานับตัวเลขขึ้น (วินาที)"],
		["fx.hp.trail_delay", "hp_trail_delay", 0, 2, "HP bar: lost part waits before draining (s)", "แถบ HP: ส่วนที่เสียรอกี่วินาทีก่อนลดลง"],
		["fx.hp.trail_time", "hp_trail_time", 0, 3, "HP bar: lost part drain time (s)", "แถบ HP: ส่วนที่เสียลดลงในกี่วินาที"],
		["fx.exp.fill_time", "exp_fill_time", 0, 3, "EXP bar: fill time (s)", "แถบ EXP: เวลาเติม (วินาที)"],
		["fx.fly_icon_time", "fly_icon_time", 0, 3, "Item pickup: icon flight time (s)", "เก็บไอเทม: ไอคอนบินไปปุ่มอาวุธในกี่วินาที"],
		["fx.results.line_delay", "result_line_delay", 0, 2, "Results: delay between stat lines (s)", "หน้าสรุปผล: แต่ละบรรทัดขึ้นห่างกันกี่วินาที"],
		["fx.tap_lock", "choice_input_lock", 0, 3, "Choice screens ignore taps for (s)", "หน้าเลือกการ์ด: กันการแตะพลาดกี่วินาที"],
	]
	for item in fx:
		_add(item[0], config, item[1], null, item[2], item[3], item[4], item[5])
	# v0.8.2 difficulty (docs/v082-difficulty-spec.md)
	var difficulty := GameData.difficulty()
	var diff := [
		["clock.stage_seconds", "clock_stage_seconds", 5, 3600, "Heart Clock: seconds per stage", "นาฬิกาหัวใจ: กี่วินาทีต่อ 1 ขั้น"],
		["clock.hp_per_stage", "clock_hp_per_stage", 0, 5, "Enemy HP per stage (0.08 = +8%)", "HP ศัตรูเพิ่มต่อขั้น (0.08 = +8%)"],
		["clock.damage_per_stage", "clock_damage_per_stage", 0, 5, "Enemy damage per stage (0.06 = +6%)", "ดาเมจศัตรูเพิ่มต่อขั้น (0.06 = +6%)"],
		["clock.spawn_per_stage", "clock_spawn_per_stage", 0, 5, "Spawn speed per stage (0.05 = +5%, not bosses)", "ศัตรูเกิดเร็วขึ้นต่อขั้น (0.05 = +5% ไม่รวมบอส)"],
		["clock.frenzy_start", "clock_frenzy_start", 0, 36000, "Heart Frenzy starts at this run time (s)", "ช่วงคลั่งเริ่มเมื่อเวลาวิ่งถึงกี่วินาที"],
		["clock.frenzy_step", "clock_frenzy_step", 1, 3600, "Frenzy: one extra stage every N s", "ช่วงคลั่ง: เพิ่ม 1 ขั้นทุกกี่วินาที"],
		["clock.pulse_fps", "clock_pulse_fps", 0, 30, "Heart icon frames per second at stage 0", "ไอคอนหัวใจเต้นกี่เฟรมต่อวินาทีที่ขั้น 0"],
		["clock.pulse_fps_per_stage", "clock_pulse_fps_per_stage", 0, 10, "Heart icon speed added per stage (frames/s)", "ไอคอนหัวใจเต้นเร็วขึ้นต่อขั้น (เฟรม/วินาที)"],
		["clock.frenzy_vignette", "clock_frenzy_vignette", 0, 1, "Frenzy red screen edge strength (0..1)", "ช่วงคลั่ง: ขอบจอแดงเข้มแค่ไหน (0 ถึง 1)"],
		["clock.heartbeat_db", "clock_heartbeat_db", -60, 12, "Frenzy heartbeat loop volume (dB)", "ช่วงคลั่ง: ความดังเสียงหัวใจ (dB)"],
		["spawn.count_mult", "spawn_count_mult", 1, 5, "Elite rooms: enemies x this (combat rooms: spawn.count_mult_combat)", "ห้องศัตรูชั้นยอด: จำนวนศัตรูคูณเท่านี้ (ห้องต่อสู้ใช้ spawn.count_mult_combat)"],
		["spawn.alive_mult", "spawn_alive_mult", 1, 10, "Elite rooms: enemies alive at once x this", "ห้องศัตรูชั้นยอด: จำนวนศัตรูที่อยู่พร้อมกันคูณเท่านี้"],
		["spawn.alive_cap", "spawn_alive_cap", 1, 200, "Most enemies alive at once", "ศัตรูอยู่พร้อมกันได้สูงสุด (ตัว)"],
		["spawn.endless_cap_per_tier", "spawn_endless_cap_per_tier", 0, 20, "Endless: alive cap +N per tier", "โหมดไม่สิ้นสุด: เพิ่มเพดานศัตรูทุกเทียร์ (ตัว)"],
		["spawn.endless_cap_max", "spawn_endless_cap_max", 1, 300, "Endless: highest alive cap", "โหมดไม่สิ้นสุด: เพดานศัตรูสูงสุด (ตัว)"],
		["spawn.reward_div", "spawn_reward_div", 1, 10, "EXP and gold per enemy divided by this when a room has no own divider (rooms divide by their count multiplier)", "EXP และ Gold ต่อศัตรูหารด้วยเท่านี้ เมื่อห้องไม่มีตัวหารของตัวเอง (ปกติห้องหารด้วยตัวคูณจำนวนศัตรูของห้อง)"],
		["spawn.separation_radius", "spawn_separation_radius", 0, 100, "Enemies keep this space apart (px)", "ศัตรูเว้นระยะห่างกันเท่านี้ (px)"],
		["spawn.separation_strength", "spawn_separation_strength", 0, 3, "How hard enemies push apart (0..3)", "ศัตรูดันกันออกแรงแค่ไหน (0 ถึง 3)"],
		["ai.attack_tokens", "ai_attack_tokens", 1, 50, "Enemies that may attack at the same time", "ศัตรูโจมตีพร้อมกันได้สูงสุดกี่ตัว"],
		["ai.hold_min_tiles", "ai_hold_min_tiles", 0, 10, "Waiting enemies stay at least N tiles away (1 tile = 32 px)", "ศัตรูที่รอคิวอยู่ห่างอย่างน้อยกี่ช่อง (1 ช่อง = 32 px)"],
		["ai.hold_max_tiles", "ai_hold_max_tiles", 0, 20, "Waiting enemies stay within N tiles", "ศัตรูที่รอคิวอยู่ห่างไม่เกินกี่ช่อง"],
		["ai.min_telegraph", "ai_min_telegraph", 0, 3, "Shortest warning before a ranged or special attack (s)", "เตือนก่อนโจมตีระยะไกลหรือท่าพิเศษอย่างน้อยกี่วินาที"],
		["ai.mix_room_a", "ai_mix_room_a", 1, 100, "New enemy types start at room N", "ศัตรูแบบใหม่เริ่มที่ห้องที่เท่าไร"],
		["ai.mix_share_a", "ai_mix_share_a", 0, 1, "Share of new enemy types from that room (0.25 = 25%)", "สัดส่วนศัตรูแบบใหม่ตั้งแต่ห้องนั้น (0.25 = 25%)"],
		["ai.mix_room_b", "ai_mix_room_b", 1, 100, "More new enemy types from room N", "ศัตรูแบบใหม่มากขึ้นตั้งแต่ห้องที่เท่าไร"],
		["ai.mix_share_b", "ai_mix_share_b", 0, 1, "Share of new enemy types from that room (0.4 = 40%)", "สัดส่วนศัตรูแบบใหม่ตั้งแต่ห้องนั้น (0.4 = 40%)"],
		["ai.elite_min_archetypes", "ai_elite_min_archetypes", 0, 4, "Elite rooms: at least N different new types", "ห้องศัตรูชั้นยอด: มีศัตรูแบบใหม่อย่างน้อยกี่แบบ"],
		["ai.kiter_range_min", "ai_kiter_range_min", 0, 800, "Kiter keeps at least this far (px)", "ศัตรูยิงไกลอยู่ห่างอย่างน้อย (px)"],
		["ai.kiter_range_max", "ai_kiter_range_max", 0, 800, "Kiter keeps at most this far (px)", "ศัตรูยิงไกลอยู่ห่างไม่เกิน (px)"],
		["ai.kiter_telegraph", "ai_kiter_telegraph", 0, 3, "Kiter aim line before the shot (s)", "ศัตรูยิงไกล: เส้นเล็งก่อนยิงกี่วินาที"],
		["ai.kiter_bolt_speed", "ai_kiter_bolt_speed", 10, 2000, "Kiter bolt speed (px/s)", "ศัตรูยิงไกล: ความเร็วกระสุน (px/วินาที)"],
		["ai.kiter_cooldown", "ai_kiter_cooldown", 0.1, 30, "Kiter seconds between shots", "ศัตรูยิงไกล: ยิงทุกกี่วินาที"],
		["ai.flanker_angle_min", "ai_flanker_angle_min", 0, 180, "Flanker goes at least this far round the player's facing (degrees)", "ศัตรูอ้อมข้าง: อ้อมจากทิศที่ผู้เล่นหันอย่างน้อย (องศา)"],
		["ai.flanker_angle_max", "ai_flanker_angle_max", 0, 180, "Flanker goes at most this far round (degrees)", "ศัตรูอ้อมข้าง: อ้อมได้มากสุด (องศา)"],
		["ai.flanker_telegraph", "ai_flanker_telegraph", 0, 3, "Flanker crouch before the lunge (s)", "ศัตรูอ้อมข้าง: ย่อตัวก่อนพุ่งกี่วินาที"],
		["ai.flanker_lunge_speed", "ai_flanker_lunge_speed", 10, 3000, "Flanker lunge speed (px/s)", "ศัตรูอ้อมข้าง: ความเร็วพุ่ง (px/วินาที)"],
		["ai.flanker_lunge_distance", "ai_flanker_lunge_distance", 10, 1000, "Flanker lunge distance (px)", "ศัตรูอ้อมข้าง: ระยะพุ่ง (px)"],
		["ai.flanker_cooldown", "ai_flanker_cooldown", 0.1, 30, "Flanker seconds between lunges", "ศัตรูอ้อมข้าง: พุ่งทุกกี่วินาที"],
		["ai.shield_speed_mult", "ai_shield_speed_mult", 0.05, 3, "Shield bearer speed x this", "ศัตรูถือโล่: ความเร็วคูณเท่านี้"],
		["ai.shield_arc", "ai_shield_arc", 0, 360, "Shield bearer blocks this front arc (degrees)", "ศัตรูถือโล่: กันดาเมจด้านหน้ากี่องศา"],
		["ai.shield_turn_speed", "ai_shield_turn_speed", 1, 1440, "Shield bearer turn speed (degrees/s)", "ศัตรูถือโล่: หันตัวเร็วแค่ไหน (องศา/วินาที)"],
		["ai.trapper_range", "ai_trapper_range", 0, 800, "Trapper keeps this far (px)", "ศัตรูวางกับดัก: อยู่ห่างเท่านี้ (px)"],
		["ai.trap_radius", "ai_trap_radius", 5, 300, "Trap radius (px)", "กับดัก: รัศมี (px)"],
		["ai.trap_arming", "ai_trap_arming", 0, 30, "Trap warning time before it works (s)", "กับดัก: เตือนกี่วินาทีก่อนทำงาน"],
		["ai.trap_slow", "ai_trap_slow", 0, 0.95, "Trap slow (0.4 = 40% slower)", "กับดัก: ทำให้ช้าลง (0.4 = ช้าลง 40%)"],
		["ai.trap_slow_time", "ai_trap_slow_time", 0, 30, "Trap slow time (s)", "กับดัก: ช้าอยู่กี่วินาที"],
		["ai.trap_max", "ai_trap_max", 0, 20, "Traps alive per trapper", "กับดักต่อศัตรู 1 ตัวได้สูงสุดกี่อัน"],
		["ai.trapper_cooldown", "ai_trapper_cooldown", 0.1, 60, "Trapper seconds between traps", "ศัตรูวางกับดัก: วางทุกกี่วินาที"],
		["ai.trap_predict", "ai_trap_predict", 0, 5, "Trapper aims this far ahead of the player (s)", "ศัตรูวางกับดัก: เดาทางผู้เล่นล่วงหน้ากี่วินาที"],
		["heal.flask_count", "heal_flask_count", 0, 10, "Flasks at the start of a run", "ขวดยาตอนเริ่มรอบ (ขวด)"],
		["heal.flask_max", "heal_flask_max", 0, 10, "Most flasks you can hold", "ถือขวดยาได้สูงสุด (ขวด)"],
		["heal.flask_amount", "heal_flask_amount", 0, 1, "Flask heal (0.35 = 35% of max HP)", "ขวดยาฟื้น HP (0.35 = 35% ของ HP สูงสุด)"],
		["heal.rest_flasks", "heal_rest_flasks", 0, 10, "Rest room gives this many flasks", "ห้องพักให้ขวดยากี่ขวด"],
		["heal.shop_flask_price", "heal_shop_flask_price", 0, 100000, "Shop flask price (Gold)", "ร้านค้า: ราคาขวดยา (Gold)"],
		["heal.shop_flask_max", "heal_shop_flask_max", 0, 10, "Flasks for sale per shop", "ร้านค้าขายขวดยาได้กี่ขวด"],
		["loot.shop_price_mult", "loot_shop_price_mult", 0, 10, "Shop prices x this (not flask or reroll)", "ราคาในร้านคูณเท่านี้ (ไม่รวมขวดยาและสุ่มใหม่)"],
		["loot.item_choices", "loot_item_choices", 1, 5, "Item rewards: pick 1 of N", "รางวัลอาวุธ: เลือก 1 จากกี่ชิ้น"],
		["grade.hit_penalty", "grade_hit_penalty", 0, 100, "Grade: points lost per hit", "เกรด: หักคะแนนต่อการโดนตี 1 ครั้ง"],
		["grade.hp_penalty", "grade_hp_penalty", 0, 10, "Grade: points lost per 1% HP lost", "เกรด: หักคะแนนต่อ HP ที่เสีย 1%"],
		["grade.speed_bonus", "grade_speed_bonus", 0, 100, "Grade: most points for speed", "เกรด: คะแนนความเร็วสูงสุด"],
		["grade.speed_zero", "grade_speed_zero", 1.01, 10, "Grade: no speed points at N x par time", "เกรด: ไม่ได้คะแนนความเร็วเมื่อใช้เวลาเกินกี่เท่าของเวลามาตรฐาน"],
		["grade.s", "grade_s", 0, 200, "Grade S from this score", "ได้เกรด S เมื่อคะแนนถึงเท่านี้"],
		["grade.a", "grade_a", 0, 200, "Grade A from this score", "ได้เกรด A เมื่อคะแนนถึงเท่านี้"],
		["grade.b", "grade_b", 0, 200, "Grade B from this score", "ได้เกรด B เมื่อคะแนนถึงเท่านี้"],
		["grade.c", "grade_c", 0, 200, "Grade C from this score", "ได้เกรด C เมื่อคะแนนถึงเท่านี้"],
		["grade.a_gold_mult", "grade_a_gold_mult", 1, 10, "Grade A: room gold x this", "เกรด A: Gold ของห้องคูณเท่านี้"],
		["grade.no_hit_min_rarity", "grade_no_hit_min_rarity", 0, 6, "No-hit boss reward lowest rarity (3 = Epic)", "รางวัลล้มบอสไม่โดนตี: ระดับต่ำสุด (3 = มหากาพย์)"],
	]
	for item in diff:
		_add(item[0], difficulty, item[1], null, item[2], item[3], item[4], item[5])
	# v0.8.2b player feedback pass (docs/v082b-feedback-spec.md)
	var feedback := GameData.feedback()
	var fb := [
		["fx.lowhp.start", "lowhp_start", 0, 1, "Low HP red edge starts below this HP (0.5 = 50%)", "ขอบจอแดงตอน HP ต่ำ เริ่มเมื่อ HP ต่ำกว่า (0.5 = 50%)"],
		["fx.lowhp.full", "lowhp_full", 0, 1, "Low HP red edge is strongest at or below this HP (0.15 = 15%)", "ขอบจอแดงเข้มที่สุดเมื่อ HP เหลือไม่เกิน (0.15 = 15%)"],
		["fx.lowhp.max_alpha", "lowhp_max_alpha", 0, 1, "Low HP red edge: strongest opacity (0..1)", "ขอบจอแดงตอน HP ต่ำ: เข้มที่สุด (0 ถึง 1)"],
		["fx.lowhp.edge", "lowhp_edge", 0.02, 0.5, "Low HP red edge width (0.18 = 18% of the screen from each edge)", "ความกว้างขอบจอแดงตอน HP ต่ำ (0.18 = 18% จากขอบจอ)"],
		["fx.lowhp.shake_max", "lowhp_shake_max", 1, 5, "Hit shake at low HP: up to x this", "จอสั่นตอนโดนตีเมื่อ HP ต่ำ: แรงขึ้นสูงสุดกี่เท่า"],
		["fx.lowhp.shake_full", "lowhp_shake_full", 0, 1, "Hit shake is strongest at or below this HP (0.2 = 20%)", "จอสั่นแรงที่สุดเมื่อ HP เหลือไม่เกิน (0.2 = 20%)"],
		["clock.frenzy_edge", "frenzy_edge", 0.02, 0.5, "Frenzy red edge width (0.15 = 15% of the screen from each edge)", "ช่วงคลั่ง: ความกว้างขอบจอแดง (0.15 = 15% จากขอบจอ)"],
		["hero.dash_distance_mult", "dash_distance_mult", 0.2, 5, "Dash distance x this (1.35 = +35%)", "ระยะแดชคูณเท่านี้ (1.35 = +35%)"],
		["hero.dash_snap_deg", "dash_snap_deg", 0, 22.5, "Dash snaps to 8 directions within this angle (degrees)", "แดชปรับเป็น 8 ทิศ เมื่อเบี่ยงไม่เกินกี่องศา"],
		["hero.dash_min_slide", "dash_min_slide", 0, 1, "Dash keeps sliding along a wall while this much of its direction is left (0.2 = 20%)", "แดชไถลไปตามกำแพงต่อ ถ้าทิศยังเหลืออย่างน้อย (0.2 = 20%)"],
		["input.dead_zone", "stick_dead_zone", 0, 0.9, "Joystick dead zone (0.15 = 15% of the stick)", "ระยะที่จอยไม่ตอบสนอง (0.15 = 15% ของจอย)"],
		["numbers.rise", "numbers_rise", 0, 200, "Damage numbers rise this far (px)", "ตัวเลขดาเมจลอยขึ้นกี่ px"],
		["numbers.time", "numbers_time", 0.05, 5, "Damage numbers fade over (s)", "ตัวเลขดาเมจจางหายในกี่วินาที"],
		["numbers.merge", "numbers_merge", 0, 2, "Hits on one enemy within this time make one number (s)", "โดนศัตรูตัวเดียวกันภายในกี่วินาที รวมเป็นตัวเลขเดียว"],
		["numbers.max", "numbers_max", 1, 200, "Most damage numbers on screen", "ตัวเลขดาเมจบนจอได้มากสุดกี่ตัว"],
		["numbers.font_size", "numbers_font", 6, 40, "Damage number size (px)", "ขนาดตัวเลขดาเมจ (px)"],
		["numbers.heal_time", "heal_number_time", 0.1, 5, "Heal number at the HP bar shows for (s)", "ตัวเลขฟื้น HP ข้างแถบ HP แสดงนานกี่วินาที"],
		["spawn.safe_radius", "spawn_safe_radius", 0, 600, "Enemies never appear closer than this to the hero (px)", "ศัตรูไม่เกิดใกล้ฮีโร่กว่านี้ (px)"],
		["spawn.marker_time", "spawn_marker_time", 0, 5, "Ground marker before an enemy appears (s)", "สัญลักษณ์บนพื้นก่อนศัตรูเกิด (วินาที)"],
		["spawn.count_mult_combat", "spawn_count_mult_combat", 1, 10, "Combat, challenge and treasure rooms: enemies x this", "ห้องต่อสู้ ท้าทาย และสมบัติ: จำนวนศัตรูคูณเท่านี้"],
		["spawn.alive_mult_combat", "spawn_alive_mult_combat", 1, 10, "Combat, challenge and treasure rooms: alive at once x this", "ห้องต่อสู้ ท้าทาย และสมบัติ: ศัตรูที่อยู่พร้อมกันคูณเท่านี้"],
		["path.event_cooldown_rooms", "event_cooldown_rooms", 0, 50, "No Event card for this many rooms after an Event room", "หลังห้องเหตุการณ์ ไม่มีการ์ดเหตุการณ์กี่ห้อง"],
		["twist.min_room", "twist_min_room", 1, 100, "Twists can appear from this room", "สิ่งพิเศษเริ่มมีได้ตั้งแต่ห้องที่เท่าไร"],
		["twist.chance", "twist_chance", 0, 1, "Chance a combat card has a twist (0.4 = 40%)", "โอกาสที่การ์ดห้องต่อสู้มีสิ่งพิเศษ (0.4 = 40%)"],
		["twist.max_per_choice", "twist_max_per_choice", 0, 3, "Most twisted cards per path choice", "การ์ดที่มีสิ่งพิเศษได้มากสุดต่อการเลือก 1 ครั้ง"],
		["twist.swarm.count_mult", "swarm_count_mult", 1, 5, "Swarm: enemies x this", "ฝูงศัตรู: จำนวนศัตรูคูณเท่านี้"],
		["twist.swarm.hp_mult", "swarm_hp_mult", 0.05, 5, "Swarm: enemy HP x this", "ฝูงศัตรู: HP ศัตรูคูณเท่านี้"],
		["twist.swarm.gold_mult", "swarm_gold_mult", 1, 10, "Swarm: room-clear gold x this", "ฝูงศัตรู: ทองตอนเคลียร์ห้องคูณเท่านี้"],
		["twist.bounty.hp_mult", "bounty_hp_mult", 1, 20, "Bounty: marked enemy HP x this", "ค่าหัว: HP ศัตรูที่มีเครื่องหมายคูณเท่านี้"],
		["twist.bounty.coins", "bounty_coins", 0, 10000, "Bounty: coins for the marked enemy", "ค่าหัว: เหรียญที่ได้"],
		["twist.goblin.gold_min", "goblin_gold_min", 0, 10000, "Gold Goblin: least gold", "ก็อบลินทองคำ: ทองน้อยสุด"],
		["twist.goblin.gold_max", "goblin_gold_max", 0, 10000, "Gold Goblin: most gold", "ก็อบลินทองคำ: ทองมากสุด"],
		["twist.goblin.escape_time", "goblin_escape_time", 1, 120, "Gold Goblin escapes after (s)", "ก็อบลินทองคำหนีไปหลังกี่วินาที"],
		["twist.goblin.speed_mult", "goblin_speed_mult", 0.1, 3, "Gold Goblin speed x the hero base speed", "ความเร็วก็อบลินทองคำ คูณความเร็วพื้นฐานของฮีโร่"],
		["twist.goblin.hp", "goblin_hp", 1, 100000, "Gold Goblin HP", "HP ของก็อบลินทองคำ"],
		["twist.timed.limit", "timed_limit", 5, 600, "Time Trial: clear within (s)", "ท้าเวลา: ต้องเคลียร์ภายในกี่วินาที"],
		["twist.timed.gold_mult", "timed_gold_mult", 1, 10, "Time Trial: room gold x this", "ท้าเวลา: ทองของห้องคูณเท่านี้"],
		["twist.dark.radius", "dark_radius", 40, 600, "Darkness: lit radius around the hero (px)", "ความมืด: รัศมีที่มองเห็นรอบฮีโร่ (px)"],
		["twist.dark.alpha", "dark_alpha", 0, 1, "Darkness: how dark (0..1)", "ความมืด: มืดแค่ไหน (0 ถึง 1)"],
		["twist.dark.exp_mult", "dark_exp_mult", 1, 10, "Darkness: kill EXP x this", "ความมืด: EXP จากศัตรูคูณเท่านี้"],
		["twist.shrine.bonus", "shrine_bonus", 0, 5, "Shrine: blessing bonus (0.15 = +15%)", "ศาลเจ้า: โบนัสพร (0.15 = +15%)"],
		["twist.shrine.rooms", "shrine_rooms", 1, 20, "Shrine: the blessing lasts this many rooms", "ศาลเจ้า: พรอยู่ได้กี่ห้อง"],
		["skulls.max", "skulls_max", 1, 5, "Most skulls shown on a path card", "หัวกะโหลกบนการ์ดเส้นทางได้มากสุด"],
		["skulls.hardcore_add", "skulls_hardcore_add", 0, 5, "Hardcore: extra skulls from room 4", "ฮาร์ดคอร์: หัวกะโหลกเพิ่มตั้งแต่ห้อง 4"],
		["skulls.clock_stages", "skulls_clock_stages", 0, 100, "One extra skull per this many Heart Clock stages (0 = off)", "เพิ่มหัวกะโหลก 1 อันทุกกี่ขั้นของนาฬิกาหัวใจ (0 = ปิด)"],
		["divine.ray_speed", "divine_ray_speed", 0, 2, "Divine card rays: turns per second", "การ์ดระดับเทพ: แสงหมุนกี่รอบต่อวินาที"],
		["divine.sparkle_rate", "divine_sparkle_rate", 0, 60, "Divine card: sparkles per second", "การ์ดระดับเทพ: ประกายต่อวินาที"],
		["divine.aura_alpha", "divine_aura_alpha", 0, 1, "Divine weapon: hero aura opacity (0..1)", "อาวุธระดับเทพ: ความเข้มออร่ารอบฮีโร่ (0 ถึง 1)"],
		["ui.results.record_angle", "ui_record_angle", -45, 45, "Results: NEW RECORD stamp angle (degrees)", "หน้าสรุปผล: มุมเอียงตรา NEW RECORD (องศา)"],
		["ui.hero_card.portrait", "ui_hero_portrait", 48, 256, "Hero select: portrait size on a card (px)", "หน้าเลือกฮีโร่: ขนาดรูปฮีโร่บนการ์ด (px)"],
		["ui.results.weapon_tile", "ui_weapon_tile", 32, 112, "Results: weapon tile size (px)", "หน้าสรุปผล: ขนาดช่องอาวุธ (px)"],
		["divine.attack_sparkle", "divine_attack_sparkle", 0, 1, "Divine weapon: sparkle chance per attack (0.35 = 35%)", "อาวุธระดับเทพ: โอกาสเกิดประกายต่อการโจมตี (0.35 = 35%)"],
	]
	for item in fb:
		_add(item[0], feedback, item[1], null, item[2], item[3], item[4], item[5])
	for index in range(feedback.hardcore_ramp.size()):
		_add("mode.hardcore.ramp_%d" % (index + 1), feedback, "hardcore_ramp", index, 0, 1, "Hardcore room %d: share of the extra difficulty (1 + (m - 1) x this)" % (index + 1), "ฮาร์ดคอร์ ห้อง %d: ใช้ความยากเพิ่มกี่ส่วน (1 + (m - 1) x ค่านี้)" % (index + 1))
	var twist_th := {"swarm": "ฝูงศัตรู", "bounty": "ค่าหัว", "goblin": "ก็อบลินทองคำ", "timed": "ท้าเวลา", "dark": "ความมืด", "cursed": "คำสาป", "escort": "ผู้คุ้มกันชั้นยอด", "shrine": "ศาลเจ้า"}
	for twist_id in FeedbackConfig.TWIST_IDS:
		var twist_name: String = twist_th.get(twist_id, twist_id)
		_add("twist.%s.enabled" % twist_id, feedback, "twist_enabled", twist_id, 0, 1, "Twist %s: 1 = on, 0 = off" % twist_id, "สิ่งพิเศษ %s: 1 = เปิด 0 = ปิด" % twist_name, true)
		_add("twist.%s.weight" % twist_id, feedback, "twist_weight", twist_id, 0, 100000, "Twist %s: roll weight" % twist_id, "สิ่งพิเศษ %s: น้ำหนักการสุ่ม (ยิ่งมากยิ่งออกบ่อย)" % twist_name, true)
		_add("twist.%s.skulls" % twist_id, feedback, "twist_skulls", twist_id, 0, 5, "Twist %s: skulls added to the room" % twist_id, "สิ่งพิเศษ %s: หัวกะโหลกที่เพิ่มให้ห้อง" % twist_name, true)
	for room_id in ["combat", "challenge", "elite", "treasure", "mini_boss", "final_boss"]:
		_add("grade.par.%s" % room_id, difficulty, "grade_par", room_id, 1, 3600, "Grade: par time for a %s room (s)" % room_id, "เกรด: เวลามาตรฐานห้อง%s (วินาที)" % ROOM_TH.get(room_id, room_id))
