class_name DungeonGenerator
extends RefCounted
## v0.7: 12 rooms. Room 1 is Combat, room 6 the Mini Boss, room 12 the Final Boss (1-based).
## Rooms 2-5 and 7-11 start as Combat placeholders and are rebuilt by build_room()
## when the player picks a path card.
## v0.8 Endless: no last room. generate() makes the first batch of `boss_every` rooms and
## extend() adds the next batch; every 10th room is a boss and each batch is one tier harder.
## v0.8.5 Boss Rush: 8 boss rooms, the 4 Mini Bosses in theme order (RoomTheme.IDS) then the
## 4 Final Bosses, each in its theme's arena.

const ROOM_COMBAT := "combat"
const ROOM_ELITE := "elite"
const ROOM_CHALLENGE := "challenge"
const ROOM_TREASURE := "treasure"
const ROOM_SHOP := "shop"
const ROOM_REST := "rest"
const ROOM_EVENT := "event"
const ROOM_MINI_BOSS := "mini_boss"
const ROOM_FINAL_BOSS := "final_boss"
const PATH_ROOM_TYPES := [ROOM_COMBAT, ROOM_ELITE, ROOM_CHALLENGE, ROOM_TREASURE, ROOM_SHOP, ROOM_REST, ROOM_EVENT]
const BOSS_ROOM_TYPES := [ROOM_MINI_BOSS, ROOM_FINAL_BOSS]

# Kept for older tooling; in v0.7 these are real path rooms (see PATH_ROOM_TYPES).
const RESERVED_ROOM_TYPES := [&"shop", &"treasure", &"healing", &"event"]
## The three original templates (each keeps 3 visual variants). All layouts: GameData.layout_ids().
const TEMPLATES := [&"open", &"cross", &"corners"]
const THEMES := RoomTheme.IDS

var config: RunConfig = GameData.run_config()
var mode: RunModeDefinition = GameData.mode("normal")


func _init(run_mode: RunModeDefinition = null) -> void:
	if run_mode != null:
		mode = run_mode


func generate(run_seed: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var theme_start := rng.randi_range(0, THEMES.size() - 1)
	var rooms: Array[Dictionary] = []
	if mode.boss_rush:
		# Fixed theme order, so every Boss Rush meets the bosses in the same order.
		_add_rooms(rooms, mode.rush_rooms().size(), run_seed, 0, rng)
		return rooms
	_add_rooms(rooms, mode.boss_every if mode.endless else config.total_rooms, run_seed, theme_start, rng)
	return rooms


## Endless: appends the next batch of rooms (path placeholders, then a boss).
func extend(rooms: Array[Dictionary], run_seed: int) -> void:
	if not mode.endless or rooms.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed + rooms.size() * 104729
	_add_rooms(rooms, mode.boss_every, run_seed, int(rooms[0].get("theme_start", 0)), rng)


func _add_rooms(rooms: Array[Dictionary], count: int, run_seed: int, theme_start: int, rng: RandomNumberGenerator) -> void:
	var previous_layout := String(rooms[-1].template) if not rooms.is_empty() else ""
	for _i in range(count):
		var index := rooms.size()
		var room_type := fixed_room_type(index)
		if room_type == "":
			room_type = ROOM_COMBAT
		var room := build_room(index, room_type, run_seed, theme_start, rng, previous_layout)
		room["path_slot"] = index != 0 and room_type == ROOM_COMBAT
		previous_layout = String(room.template)
		rooms.append(room)


## Boss type of a 0-based room index in this mode, or "".
func fixed_room_type(index: int) -> String:
	if mode.endless:
		return mode.endless_boss_type(index + 1)
	if mode.boss_rush:
		return mode.rush_boss_type(index + 1)
	if index == config.mini_boss_room - 1:
		return ROOM_MINI_BOSS
	if index == config.final_boss_room - 1:
		return ROOM_FINAL_BOSS
	return ""


## 1-based room number for a 0-based index.
static func room_number(index: int) -> int:
	return index + 1


func is_fixed_slot(index: int) -> bool:
	return index == 0 or fixed_room_type(index) != ""


## Layouts allowed for a room type (RunConfig.layout_rules; unlisted types may use any layout).
func allowed_layouts(room_type: String) -> Array[String]:
	var result: Array[String] = []
	if config.layout_rules.has(room_type):
		for layout_id in config.layout_rules[room_type]:
			result.append(String(layout_id))
	else:
		result = GameData.layout_ids()
	return result


## Picks a layout for the room type that differs from the previous room's layout.
## v0.8.4: layouts that favour other themes are skipped (RoomLayoutDefinition.themes).
func pick_layout(room_type: String, rng: RandomNumberGenerator, previous_layout := "", theme_id := "") -> String:
	var choices := allowed_layouts(room_type)
	if theme_id != "":
		var themed: Array[String] = []
		for layout_id in choices:
			if GameData.layout(layout_id).allows_theme(theme_id):
				themed.append(layout_id)
		if not themed.is_empty():
			choices = themed
	if choices.size() > 1:
		choices.erase(previous_layout)
	return choices[rng.randi_range(0, choices.size() - 1)]


## twist: v0.8.2b Room Twist id ("" for none). Swarm and Elite Escort change the counts here.
func build_room(index: int, room_type: String, run_seed: int, theme_start: int, rng: RandomNumberGenerator, previous_layout := "", twist := "") -> Dictionary:
	var room := {
		"type": room_type,
		"theme": String(THEMES[(theme_start + index) % THEMES.size()]),
		"theme_start": theme_start,
		"visual_variant": posmod(run_seed + index * 17, 3),
		"spawn_offset": rng.randi_range(0, 3),
	}
	# Endless ramps gently inside each tier (like Normal) and steps up per tier.
	var ramp_index := index % maxi(1, mode.boss_every) if mode.endless else index
	var tier := mode.tier_for_index(index)
	var step := float(ramp_index) * config.ramp_span_steps / maxf(1.0, config.ramp_span_rooms)
	room["enemy_count"] = mini(config.enemy_count_start + floori(float(ramp_index) * float(config.enemy_count_cap - config.enemy_count_start) / maxf(1.0, config.ramp_span_rooms)), config.enemy_count_cap)
	room["spawn_interval"] = maxf(config.spawn_interval_min, config.spawn_interval_start - step * config.spawn_interval_step)
	room["max_active"] = mini(config.max_active_start + int(step) / 2, config.max_active_cap)
	match room_type:
		ROOM_MINI_BOSS:
			room["enemy_count"] = 1
			room["max_active"] = 1
		ROOM_FINAL_BOSS:
			room["enemy_count"] = 1
			room["max_active"] = 1
		ROOM_ELITE:
			room["enemy_count"] = rng.randi_range(config.elite_enemy_min, config.elite_enemy_max)
			room["max_active"] = room["enemy_count"]
			room["elite"] = true
		ROOM_TREASURE:
			room["enemy_count"] = config.treasure_enemy_count
		ROOM_SHOP, ROOM_REST, ROOM_EVENT:
			room["enemy_count"] = 0
			room["max_active"] = 0
	if tier > 0 and int(room["enemy_count"]) > 0 and room_type not in BOSS_ROOM_TYPES:
		room["enemy_count"] = mini(int(room["enemy_count"]) + tier * mode.tier_enemy_count_add, maxi(mode.tier_enemy_count_cap, int(room["enemy_count"])))
		room["spawn_interval"] = float(room["spawn_interval"]) / (1.0 + mode.tier_spawn_speed_add * tier)
		if room_type == ROOM_ELITE:
			room["max_active"] = room["enemy_count"]
	# v0.8.2: denser rooms. Enemy count and the alive-at-once ramp are multiplied (boss rooms
	# excluded); alive at once is capped (Endless: +1 per tier up to the max). The spawn
	# interval stays as it was. v0.8.2b: combat, challenge and treasure rooms use
	# spawn.count_mult_combat / alive_mult_combat (x2.5); elite rooms keep spawn.count_mult (x4).
	# Kill EXP and gold are divided by the same multiplier (room "reward_div"), so a room's
	# total stays about the same.
	if room_type not in BOSS_ROOM_TYPES and int(room["enemy_count"]) > 0:
		var difficulty := GameData.difficulty()
		var feedback := GameData.feedback()
		var cap := difficulty.alive_cap(tier)
		var count_mult := difficulty.spawn_count_mult if room_type == ROOM_ELITE else feedback.spawn_count_mult_combat
		var alive_mult := difficulty.spawn_alive_mult if room_type == ROOM_ELITE else feedback.spawn_alive_mult_combat
		if twist == "swarm":
			count_mult *= feedback.swarm_count_mult
			alive_mult *= feedback.swarm_count_mult
		room["enemy_count"] = maxi(1, roundi(int(room["enemy_count"]) * count_mult))
		room["reward_div"] = count_mult
		if room_type == ROOM_ELITE:
			room["max_active"] = mini(int(room["enemy_count"]), cap)
		else:
			room["max_active"] = mini(maxi(1, roundi(int(room["max_active"]) * alive_mult)), cap)
		if twist == "escort":
			# One elite joins the room (spawned last, see the controller's archetype plan).
			room["enemy_count"] = int(room["enemy_count"]) + 1
			room["escort"] = true
	if twist != "":
		room["twist"] = twist
	room["tier"] = tier
	room["template"] = pick_layout(room_type, rng, previous_layout, String(room["theme"]))
	# v0.8.4: boss rooms use their theme's hand-made arena (the pick above keeps the seed order).
	if room_type in BOSS_ROOM_TYPES:
		room["template"] = GameData.arena_id(String(room["theme"]))
	return room
