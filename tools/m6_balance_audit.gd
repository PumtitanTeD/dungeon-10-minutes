extends SceneTree
## v0.7 balance audit: 200 seeded 12-room runs through the real run-state rules
## (path cards by data weights, per-room gold and coins, rewards, events, chests).
## Run time is a MODEL estimate (INFERRED), not measured play. Tune only after tester data.
##   godot --headless --path . --script res://tools/m6_balance_audit.gd

const SEEDS := 200
const FIRST_SEED := 60600
# Time model (same assumptions as tests/v07_phase3_test.gd).
const HERO_DPS := 30.0        # Sword 12 dmg x 2.5 attacks/s at Lv1
const DPS_GROWTH := 0.12      # per room from levels, cards and drops (assumed)
const UPTIME := 0.4           # share of time actually hitting (assumed)
const APPROACH := 4.0         # seconds to engage / reach the last enemy
const TRANSITION := 6.0       # cards, walking to the exit, loading the room
const NON_FIGHT := 10.0       # shop / rest / event menus
const CHALLENGE_SUCCESS := 0.7  # assumed share of challenges completed


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	root.add_child(player)
	var generator := DungeonGenerator.new()
	var totals := {"time": [], "gold": [], "coins": [], "weapons": [], "kills": [], "level": []}
	var room_counts := {}
	var layout_counts := {}
	for run_index in range(SEEDS):
		var seed_value := FIRST_SEED + run_index
		var state := M3RunState.new()
		state.definitions.assign(GameData.WEAPONS)
		root.add_child(state)
		state.reset_run(seed_value, "sword")
		player.configure_run_state(state)
		player.health.reset_health()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var rooms := generator.generate(seed_value)
		var gold_earned := 0
		var weapons := 0
		var kills := 0
		var time := 0.0
		for index in range(rooms.size()):
			var room: Dictionary = rooms[index]
			if index > 0:
				state.make_path_choices(index)
				var pick: Dictionary = state.path_choices[rng.randi_range(0, state.path_choices.size() - 1)]
				room = generator.build_room(index, String(pick.type), seed_value, int(rooms[0].theme_start), rng, String(rooms[index - 1].template))
				room["reward_weapon"] = String(pick.weapon_type)
				rooms[index] = room
			var room_type := String(room.type)
			var definition := GameData.room_type(room_type)
			room_counts[room_type] = int(room_counts.get(room_type, 0)) + 1
			layout_counts[String(room.template)] = int(layout_counts.get(String(room.template), 0)) + 1
			var gold_before := state.gold
			if definition.fights and not room_type in DungeonGenerator.BOSS_ROOM_TYPES:
				for _enemy in range(int(room.enemy_count)):
					state.reward_kill()
					kills += 1
			_resolve_levels(state)
			var success := room_type != DungeonGenerator.ROOM_CHALLENGE or rng.randf() < CHALLENGE_SUCCESS
			state.complete_room(room, success)
			_resolve_room(state, player, rng)
			while state.card_picks > 0 and not state.card_choices.is_empty():
				state.choose_card(0)
			if not state.pending_reward.is_empty():
				var reward := state.claim_reward()
				if reward.has("type") and not reward.has("needs_replacement"):
					weapons += 1
				state.discard_reward()  # full inventory: the simulated player skips the weapon
			if state.pending_interaction == "chest":
				if not state.claim_treasure().is_empty():
					weapons += 1
				state.finish_interaction()
			_resolve_levels(state)
			gold_earned += maxi(0, state.gold - gold_before)
			time += _room_time(room, definition, index)
		totals.time.append(time)
		totals.gold.append(gold_earned)
		totals.coins.append(state.coins_earned)
		totals.weapons.append(weapons)
		totals.kills.append(kills)
		totals.level.append(state.level)
		state.queue_free()
	print("V07_BALANCE_AUDIT ", JSON.stringify({
		"seeds": SEEDS,
		"rooms_per_run": 12,
		"est_run_time_min": _stats(totals.time, 1.0 / 60.0),
		"gold_per_run": _stats(totals.gold),
		"coins_per_run": _stats(totals.coins),
		"weapons_per_run": _stats(totals.weapons),
		"kills_per_run": _stats(totals.kills),
		"level_at_end": _stats(totals.level),
		"room_type_share": _shares(room_counts),
		"layout_share": _shares(layout_counts),
		"time_model": "INFERRED estimate (enemy HP / modelled DPS + spawn, approach and menu time), not real play",
		"real_player_run_time": "unmeasured - collect from testers",
	}, "  "))
	player.queue_free()
	quit()


func _resolve_levels(state: M3RunState) -> void:
	var guard := 0
	while state.pending_levels > 0 and not state.choices.is_empty() and guard < 50:
		guard += 1
		state.choose_passive(state.choices[0])


func _resolve_room(state: M3RunState, player: CharacterBody2D, rng: RandomNumberGenerator) -> void:
	match state.pending_interaction:
		"shop":
			state.finish_interaction()  # audit reports gold earned; no purchases are simulated
		"rest":
			if rng.randf() < 0.5:
				state.rest_heal(player)
			else:
				state.rest_upgrade()
		"event":
			var choices := {"blood_altar": ["offer", "leave"], "gambler": ["pay", "leave"], "lost_pack": ["weapon", "gold"]}
			var options: Array = choices.get(state.event_id, ["leave"])
			if state.resolve_event(String(options[rng.randi_range(0, options.size() - 1)]), player).is_empty():
				state.resolve_event(String(options[1]), player)


func _room_time(room: Dictionary, definition: RoomTypeDefinition, index: int) -> float:
	if not definition.fights:
		return NON_FIGHT + TRANSITION
	var dps := HERO_DPS * (1.0 + DPS_GROWTH * index) * UPTIME
	var hp := 0.0
	match String(room.type):
		"mini_boss":
			hp = 145.0
		"final_boss":
			hp = 240.0
		_:
			hp = 36.0 * int(room.enemy_count) * (2.5 if bool(room.get("elite", false)) else 1.0)
	var spawn_time := float(room.get("spawn_interval", 0.5)) * int(room.enemy_count)
	return maxf(hp / dps, spawn_time) + APPROACH + TRANSITION


func _stats(values: Array, scale := 1.0) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value in sorted:
		total += float(value)
	return {
		"mean": snappedf(total / maxf(1.0, sorted.size()) * scale, 0.01),
		"p10": snappedf(float(sorted[sorted.size() / 10]) * scale, 0.01),
		"p90": snappedf(float(sorted[sorted.size() * 9 / 10]) * scale, 0.01),
	}


func _shares(counts: Dictionary) -> Dictionary:
	var total := 0
	for key in counts:
		total += int(counts[key])
	var result := {}
	for key in counts:
		result[key] = snappedf(float(counts[key]) / maxf(1.0, total), 0.001)
	return result
