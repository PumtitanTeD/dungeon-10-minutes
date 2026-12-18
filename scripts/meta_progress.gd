class_name MetaProgress
extends RefCounted
## Persistent progress between runs: user://progress.cfg (ConfigFile, version 3).
## Separate from user://menu_settings.cfg, which this class never touches.
## Version 1 saves (v0.7) and version 2 saves (v0.8.0-0.8.4) are migrated on load and saved
## again as version 3.
## A missing, unreadable or unknown-version file starts fresh without crashing;
## the next save overwrites it.
##
## v0.8 adds: the stash (stored here locally; moves to the server in v0.9), per-mode stats
## and a list of run results (each result is uploaded by v0.9).
## v0.8.5 (version 3) adds per-hero XP (levels) and the earned colour skin toggle per hero.

const VERSION := 3
const DEFAULT_PATH := "user://progress.cfg"
## Used automatically when the game runs from a test script (--script), so tests never
## read or write the real save. Wiped on first load in each test process.
const TEST_PATH := "user://test_progress.cfg"
const SECTION := "progress"
const ENDLESS := "endless"
const BOSS_RUSH := "boss_rush"

static var save_path := TEST_PATH if is_test_run() else DEFAULT_PATH
static var _test_file_reset := false
## "new", "loaded", "migrated" (version 1 upgraded) or "corrupt" (read but rejected).
static var load_status := "new"
static var _loaded := false
static var _data: Dictionary = {}


static func defaults() -> Dictionary:
	return {
		"coins": 0,
		"unlocked_heroes": [],
		"meta_levels": {},
		"unlocked_cards": [],
		## Normal mode best victory time (kept from version 1; also in mode_stats.normal).
		"best_time": 0.0,
		## All modes.
		"wins": 0,
		"runs_played": 0,
		## Intro slideshow plays automatically until this is true. Optional: older
		## version-1 saves without it load as false and show the intro once.
		"intro_seen": false,
		## Stash items: {"uid": int, "type": String, "rarity": int, "fused": bool}.
		"stash": [],
		"stash_next_id": 1,
		## Stash uid pre-selected for the next run ("Bring on next run"), or -1.
		"bring_next": -1,
		## mode id -> {"runs", "wins", "best_time", "best_floor", "best_floor_time"}.
		"mode_stats": {},
		## Every run result (see record_run), oldest first.
		"results": [],
		"result_next_id": 1,
		## v0.8.5: hero id -> total hero XP, and hero id -> colour skin on (true) / off.
		"hero_xp": {},
		"hero_skin": {},
	}


static func empty_mode_stats() -> Dictionary:
	return {"runs": 0, "wins": 0, "best_time": 0.0, "best_floor": 0, "best_floor_time": 0.0, "best_bosses": 0, "best_bosses_time": 0.0}


static func is_test_run() -> bool:
	var args := OS.get_cmdline_args()
	return args.has("--script") or args.has("-s")


static func ensure_loaded() -> void:
	if not _loaded:
		load_progress()


static func load_progress() -> void:
	if save_path == TEST_PATH and not _test_file_reset:
		_test_file_reset = true
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	_loaded = true
	_data = defaults()
	if not FileAccess.file_exists(save_path):
		load_status = "new"
		return
	var config := ConfigFile.new()
	var version := -1
	if config.load(save_path) == OK:
		version = int(config.get_value(SECTION, "version", -1))
	if version != 1 and version != 2 and version != VERSION:
		load_status = "corrupt"
		return
	var parsed := defaults()
	parsed.coins = maxi(0, int(config.get_value(SECTION, "coins", 0)))
	parsed.unlocked_heroes = _string_list(config.get_value(SECTION, "unlocked_heroes", []))
	parsed.unlocked_cards = _string_list(config.get_value(SECTION, "unlocked_cards", []))
	var levels: Variant = config.get_value(SECTION, "meta_levels", {})
	if levels is Dictionary:
		for key in levels:
			parsed.meta_levels[String(key)] = maxi(0, int(levels[key]))
	parsed.best_time = maxf(0.0, float(config.get_value(SECTION, "best_time", 0.0)))
	parsed.wins = maxi(0, int(config.get_value(SECTION, "wins", 0)))
	parsed.runs_played = maxi(0, int(config.get_value(SECTION, "runs_played", 0)))
	parsed.intro_seen = bool(config.get_value(SECTION, "intro_seen", false))
	if version == 1:
		_migrate_v1(parsed)
		_data = parsed
		load_status = "migrated"
		save_progress()
		return
	parsed.stash = _stash_list(config.get_value(SECTION, "stash", []))
	parsed.stash_next_id = maxi(1, int(config.get_value(SECTION, "stash_next_id", 1)))
	for item in parsed.stash:
		parsed.stash_next_id = maxi(parsed.stash_next_id, int(item.uid) + 1)
	parsed.bring_next = int(config.get_value(SECTION, "bring_next", -1))
	var stats: Variant = config.get_value(SECTION, "mode_stats", {})
	if stats is Dictionary:
		for mode_id in stats:
			if stats[mode_id] is Dictionary:
				parsed.mode_stats[String(mode_id)] = _clean_stats(stats[mode_id])
	var results: Variant = config.get_value(SECTION, "results", [])
	if results is Array:
		for entry in results:
			if entry is Dictionary and entry.has("id") and entry.has("mode"):
				parsed.results.append((entry as Dictionary).duplicate(true))
	parsed.result_next_id = maxi(1, int(config.get_value(SECTION, "result_next_id", 1)))
	for entry in parsed.results:
		parsed.result_next_id = maxi(parsed.result_next_id, int(entry.id) + 1)
	if _find_stash(parsed.stash, int(parsed.bring_next)) < 0:
		parsed.bring_next = -1
	# Version 2 had no hero XP or skins: they start empty (every hero at level 0).
	var hero_xp_saved: Variant = config.get_value(SECTION, "hero_xp", {})
	if hero_xp_saved is Dictionary:
		for hero_id in hero_xp_saved:
			if GameData.hero(String(hero_id)) != null:
				parsed.hero_xp[String(hero_id)] = maxi(0, int(hero_xp_saved[hero_id]))
	var hero_skin_saved: Variant = config.get_value(SECTION, "hero_skin", {})
	if hero_skin_saved is Dictionary:
		for hero_id in hero_skin_saved:
			if GameData.hero(String(hero_id)) != null:
				parsed.hero_skin[String(hero_id)] = bool(hero_skin_saved[hero_id])
	_data = parsed
	if version == 2:
		load_status = "migrated"
		save_progress()
		return
	load_status = "loaded"


## Version 1 had one mode (Normal): its totals become Normal's stats, and its best time is
## kept as one result marked "migrated" (no hero or date was saved in version 1).
static func _migrate_v1(parsed: Dictionary) -> void:
	var normal := empty_mode_stats()
	normal.runs = int(parsed.runs_played)
	normal.wins = int(parsed.wins)
	normal.best_time = float(parsed.best_time)
	parsed.mode_stats["normal"] = normal
	if float(parsed.best_time) > 0.0:
		parsed.results.append({
			"id": 1, "mode": "normal", "hero": "", "victory": true, "time": float(parsed.best_time),
			"floor": GameData.run_config().total_rooms, "tier": 0, "used_stash_item": {},
			"version": "0.7", "date": "", "migrated": true,
		})
		parsed.result_next_id = 2


static func _clean_stats(value: Dictionary) -> Dictionary:
	var stats := empty_mode_stats()
	stats.runs = maxi(0, int(value.get("runs", 0)))
	stats.wins = maxi(0, int(value.get("wins", 0)))
	stats.best_time = maxf(0.0, float(value.get("best_time", 0.0)))
	stats.best_floor = maxi(0, int(value.get("best_floor", 0)))
	stats.best_floor_time = maxf(0.0, float(value.get("best_floor_time", 0.0)))
	stats.best_bosses = maxi(0, int(value.get("best_bosses", 0)))
	stats.best_bosses_time = maxf(0.0, float(value.get("best_bosses_time", 0.0)))
	if value.has("best_grade"):
		stats["best_grade"] = String(value.best_grade)
	return stats


static func _string_list(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is Array or value is PackedStringArray:
		for entry in value:
			if not result.has(String(entry)):
				result.append(String(entry))
	return result


## Valid stash entries only (known weapon or fused recipe, rarity in range, unique uid).
static func _stash_list(value: Variant) -> Array:
	var result := []
	if not value is Array:
		return result
	var seen := {}
	for entry in value:
		if not entry is Dictionary:
			continue
		var item := make_stash_item(int(entry.get("uid", 0)), String(entry.get("type", "")), int(entry.get("rarity", -1)), bool(entry.get("fused", false)))
		if item.is_empty() or seen.has(item.uid):
			continue
		seen[item.uid] = true
		result.append(item)
	return result


## {} when the type or rarity is not valid.
static func make_stash_item(uid: int, weapon_type: String, rarity: int, fused: bool) -> Dictionary:
	if uid <= 0 or rarity < 0 or rarity >= M3RunState.RARITIES.size():
		return {}
	if fused and GameData.recipe(weapon_type) == null:
		return {}
	if not fused and GameData.weapon(weapon_type) == null:
		return {}
	return {"uid": uid, "type": weapon_type, "rarity": rarity, "fused": fused}


static func save_progress() -> bool:
	ensure_loaded()
	var config := ConfigFile.new()
	config.set_value(SECTION, "version", VERSION)
	config.set_value(SECTION, "coins", int(_data.coins))
	config.set_value(SECTION, "unlocked_heroes", PackedStringArray(_data.unlocked_heroes))
	config.set_value(SECTION, "meta_levels", _data.meta_levels.duplicate())
	config.set_value(SECTION, "unlocked_cards", PackedStringArray(_data.unlocked_cards))
	config.set_value(SECTION, "best_time", float(_data.best_time))
	config.set_value(SECTION, "wins", int(_data.wins))
	config.set_value(SECTION, "runs_played", int(_data.runs_played))
	config.set_value(SECTION, "intro_seen", bool(_data.intro_seen))
	config.set_value(SECTION, "stash", _data.stash.duplicate(true))
	config.set_value(SECTION, "stash_next_id", int(_data.stash_next_id))
	config.set_value(SECTION, "bring_next", int(_data.bring_next))
	config.set_value(SECTION, "mode_stats", _data.mode_stats.duplicate(true))
	config.set_value(SECTION, "results", _data.results.duplicate(true))
	config.set_value(SECTION, "result_next_id", int(_data.result_next_id))
	config.set_value(SECTION, "hero_xp", _data.hero_xp.duplicate())
	config.set_value(SECTION, "hero_skin", _data.hero_skin.duplicate())
	return config.save(save_path) == OK


static func snapshot() -> Dictionary:
	ensure_loaded()
	return _data.duplicate(true)


static func intro_seen() -> bool:
	ensure_loaded()
	return bool(_data.intro_seen)


static func mark_intro_seen() -> void:
	ensure_loaded()
	if not bool(_data.intro_seen):
		_data.intro_seen = true
		save_progress()


static func coins() -> int:
	ensure_loaded()
	return int(_data.coins)


static func level(upgrade_id: String) -> int:
	ensure_loaded()
	return int(_data.meta_levels.get(upgrade_id, 0))


static func price(upgrade: MetaUpgradeDefinition) -> int:
	return upgrade.price_for_level(level(upgrade.id))


static func is_maxed(upgrade: MetaUpgradeDefinition) -> bool:
	return level(upgrade.id) >= upgrade.max_level


static func can_buy(upgrade: MetaUpgradeDefinition) -> bool:
	return upgrade != null and not is_maxed(upgrade) and coins() >= price(upgrade)


## Spends coins, applies the unlock, and saves immediately.
static func buy(upgrade_id: String) -> bool:
	var upgrade := GameData.meta_upgrade(upgrade_id)
	if not can_buy(upgrade):
		return false
	_data.coins = coins() - price(upgrade)
	_data.meta_levels[upgrade.id] = level(upgrade.id) + 1
	match upgrade.kind:
		"card":
			if not _data.unlocked_cards.has(upgrade.unlocks):
				_data.unlocked_cards.append(upgrade.unlocks)
		"hero":
			if not _data.unlocked_heroes.has(upgrade.unlocks):
				_data.unlocked_heroes.append(upgrade.unlocks)
	save_progress()
	return true


static func is_hero_unlocked(hero_id: String) -> bool:
	var hero := GameData.hero(hero_id)
	if hero == null:
		return false
	if not hero.locked_by_default:
		return true
	ensure_loaded()
	return _data.unlocked_heroes.has(hero_id)


static func unlocked_cards() -> Array[String]:
	ensure_loaded()
	var result: Array[String] = []
	result.assign(_data.unlocked_cards)
	return result


# --- Stash ----------------------------------------------------------------------

static func stash() -> Array[Dictionary]:
	ensure_loaded()
	var result: Array[Dictionary] = []
	for item in _data.stash:
		result.append((item as Dictionary).duplicate())
	return result


static func stash_capacity() -> int:
	return GameData.progress_config().stash_capacity


static func stash_full() -> bool:
	ensure_loaded()
	return _data.stash.size() >= stash_capacity()


static func _find_stash(items: Array, uid: int) -> int:
	for index in range(items.size()):
		if int(items[index].uid) == uid:
			return index
	return -1


static func stash_item(uid: int) -> Dictionary:
	ensure_loaded()
	var index := _find_stash(_data.stash, uid)
	return (_data.stash[index] as Dictionary).duplicate() if index >= 0 else {}


## Adds an item and saves. Returns its uid, or -1 when the stash is full or the item is invalid.
static func stash_add(weapon_type: String, rarity: int, fused := false) -> int:
	ensure_loaded()
	if stash_full():
		return -1
	var item := make_stash_item(int(_data.stash_next_id), weapon_type, rarity, fused)
	if item.is_empty():
		return -1
	_data.stash_next_id = int(_data.stash_next_id) + 1
	_data.stash.append(item)
	save_progress()
	return int(item.uid)


static func sell_price(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	return GameData.progress_config().sell_price(int(item.rarity), bool(item.get("fused", false)))


## Sells a stash item for coins and saves. The UI asks for confirmation first.
## Returns the coins gained (0 when the uid is not in the stash).
static func sell(uid: int) -> int:
	ensure_loaded()
	var index := _find_stash(_data.stash, uid)
	if index < 0:
		return 0
	var value := sell_price(_data.stash[index])
	_data.stash.remove_at(index)
	if int(_data.bring_next) == uid:
		_data.bring_next = -1
	_data.coins = coins() + value
	save_progress()
	return value


## Full stash after a Hardcore win: sells stash item `uid` for its normal price and puts the
## extracted weapon in its place, in one save. Returns the coins gained, or -1 (nothing changes)
## when the uid is not in the stash or the new item is invalid.
static func replace_stash_item(uid: int, weapon_type: String, rarity: int, fused := false) -> int:
	ensure_loaded()
	var index := _find_stash(_data.stash, uid)
	var item := make_stash_item(int(_data.stash_next_id), weapon_type, rarity, fused)
	if index < 0 or item.is_empty():
		return -1
	var value := sell_price(_data.stash[index])
	_data.stash.remove_at(index)
	if int(_data.bring_next) == uid:
		_data.bring_next = -1
	_data.coins = coins() + value
	_data.stash_next_id = int(_data.stash_next_id) + 1
	_data.stash.append(item)
	save_progress()
	return value


## Removes the item a run brings in (it is used up) and saves. {} when not found.
static func take_stash_item(uid: int) -> Dictionary:
	ensure_loaded()
	var index := _find_stash(_data.stash, uid)
	if index < 0:
		return {}
	var item: Dictionary = (_data.stash[index] as Dictionary).duplicate()
	_data.stash.remove_at(index)
	if int(_data.bring_next) == uid:
		_data.bring_next = -1
	save_progress()
	return item


static func bring_next() -> int:
	ensure_loaded()
	return int(_data.bring_next)


## Marks a stash item to pre-select for the next run (-1 clears). Saves.
static func set_bring_next(uid: int) -> bool:
	ensure_loaded()
	if uid != -1 and _find_stash(_data.stash, uid) < 0:
		return false
	_data.bring_next = uid
	save_progress()
	return true


# --- Runs and records -----------------------------------------------------------

static func mode_stats(mode_id: String) -> Dictionary:
	ensure_loaded()
	return (_data.mode_stats.get(mode_id, empty_mode_stats()) as Dictionary).duplicate()


## Banks the run's coins and stats, stores the result, then saves. Coins are kept on death.
## details: mode, hero, floor, tier, used_stash_item, bosses, hero_xp (all optional; mode
## defaults to Normal). hero_xp is added to the hero's total (v0.8.5).
## Returns true when the run beats the mode's record (Normal and Hardcore: best victory time;
## Endless: best floor, time breaks ties; Boss Rush: most bosses, time breaks ties).
static func record_run(coins_earned: int, victory: bool, run_time: float, details := {}) -> bool:
	ensure_loaded()
	var mode_id := String(details.get("mode", "normal"))
	if not GameData.mode_ids().has(mode_id):
		mode_id = "normal"
	var floor_reached := maxi(0, int(details.get("floor", 0)))
	_data.coins = coins() + maxi(0, coins_earned)
	_data.runs_played = int(_data.runs_played) + 1
	if victory:
		_data.wins = int(_data.wins) + 1
	var stats := mode_stats(mode_id)
	stats.runs = int(stats.runs) + 1
	if victory:
		stats.wins = int(stats.wins) + 1
	var new_record := false
	var bosses := maxi(0, int(details.get("bosses", 0)))
	if mode_id == BOSS_RUSH:
		var best_bosses := int(stats.best_bosses)
		if bosses > 0 and (bosses > best_bosses or (bosses == best_bosses and run_time < float(stats.best_bosses_time))):
			new_record = true
			stats.best_bosses = bosses
			stats.best_bosses_time = run_time
	elif mode_id == ENDLESS:
		var best_floor := int(stats.best_floor)
		if floor_reached > 0 and (floor_reached > best_floor or (floor_reached == best_floor and run_time < float(stats.best_floor_time))):
			new_record = true
			stats.best_floor = floor_reached
			stats.best_floor_time = run_time
	elif victory:
		if float(stats.best_time) <= 0.0 or run_time < float(stats.best_time):
			new_record = true
			stats.best_time = run_time
	# v0.8.2: best run grade per mode (S best .. D).
	var grade := String(details.get("grade", ""))
	if grade != "" and (String(stats.get("best_grade", "")) == "" or float(M3RunState.GRADE_POINTS.get(grade, -1.0)) > float(M3RunState.GRADE_POINTS.get(String(stats.get("best_grade", "")), -1.0))):
		stats["best_grade"] = grade
	_data.mode_stats[mode_id] = stats
	if mode_id == "normal" and victory and (float(_data.best_time) <= 0.0 or run_time < float(_data.best_time)):
		_data.best_time = run_time
	var used: Variant = details.get("used_stash_item", {})
	_data.results.append({
		"id": int(_data.result_next_id),
		"mode": mode_id,
		"hero": String(details.get("hero", "")),
		"victory": victory,
		"time": run_time,
		"floor": floor_reached,
		"tier": maxi(0, int(details.get("tier", 0))),
		"bosses": bosses,
		"used_stash_item": (used as Dictionary).duplicate() if used is Dictionary else {},
		"grade": String(details.get("grade", "")),
		"grades": (details.get("grades", []) as Array).duplicate() if details.get("grades", []) is Array else [],
		"version": GameData.GAME_VERSION,
		"date": Time.get_datetime_string_from_system(true),
	})
	_data.result_next_id = int(_data.result_next_id) + 1
	var hero_id := String(details.get("hero", ""))
	if GameData.hero(hero_id) != null and int(details.get("hero_xp", 0)) > 0:
		_data.hero_xp[hero_id] = hero_xp(hero_id) + int(details.hero_xp)
	_prune_results()
	save_progress()
	return new_record


static func results() -> Array[Dictionary]:
	ensure_loaded()
	var list: Array[Dictionary] = []
	for entry in _data.results:
		list.append((entry as Dictionary).duplicate(true))
	return list


## Best local results for a mode. Normal/Hardcore: victories by time (fastest first).
## Endless: highest floor first, then fastest. Boss Rush: most bosses beaten, then fastest.
static func top_results(mode_id: String, count := -1) -> Array[Dictionary]:
	ensure_loaded()
	if count < 0:
		count = GameData.progress_config().records_shown
	var list: Array[Dictionary] = []
	for entry in _data.results:
		if String(entry.mode) != mode_id:
			continue
		if mode_id == BOSS_RUSH:
			if int(entry.get("bosses", 0)) <= 0:
				continue
		elif mode_id != ENDLESS and not bool(entry.get("victory", false)):
			continue
		if mode_id == ENDLESS and int(entry.get("floor", 0)) <= 0:
			continue
		list.append((entry as Dictionary).duplicate(true))
	if mode_id == BOSS_RUSH:
		list.sort_custom(_rush_better)
	elif mode_id == ENDLESS:
		list.sort_custom(_endless_better)
	else:
		list.sort_custom(_time_better)
	return list.slice(0, count)


static func _time_better(a: Dictionary, b: Dictionary) -> bool:
	if not is_equal_approx(float(a.time), float(b.time)):
		return float(a.time) < float(b.time)
	return int(a.id) < int(b.id)


static func _rush_better(a: Dictionary, b: Dictionary) -> bool:
	if int(a.get("bosses", 0)) != int(b.get("bosses", 0)):
		return int(a.get("bosses", 0)) > int(b.get("bosses", 0))
	return _time_better(a, b)


static func _endless_better(a: Dictionary, b: Dictionary) -> bool:
	if int(a.floor) != int(b.floor):
		return int(a.floor) > int(b.floor)
	return _time_better(a, b)


## Keeps the save small: drops the oldest results that are not in any mode's top list.
static func _prune_results() -> void:
	var limit := maxi(1, GameData.progress_config().results_kept)
	if _data.results.size() <= limit:
		return
	var keep := {}
	for mode_id in GameData.mode_ids():
		for entry in top_results(mode_id):
			keep[int(entry.id)] = true
	var index := 0
	while _data.results.size() > limit and index < _data.results.size():
		if keep.has(int(_data.results[index].id)):
			index += 1
		else:
			_data.results.remove_at(index)
	while _data.results.size() > limit:
		_data.results.remove_at(0)


# --- v0.8.5 hero levels and colour skins ----------------------------------------

static func hero_xp(hero_id: String) -> int:
	ensure_loaded()
	return int(_data.hero_xp.get(hero_id, 0))


static func hero_level(hero_id: String) -> int:
	return GameData.progress_config().hero_level_for(hero_xp(hero_id))


## {"level", "max", "into" (XP inside the current level), "need" (XP for the next level; 0 at max)}.
static func hero_level_info(hero_id: String) -> Dictionary:
	var config := GameData.progress_config()
	var xp := hero_xp(hero_id)
	var level_number := config.hero_level_for(xp)
	var maxed := level_number >= config.hero_max_level
	return {
		"level": level_number,
		"max": config.hero_max_level,
		"into": 0 if maxed else xp - config.hero_xp_total(level_number),
		"need": 0 if maxed else config.hero_xp_step_for(level_number + 1),
	}


static func hero_skin_unlocked(hero_id: String) -> bool:
	return hero_level(hero_id) >= GameData.progress_config().hero_skin_level


## The colour skin shows only while it is unlocked and switched on.
static func hero_skin_on(hero_id: String) -> bool:
	ensure_loaded()
	return hero_skin_unlocked(hero_id) and bool(_data.hero_skin.get(hero_id, false))


## Switches the colour skin (saves). False when it is still locked.
static func set_hero_skin(hero_id: String, on: bool) -> bool:
	if GameData.hero(hero_id) == null or not hero_skin_unlocked(hero_id):
		return false
	_data.hero_skin[hero_id] = on
	save_progress()
	return true


# --- Test-only API (not reachable from the shipped UI) ------------------------

static func set_coins_for_test(value: int) -> void:
	ensure_loaded()
	_data.coins = maxi(0, value)
	save_progress()


static func set_hero_xp_for_test(hero_id: String, value: int) -> void:
	ensure_loaded()
	_data.hero_xp[hero_id] = maxi(0, value)
	save_progress()


static func use_path_for_test(path: String) -> void:
	save_path = path
	_loaded = false
	_data = {}
