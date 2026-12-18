extends SceneTree
## v0.8.2 balance bot (REPORT ONLY, do not tune from it alone). Seeded runs through the real
## run-state rules: path cards by data weights, x4 rooms and alive ramp, Heart Clock scaling,
## kill rewards / 4, room rewards and pick 1 of 3, grades and grade rewards, flasks, rest,
## shop flask, Hardcore and Endless multipliers. The FIGHT is a MODEL (INFERRED):
##   clear time = enemy HP / (bot DPS x uptime) + approach, at least the spawn time;
##   hits taken = attackers (tokens) x attack rate x bot hit chance x time, capped by i-frames.
## Every assumption is a constant below. Output: builds/v082-balance/report.md (+ JSON line).
## v0.8.2b: combat rooms x2.5 (elite x4) with the room's own reward divider, the Hardcore
## first-rooms ramp, no Shop rooms; after a cleared fight room the bot buys a flask at the
## path-screen shop when it holds fewer than 2 and has the gold. Room Twists are NOT modelled.
## v0.8.3: boss rooms use the per-skill boss fight model (tools/boss_fight_model.gd, INFERRED):
## real phases, skill picks, wind-ups, the hit cap and the Ultimate timer, with a hit chance per
## opportunity; hits land one by one (flasks and Second Wind in between). The report adds boss
## fight times, the HP needed for the owner's fight-length targets (Mini 25 s, Final 45 s in
## Normal) and each Mini Boss's full-HP survival. Output: builds/v083-balance/report.md.
##   godot --headless --path . --script res://tools/v082_balance_bot.gd

const RUNS := {"normal": 120, "hardcore": 120, "endless": 60}
const BASELINE_RUNS := 60
const FIRST_SEED := 82000
const ENDLESS_MAX_ROOMS := 80
# Fight model (assumed; tune against tester data, not against this bot).
const UPTIME := 0.55            # share of time the bot's weapons hit something
const MULTI_HIT := 1.4          # average enemies hit per attack in dense rooms (sword/whip/staff)
const APPROACH := 4.0           # seconds to engage and reach the last enemy
const WALK := 3.0               # cleared room: walking to the exit (clock still runs)
const MENU := 6.0               # cards and modals (clock paused; counted in run time)
const NON_FIGHT := 10.0         # shop / rest / event menus
const HIT_CHANCE := 0.085       # chance a token holder's attack hits the bot (dodging, dash)
const FLASK_AT := 0.35          # bot drinks a flask below this share of max HP
const REST_HEAL_BELOW := 0.6    # rest: heal below this HP share, otherwise upgrade
const CHALLENGE_SUCCESS := 0.6
const BossModel := preload("res://tools/boss_fight_model.gd")
## Owner 0.8.3 targets: median boss fight in Normal (s).
const BOSS_TARGET := {"mini": 25.0, "final": 45.0}
const MINI_TRIALS := 20          # full-HP trials per Mini Boss fight reached
const OUT_DIR := "res://builds/v083-balance"

## boss id -> {mode: {"times": [], "hp_needed": [], "trials": n, "survived": n}}
var boss_stats := {}
var current_mode := ""

var player: CharacterBody2D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	root.add_child(player)
	Tuning.load_from(Tuning.CSV_PATH)
	var report := {}
	# Calibration: the same bot on the 0.8.1 rules (x1 enemies, no clock, no token limit,
	# kill heal drops, single item rewards, no flasks). Shows how harsh the model itself is.
	var saved := _set_baseline(true)
	report["normal_081"] = _simulate_mode("normal")
	_restore(saved)
	for mode_id in ["normal", "hardcore", "endless"]:
		report[mode_id] = _simulate_mode(mode_id)
	report["bosses"] = _boss_summary()
	var markdown := _markdown(report)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var file := FileAccess.open(OUT_DIR + "/report.md", FileAccess.WRITE)
	file.store_string(markdown)
	file.close()
	print(markdown)
	print("V082_BALANCE_BOT ", JSON.stringify(report))
	player.queue_free()
	quit()


var baseline := false


func _set_baseline(on: bool) -> Dictionary:
	baseline = on
	var d := GameData.difficulty()
	var c := GameData.run_config()
	var saved := {"count": d.spawn_count_mult, "alive": d.spawn_alive_mult, "div": d.spawn_reward_div, "hp": d.clock_hp_per_stage, "dmg": d.clock_damage_per_stage, "spawn": d.clock_spawn_per_stage, "tokens": d.ai_attack_tokens, "choices": d.loot_item_choices, "shop": d.loot_shop_price_mult, "flasks": d.heal_flask_count, "drop": c.healing_drop_chance}
	d.spawn_count_mult = 1.0
	var fb := GameData.feedback()
	saved["count_combat"] = fb.spawn_count_mult_combat
	saved["alive_combat"] = fb.spawn_alive_mult_combat
	fb.spawn_count_mult_combat = 1.0
	fb.spawn_alive_mult_combat = 1.0
	d.spawn_alive_mult = 1.0
	d.spawn_reward_div = 1.0
	d.clock_hp_per_stage = 0.0
	d.clock_damage_per_stage = 0.0
	d.clock_spawn_per_stage = 0.0
	d.ai_attack_tokens = 99
	d.loot_item_choices = 1
	d.loot_shop_price_mult = 1.0
	d.heal_flask_count = 0
	c.healing_drop_chance = 0.14
	return saved


func _restore(saved: Dictionary) -> void:
	baseline = false
	var d := GameData.difficulty()
	d.spawn_count_mult = saved.count
	GameData.feedback().spawn_count_mult_combat = saved.count_combat
	GameData.feedback().spawn_alive_mult_combat = saved.alive_combat
	d.spawn_alive_mult = saved.alive
	d.spawn_reward_div = saved.div
	d.clock_hp_per_stage = saved.hp
	d.clock_damage_per_stage = saved.dmg
	d.clock_spawn_per_stage = saved.spawn
	d.ai_attack_tokens = saved.tokens
	d.loot_item_choices = saved.choices
	d.loot_shop_price_mult = saved.shop
	d.heal_flask_count = saved.flasks
	GameData.run_config().healing_drop_chance = saved.drop


func _simulate_mode(mode_id: String) -> Dictionary:
	var mode := GameData.mode(mode_id)
	current_mode = mode_id + ("_081" if baseline else "")
	var runs := BASELINE_RUNS if baseline else int(RUNS[mode_id])
	var started := Time.get_ticks_msec()
	var wins := 0
	var times: Array = []
	var floors: Array = []
	var grade_points: Array = []
	var grade_counts := {"S": 0, "A": 0, "B": 0, "C": 0, "D": 0}
	var death_rooms: Array = []
	var tier_bosses := {}
	var flasks_used := 0
	var room_minutes: Array = []
	for run_index in range(runs):
		var result := _simulate_run(mode, FIRST_SEED + run_index)
		if result.win:
			wins += 1
		else:
			death_rooms.append(result.room)
		times.append(result.time)
		floors.append(result.room)
		flasks_used += int(result.flasks_used)
		for letter in result.grades:
			grade_counts[letter] = int(grade_counts[letter]) + 1
			grade_points.append(float(M3RunState.GRADE_POINTS[letter]))
		for tier in result.tier_bosses:
			var entry: Dictionary = tier_bosses.get(tier, {"reached": 0, "beaten": 0})
			entry.reached = int(entry.reached) + 1
			entry.beaten = int(entry.beaten) + int(result.tier_bosses[tier])
			tier_bosses[tier] = entry
		room_minutes.append_array(result.room_times)
		if run_index % 20 == 19:
			print("BOT %s%s %d/%d runs (%.0f s)" % [mode_id, " 0.8.1-rules" if baseline else "", run_index + 1, runs, (Time.get_ticks_msec() - started) / 1000.0])
	var average_points := _mean(grade_points)
	var average_letter := "D"
	for letter in ["S", "A", "B", "C"]:
		if average_points >= float(M3RunState.GRADE_POINTS[letter]) - 0.5:
			average_letter = letter
			break
	return {
		"runs": runs,
		"win_rate": snappedf(float(wins) / runs, 0.001),
		"run_time_min": {"median": snappedf(_median(times) / 60.0, 0.01), "p10": snappedf(_pct(times, 0.1) / 60.0, 0.01), "p90": snappedf(_pct(times, 0.9) / 60.0, 0.01)},
		"room_reached": {"median": _median(floors), "p10": _pct(floors, 0.1), "p90": _pct(floors, 0.9)},
		"death_room_median": _median(death_rooms) if not death_rooms.is_empty() else 0,
		"average_grade": average_letter,
		"average_grade_points": snappedf(average_points, 0.01),
		"grade_share": _shares(grade_counts),
		"flasks_used_per_run": snappedf(float(flasks_used) / runs, 0.01),
		"fight_room_seconds_median": snappedf(_median(room_minutes), 0.1),
		"endless_tiers": tier_bosses,
	}


func _simulate_run(mode: RunModeDefinition, seed_value: int) -> Dictionary:
	var state := M3RunState.new()
	state.definitions.assign(GameData.WEAPONS)
	root.add_child(state)
	state.mode = mode
	state.reset_run(seed_value, "sword")
	state.mode = mode
	player.configure_run_state(state)
	player.apply_run_stats()
	player.health.reset_health()
	var difficulty := GameData.difficulty()
	var generator := DungeonGenerator.new(mode)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rooms := generator.generate(seed_value)
	var clock := 0.0
	var time := 0.0
	var win := false
	var index := 0
	var grades: Array = []
	var tier_bosses := {}
	var flasks_used := 0
	var room_times: Array = []
	var total_rooms := ENDLESS_MAX_ROOMS if mode.endless else rooms.size()
	while index < total_rooms:
		if index >= rooms.size():
			generator.extend(rooms, seed_value)
		var room: Dictionary = rooms[index]
		if index > 0 and String(room.type) not in DungeonGenerator.BOSS_ROOM_TYPES:
			state.make_path_choices(index)
			if not state.path_choices.is_empty():
				var pick: Dictionary = state.path_choices[rng.randi_range(0, state.path_choices.size() - 1)]
				if String(pick.type) not in DungeonGenerator.BOSS_ROOM_TYPES:
					room = generator.build_room(index, String(pick.type), seed_value, int(rooms[0].theme_start), rng, String(rooms[index - 1].get("template", "")))
					room["reward_weapon"] = String(pick.get("weapon_type", ""))
					rooms[index] = room
		var room_type := String(room.type)
		var definition := GameData.room_type(room_type)
		var boss := room_type in DungeonGenerator.BOSS_ROOM_TYPES
		var tier := int(room.get("tier", 0))
		state.set_room_number(index + 1)
		if not definition.fights:
			state.complete_room(room, true)
			_resolve_interaction(state, rng)
			time += NON_FIGHT
			index += 1
			continue
		var fight := _fight(state, room, boss, clock, rng)
		flasks_used += int(fight.flasks)
		time += float(fight.time) + APPROACH + WALK + MENU
		clock += float(fight.time) + APPROACH + WALK
		room_times.append(float(fight.time))
		if mode.endless and boss:
			tier_bosses[tier] = not bool(fight.dead)
		if bool(fight.dead):
			break
		if boss and mode.endless:
			state.bosses_beaten += 1
		var success := room_type != DungeonGenerator.ROOM_CHALLENGE or rng.randf() < CHALLENGE_SUCCESS
		var result := state.complete_room(room, success)
		var score := M3RunState.grade_score(int(fight.hits), float(fight.hp_lost), float(fight.time) + APPROACH, difficulty.par_time(room_type))
		var entry := state.record_grade(index + 1, room_type, score, int(result.get("gold", 0)), boss and int(fight.hits) == 0)
		grades.append(String(entry.grade))
		_resolve_rewards(state)
		# v0.8.2b path-screen shop: a flask when below 2 and affordable.
		if not baseline and room_type in M3RunState.ROOM_SHOP_TYPES and state.flask_on_sale() and state.gold >= difficulty.heal_shop_flask_price:
			state.gold -= difficulty.heal_shop_flask_price
			state.add_flasks(1)
		if room_type == DungeonGenerator.ROOM_FINAL_BOSS and not mode.endless:
			win = true
			break
		index += 1
	var result := {"win": win, "time": time, "room": index + 1, "grades": grades, "tier_bosses": tier_bosses, "flasks_used": flasks_used, "room_times": room_times}
	state.queue_free()
	return result


## Modelled fight. Returns time, hits, HP lost (fraction), flasks used and death.
func _fight(state: M3RunState, room: Dictionary, boss: bool, clock: float, rng: RandomNumberGenerator) -> Dictionary:
	var difficulty := GameData.difficulty()
	var config := GameData.run_config()
	var tuning := GameData.enemy_tuning()
	var mode := state.mode
	var tier := int(room.get("tier", 0))
	var hp_mult := difficulty.clock_hp_mult(clock) * mode.tier_hp_mult(tier)
	var damage_mult := difficulty.clock_damage_mult(clock) * mode.tier_damage_mult(tier)
	var dps := _bot_dps(state)
	var count := int(room.get("enemy_count", 1))
	var fight_time := 0.0
	var attacks_per_second := 0.0
	var hit_damage := 0.0
	var hit_chance := HIT_CHANCE
	if boss:
		return _boss_fight(state, room, clock, dps, rng)
	else:
		var elite := bool(room.get("elite", false))
		var enemy_hp := tuning.base_hp * mode.ramped(mode.enemy_hp_mult, state.current_room) * hp_mult * (config.elite_hp_mult if elite else 1.0)
		var spawn_time := float(room.get("spawn_interval", 0.5)) / difficulty.clock_spawn_mult(clock) * maxf(0.0, count - int(room.get("max_active", 1)))
		fight_time = maxf(enemy_hp * count / maxf(1.0, dps * UPTIME * MULTI_HIT), spawn_time)
		var attackers := minf(difficulty.ai_attack_tokens, minf(count, int(room.get("max_active", 1))))
		attacks_per_second = attackers / maxf(0.1, tuning.base_attack_cooldown)
		hit_damage = tuning.base_damage * mode.ramped(mode.enemy_damage_mult, state.current_room) * damage_mult * (config.elite_damage_mult if elite else 1.0)
	var reduction := clampf(config.passive_armor * state.passive_count("armor") + state.mod("damage_reduction"), 0.0, config.armor_max_reduction)
	hit_damage *= 1.0 - reduction
	var hits_per_second := minf(attacks_per_second * hit_chance, 1.0 / maxf(0.05, player.health.post_hit_invincibility))
	var expected_hits := hits_per_second * fight_time
	# Four slices: damage, regen, flask when low.
	var hits := 0
	var hp_lost := 0.0
	var flasks := 0
	var dead := false
	for _slice in range(4):
		var slice_hits := _poisson(expected_hits / 4.0, rng)
		hits += slice_hits
		var damage := slice_hits * hit_damage
		player.health.current_health -= damage
		hp_lost += damage / maxf(1.0, player.health.max_health)
		var regen: float = player.regen_fraction()
		if regen > 0.0:
			player.health.current_health = minf(player.health.max_health, player.health.current_health + player.health.max_health * regen * (fight_time / 4.0) / 3.0)
		if player.health.current_health <= 0.0:
			if state.second_wind_left > 0:
				state.second_wind_left -= 1
				player.health.current_health = player.health.max_health * config.second_wind_hp
			else:
				dead = true
				break
		if player.health.current_health < player.health.max_health * FLASK_AT and state.flasks > 0:
			state.drink_flask(player)
			flasks += 1
	if not dead and not boss:
		for _kill in range(count):
			state.reward_kill(float(room.get("reward_div", -1.0)))
			# 0.8.1 kill heal drops (0 in v0.8.2): the bot picks up every drop.
			if rng.randf() < config.healing_drop_chance:
				player.health.current_health = minf(player.health.max_health, player.health.current_health + 18.0)
		_resolve_levels(state)
	return {"time": fight_time, "hits": hits, "hp_lost": hp_lost, "flasks": flasks, "dead": dead}


## v0.8.3 boss room: the per-skill model; hits land one by one (armor, regen, flasks, Second Wind).
func _boss_fight(state: M3RunState, room: Dictionary, clock: float, dps: float, rng: RandomNumberGenerator) -> Dictionary:
	var config := GameData.run_config()
	var mode := state.mode
	var final := String(room.type) == DungeonGenerator.ROOM_FINAL_BOSS
	var boss_id := RoomTheme.boss(String(room.get("theme", "stone_ruins")), final)
	var tier := int(room.get("tier", 0)) if mode.endless else 0
	var fight := BossModel.simulate(boss_id, mode, tier, clock, dps, player.health.max_health, rng, UPTIME)
	var fight_time := float(fight.time)
	# Stats: fight time, HP needed for the owner's target, full-HP Mini Boss survival.
	var stats: Dictionary = boss_stats.get(boss_id, {})
	var entry: Dictionary = stats.get(current_mode, {"times": [], "hp_needed": [], "trials": 0, "survived": 0})
	entry.times.append(fight_time)
	var mults := mode.boss_hp_mult * mode.tier_hp_mult(tier) * GameData.difficulty().clock_hp_mult(clock)
	entry.hp_needed.append(float(BOSS_TARGET["final" if final else "mini"]) * dps * UPTIME / maxf(0.001, mults))
	if not final:
		var trial_rng := RandomNumberGenerator.new()
		trial_rng.seed = rng.seed + 7919
		for _trial in range(MINI_TRIALS):
			entry.trials = int(entry.trials) + 1
			if BossModel.survives(boss_id, mode, tier, clock, dps, player.health.max_health, trial_rng, UPTIME):
				entry.survived = int(entry.survived) + 1
	stats[current_mode] = entry
	boss_stats[boss_id] = stats
	var reduction := clampf(config.passive_armor * state.passive_count("armor") + state.mod("damage_reduction"), 0.0, config.armor_max_reduction)
	var hits := 0
	var hp_lost := 0.0
	var flasks := 0
	var dead := false
	var amounts: Array = fight.hits + fight.summon_hits
	var regen: float = player.regen_fraction()
	for index in range(amounts.size()):
		var damage := float(amounts[index]) * (1.0 - reduction)
		hits += 1
		player.health.current_health -= damage
		hp_lost += damage / maxf(1.0, player.health.max_health)
		if regen > 0.0:
			var between := fight_time / maxf(1.0, amounts.size())
			player.health.current_health = minf(player.health.max_health, player.health.current_health + player.health.max_health * regen * between / 3.0)
		if player.health.current_health <= 0.0:
			if state.second_wind_left > 0:
				state.second_wind_left -= 1
				player.health.current_health = player.health.max_health * config.second_wind_hp
			else:
				dead = true
				break
		if player.health.current_health < player.health.max_health * FLASK_AT and state.flasks > 0:
			state.drink_flask(player)
			flasks += 1
	return {"time": fight_time, "hits": hits, "hp_lost": hp_lost, "flasks": flasks, "dead": dead}


func _boss_summary() -> Dictionary:
	var result := {}
	for boss_id in boss_stats:
		var per_mode := {}
		for mode_id in boss_stats[boss_id]:
			var entry: Dictionary = boss_stats[boss_id][mode_id]
			per_mode[mode_id] = {
				"fights": entry.times.size(),
				"fight_s_median": snappedf(float(_median(entry.times)), 0.1),
				"hp_for_target": snappedf(float(_median(entry.hp_needed)), 1.0),
				"full_hp_survival": snappedf(float(entry.survived) / maxf(1.0, float(entry.trials)), 0.001) if int(entry.trials) > 0 else -1.0,
			}
		result[boss_id] = per_mode
	# Pooled Normal value per kind (all four themes; per-boss samples are small).
	for kind in ["mini", "final"]:
		var pooled: Array = []
		var times: Array = []
		for boss_id in (BossSkillConfig.MINI_BOSSES if kind == "mini" else BossSkillConfig.FINAL_BOSSES):
			var entry: Dictionary = boss_stats.get(boss_id, {}).get("normal", {})
			pooled.append_array(entry.get("hp_needed", []))
			times.append_array(entry.get("times", []))
		result["pooled_" + kind] = {"fights": pooled.size(), "hp_for_target": snappedf(float(_median(pooled)), 1.0), "fight_s_median": snappedf(float(_median(times)), 0.1)}
	return result


## Sum of the held weapons' damage per second (rarity, levels, passives, crits).
func _bot_dps(state: M3RunState) -> float:
	var config := GameData.run_config()
	var total := 0.0
	for item in state.slots:
		var damage := state.item_damage(item)
		var rate := 1.0
		if state.is_fused(item):
			var recipe := GameData.recipe(String(item.type))
			rate = recipe.attacks_per_second if recipe != null else 1.0
		else:
			var weapon := state.definition(String(item.type))
			rate = (weapon.attacks_per_second if weapon != null else 1.0) * (1.0 + state.weapon_bonus(String(item.type), "attack_speed"))
		rate *= 1.0 + config.passive_attack_speed * state.passive_count("attack_speed")
		total += damage * rate
	var crit := clampf(config.crit_base_chance + config.passive_crit_chance * state.passive_count("critical_chance"), 0.0, config.crit_max_chance)
	return total * (1.0 + crit * (config.crit_damage_mult - 1.0))


func _poisson(mean: float, rng: RandomNumberGenerator) -> int:
	if mean <= 0.0:
		return 0
	var limit := exp(-mean)
	var product := rng.randf()
	var count := 0
	while product > limit and count < 200:
		product *= rng.randf()
		count += 1
	return count


func _resolve_levels(state: M3RunState) -> void:
	var guard := 0
	while state.pending_levels > 0 and not state.choices.is_empty() and guard < 80:
		guard += 1
		var pick: String = state.choices[0]
		for wanted in ["damage", "max_hp", "attack_speed", "armor"]:
			if state.choices.has(wanted):
				pick = wanted
				break
		state.choose_passive(pick)
		player.apply_run_stats()


## Rewards after a fight: cards (first), item picks (best rarity), chests.
func _resolve_rewards(state: M3RunState) -> void:
	_resolve_levels(state)
	var card_guard := 0
	while state.card_picks > 0 and not state.card_choices.is_empty() and card_guard < 20:
		card_guard += 1
		if not state.choose_card(0) and not state.choose_card(state.card_choices.size() - 1):
			state.clear_card_choices()
	state.notices.clear()
	state.shrine_pending = false
	var guard := 0
	while not state.pending_reward.is_empty() and guard < 10:
		guard += 1
		var best := 0
		for index in range(state.reward_choices.size()):
			if int(state.reward_choices[index].rarity) > int(state.reward_choices[best].rarity):
				best = index
		state.choose_reward(best)
		var claimed := state.claim_reward()
		if claimed.has("needs_replacement"):
			var weakest := 1
			for slot_index in range(1, state.slots.size()):
				if state.item_damage(state.slots[slot_index]) < state.item_damage(state.slots[weakest]):
					weakest = slot_index
			if state.item_damage(state.pending_reward) > state.item_damage(state.slots[weakest]):
				state.claim_reward(weakest)
			else:
				state.discard_reward()
	if state.pending_interaction == "chest":
		var choices := state.roll_treasure_choices()
		var best_chest := 0
		for index in range(choices.size()):
			if int(choices[index].rarity) > int(choices[best_chest].rarity):
				best_chest = index
		state.choose_treasure(best_chest)
		if state.claim_treasure().has("needs_replacement"):
			state.treasure_claimed = true
		state.finish_interaction()
	player.apply_run_stats()


func _resolve_interaction(state: M3RunState, rng: RandomNumberGenerator) -> void:
	match state.pending_interaction:
		"shop":
			for offer in state.shop_offers:
				if String(offer.kind) == "flask" and state.flasks < GameData.difficulty().heal_flask_max:
					state.buy_offer(int(offer.id), player)
			state.finish_interaction()
		"rest":
			if player.health.current_health < player.health.max_health * REST_HEAL_BELOW or not state.rest_upgrade():
				state.rest_heal(player)
		"event":
			var choices := {"blood_altar": ["leave", "leave"], "gambler": ["pay", "leave"], "lost_pack": ["weapon", "gold"]}
			var options: Array = choices.get(state.event_id, ["leave"])
			if state.resolve_event(String(options[rng.randi_range(0, options.size() - 1)]), player).is_empty():
				state.resolve_event(String(options[1]), player)
			_resolve_rewards(state)
	if state.pending_interaction != "":
		state.finish_interaction()


func _markdown(report: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("# v0.8.3 balance bot report (model, not tuned)")
	lines.append("")
	lines.append("Seeded bot runs through the real run rules; the fight is a MODEL (INFERRED): uptime %.2f, multi-hit %.1f, hit chance %.3f, flask below %d%% HP. Boss rooms use the v0.8.3 per-skill model (tools/boss_fight_model.gd). Targets for later tuning: Normal win 50-70%%, run 5-8 min." % [UPTIME, MULTI_HIT, HIT_CHANCE, int(FLASK_AT * 100)])
	lines.append("")
	lines.append("| Mode | Runs | Win rate | Median run (min) | p10-p90 (min) | Median room reached | Avg grade | Flasks used / run | Median fight (s) |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	for mode_id in ["normal_081", "normal", "hardcore", "endless"]:
		var entry: Dictionary = report[mode_id]
		lines.append("| %s | %d | %.1f%% | %.2f | %.2f-%.2f | %s | %s (%.2f) | %.2f | %.1f |" % ["Normal on 0.8.1 rules (calibration)" if mode_id == "normal_081" else mode_id.capitalize(), entry.runs, float(entry.win_rate) * 100.0, float(entry.run_time_min.median), float(entry.run_time_min.p10), float(entry.run_time_min.p90), str(entry.room_reached.median), entry.average_grade, float(entry.average_grade_points), float(entry.flasks_used_per_run), float(entry.fight_room_seconds_median)])
	lines.append("")
	lines.append("Grade share: " + ", ".join(["normal", "hardcore", "endless"].map(func(mode_id) -> String: return "%s %s" % [mode_id, JSON.stringify(report[mode_id].grade_share)])))
	lines.append("")
	lines.append("## Endless tiers (boss every %d rooms)" % GameData.mode("endless").boss_every)
	lines.append("")
	lines.append("| Tier | Runs reaching its boss | Boss beaten | Flag |")
	lines.append("|---|---|---|---|")
	var tiers: Dictionary = report.endless.endless_tiers
	var keys := tiers.keys()
	keys.sort()
	if keys.is_empty():
		lines.append("| 0 | 0 | - | **win chance 0: no run reached the first boss (room %d)** |" % GameData.mode("endless").boss_every)
	for tier in keys:
		var entry: Dictionary = tiers[tier]
		var rate := float(entry.beaten) / maxf(1.0, float(entry.reached))
		lines.append("| %d | %d | %.0f%% | %s |" % [int(tier), int(entry.reached), rate * 100.0, "**win chance 0**" if int(entry.beaten) == 0 else ""])
	lines.append("")
	lines.append("## Bosses (v0.8.3 skill model)")
	lines.append("")
	lines.append("HP for target = the boss.<id>.hp that makes this fight last the owner's target (Mini %d s, Final %d s) at the bot's DPS when it arrives (median). Full-HP survival = %d trials per Mini Boss fight reached, starting at full HP with no flasks." % [int(BOSS_TARGET.mini), int(BOSS_TARGET.final), MINI_TRIALS])
	lines.append("")
	for kind in ["mini", "final"]:
		var pooled: Dictionary = report.get("bosses", {}).get("pooled_" + kind, {})
		lines.append("- Pooled Normal %s: %d fights, median fight %.1f s, HP for the %d s target: **%d**" % [kind, int(pooled.get("fights", 0)), float(pooled.get("fight_s_median", 0.0)), int(BOSS_TARGET[kind]), int(pooled.get("hp_for_target", 0))])
	lines.append("")
	lines.append("| Boss | Mode | Fights | Median fight (s) | boss.<id>.hp now | HP for target | Full-HP survival |")
	lines.append("|---|---|---|---|---|---|---|")
	var bosses: Dictionary = report.get("bosses", {})
	for boss_id in BossSkillConfig.MINI_BOSSES + BossSkillConfig.FINAL_BOSSES:
		if not bosses.has(boss_id):
			lines.append("| %s | - | 0 | - | %d | - | - |" % [boss_id, int(GameData.boss_skills().value(boss_id + ".hp"))])
			continue
		for mode_id in ["normal_081", "normal", "hardcore", "endless"]:
			if not bosses[boss_id].has(mode_id):
				continue
			var entry: Dictionary = bosses[boss_id][mode_id]
			var survival := float(entry.full_hp_survival)
			lines.append("| %s | %s | %d | %.1f | %d | %d | %s |" % [boss_id, mode_id, int(entry.fights), float(entry.fight_s_median), int(GameData.boss_skills().value(boss_id + ".hp")), int(entry.hp_for_target), "-" if survival < 0.0 else "%.0f%%" % (survival * 100.0)])
	lines.append("")
	return "\n".join(lines) + "\n"


func _mean(values: Array) -> float:
	var total := 0.0
	for value in values:
		total += float(value)
	return total / maxf(1.0, values.size())


func _median(values: Array) -> Variant:
	return _pct(values, 0.5)


func _pct(values: Array, share: float) -> Variant:
	if values.is_empty():
		return 0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[clampi(int(sorted.size() * share), 0, sorted.size() - 1)]


func _shares(counts: Dictionary) -> Dictionary:
	var total := 0
	for key in counts:
		total += int(counts[key])
	var result := {}
	for key in counts:
		result[key] = snappedf(float(counts[key]) / maxf(1.0, total), 0.001)
	return result
