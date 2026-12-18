extends SceneTree
## v0.8.2 smarter enemies: attack tokens (never more than 6 in use), every ranged or special
## attack telegraphs at least 0.35 s (archetypes and boss phase 2), the shield blocks its front
## arc and takes hits from the side and back, traps cap at 3 per trapper and slow the player,
## the kiter keeps its distance, and the archetype mix per room.

const TEST_SAVE := "user://v082_ai_test_progress.cfg"

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var state: M3RunState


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


func physics(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	Tuning.load_from(Tuning.CSV_PATH)
	_test_mix()
	await _new_scene()
	await _test_tokens()
	await _new_scene()
	await _test_telegraphs()
	await _new_scene()
	await _test_shield()
	await _new_scene()
	await _test_traps()
	await _new_scene()
	await _test_kiter_distance()
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	state = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	scene.player.position = Vector2(480, 270)
	scene.player.set_physics_process(false)
	scene.player.health.max_health = 1e9
	scene.player.health.reset_health()
	scene.player.health.post_hit_invincibility = 0.0
	scene.run_state = "combat"


func _enemy(at: Vector2, archetype := "") -> Node2D:
	var enemy := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate() as Node2D
	enemy.position = at
	enemy.archetype = archetype
	scene.add_child(enemy)
	enemy.health.max_health = 1e6
	enemy.health.reset_health()
	return enemy


func _test_mix() -> void:
	var d := GameData.difficulty()
	var room := {"type": "combat", "enemy_count": 40}
	var share := func(plan: Array) -> float:
		return float(plan.filter(func(kind) -> bool: return kind != "").size()) / plan.size()
	check(is_zero_approx(share.call(scene_plan(room, 2))), "rooms 1-2: no new archetypes")
	check(absf(share.call(scene_plan(room, 3)) - d.ai_mix_share_a) <= 0.03, "from room 3: 25%% new archetypes (%.0f%%)" % (share.call(scene_plan(room, 3)) * 100.0))
	check(absf(share.call(scene_plan(room, 7)) - d.ai_mix_share_b) <= 0.03, "from room 7: 40%% new archetypes (%.0f%%)" % (share.call(scene_plan(room, 7)) * 100.0))
	var elite_ok := true
	for seed_value in range(40):
		var plan := scene_plan({"type": "elite", "enemy_count": 8}, 1, seed_value)
		var kinds := {}
		for kind in plan:
			if kind != "":
				kinds[kind] = true
		elite_ok = elite_ok and kinds.size() >= 2
	check(elite_ok, "elite rooms always have at least 2 different archetypes (40 seeds, even room 1)")
	var paired := true
	for seed_value in range(40):
		var plan := scene_plan(room, 7, seed_value)
		var flankers := plan.filter(func(kind) -> bool: return kind == "flanker").size()
		paired = paired and flankers % 2 == 0
	check(paired, "flankers come in pairs")
	check(scene_plan(room, 7, 5) == scene_plan(room, 7, 5), "same seed and room: same mix")


func scene_plan(room: Dictionary, number: int, seed_value := 1) -> Array:
	return (load("res://scripts/combat_controller.gd") as GDScript).plan_archetypes(room, number, seed_value)


func _test_tokens() -> void:
	var enemies: Array = []
	for index in range(40):
		var angle := TAU * index / 40.0
		var kind: String = ["", "", "kiter", "flanker", "shield", "trapper"][index % 6]
		enemies.append(_enemy(scene.player.position + Vector2.RIGHT.rotated(angle) * (90.0 + (index % 4) * 50.0), kind))
	await physics(2)
	var max_seen := 0
	for _frame in range(360):
		await physics_frame
		max_seen = maxi(max_seen, scene.director.tokens_in_use())
	check(max_seen <= 6 and scene.director.max_tokens_seen <= 6, "never more than 6 attack tokens in use (max %d over 6 s, 40 enemies)" % scene.director.max_tokens_seen)
	check(scene.director.max_tokens_seen >= 3, "tokens are used (%d at once)" % scene.director.max_tokens_seen)
	var holding := 0
	var hold_ok := true
	var far := GameData.difficulty().ai_hold_max_tiles * RoomLayout.CELL
	for enemy in enemies:
		if enemy.archetype == "" and not scene.director.has_token(enemy):
			holding += 1
			var gap: float = enemy.global_position.distance_to(scene.player.global_position)
			hold_ok = hold_ok and gap >= GameData.difficulty().ai_hold_min_tiles * RoomLayout.CELL * 0.6
	check(holding > 0 and hold_ok, "enemies without a token hold back (%d holding at 1.5-3 tiles)" % holding)
	var victim: Node = enemies[0]
	if not scene.director.has_token(victim):
		scene.director.request_token(victim)
	var held: bool = scene.director.has_token(victim)
	victim.take_damage(1e9)
	await physics(2)
	check(held and not scene.director.has_token(victim), "a token is returned when its enemy dies")


func _test_telegraphs() -> void:
	var d := GameData.difficulty()
	var results := {}
	for kind in ["kiter", "flanker", "trapper"]:
		var enemy := _enemy(scene.player.position + Vector2(170 if kind == "kiter" else 120, 0), kind)
		enemy._special_cooldown = 0.0
		var seen := 0.0
		for _frame in range(300):
			await physics_frame
			if enemy._telegraph_left > 0.0:
				seen = float(enemy.get_meta("telegraph_time", 0.0))
				break
		results[kind] = seen
		enemy.queue_free()
		await physics(2)
	check(results.kiter >= 0.45 - 0.001, "kiter aims for 0.45 s before firing (%.2f s)" % results.kiter)
	check(results.flanker >= 0.4 - 0.001, "flanker crouches 0.4 s before the lunge (%.2f s)" % results.flanker)
	check(results.trapper >= 0.35 - 0.001, "trapper telegraphs its throw at least 0.35 s (%.2f s)" % results.trapper)
	var ok := true
	for kind in results:
		ok = ok and float(results[kind]) >= d.ai_min_telegraph - 0.001
	check(ok, "every ranged or special attack telegraphs at least %.2f s" % d.ai_min_telegraph)
	check(maxf(d.ai_boss_phase2_telegraph, d.ai_min_telegraph) >= 0.35, "boss phase 2 telegraph is at least 0.35 s (was 0.28 s)")
	# A kiter bolt flies and hurts the player.
	var kiter := _enemy(scene.player.position + Vector2(180, 0), "kiter")
	kiter._special_cooldown = 0.0
	var hp_before: float = scene.player.health.current_health
	for _frame in range(240):
		await physics_frame
		if scene.player.health.current_health < hp_before:
			break
	check(scene.player.health.current_health < hp_before, "a kiter bolt hits the player")


func _test_shield() -> void:
	var shield := _enemy(scene.player.position + Vector2(100, 0), "shield")
	await physics(90)
	var hp: float = shield.health.current_health
	check(shield.blocks_hit_from(scene.player.global_position) and not shield.take_damage(10.0) and is_equal_approx(shield.health.current_health, hp), "the shield blocks a hit from its front arc")
	# The player gets behind it before it can turn (limited turn speed).
	scene.player.position = shield.position + Vector2(100, 0)
	await physics(1)
	check(not shield.blocks_hit_from(scene.player.global_position) and shield.take_damage(10.0) and shield.health.current_health < hp, "a hit from behind gets through")
	scene.player.position = shield.position + Vector2(-60, 0)
	await physics(90)
	scene.player.position = shield.position + Vector2(0, 100)
	await physics(1)
	var side_hp: float = shield.health.current_health
	shield.health.post_hit_invincibility = 0.0
	shield.health._invincibility_remaining = 0.0
	check(shield.take_damage(10.0) and shield.health.current_health < side_hp, "a hit from the side gets through")
	check(shield.move_speed < GameData.enemy_tuning().base_speed, "the shield bearer is slow (speed %.0f)" % shield.move_speed)


func _test_traps() -> void:
	var trapper := _enemy(scene.player.position + Vector2(210, 0), "trapper")
	var d := GameData.difficulty()
	var max_traps := 0
	# Traps land on the player's predicted spot; within the 3 s arming time it keeps throwing.
	for _frame in range(60 * 6):
		await physics_frame
		trapper._special_cooldown = minf(trapper._special_cooldown, 0.2)
		max_traps = maxi(max_traps, scene.director.traps_of(trapper.get_instance_id()))
		if max_traps >= d.ai_trap_max:
			scene.player.position = Vector2(140, 100)
	var placed: int = scene.director.traps_of(trapper.get_instance_id())
	check(max_traps == d.ai_trap_max and placed <= d.ai_trap_max, "traps cap at %d per trapper (max seen %d)" % [d.ai_trap_max, max_traps])
	trapper.queue_free()
	var trap := SlowTrap.new()
	scene.add_child(trap)
	trap.global_position = Vector2(700, 420)
	await physics(2)
	check(not trap.armed and trap.arming_left() > d.ai_trap_arming - 0.2, "a new trap is not armed during its 3 s telegraph")
	await create_timer(d.ai_trap_arming + 0.2).timeout
	check(trap.armed, "the trap arms after its telegraph")
	scene.player.position = trap.global_position
	await physics(3)
	var used_up := not is_instance_valid(trap) or trap.is_queued_for_deletion()
	check(is_equal_approx(scene.player.slow_factor(), 1.0 - d.ai_trap_slow) and used_up, "an armed trap slows the player by 40% and is used up")


func _test_kiter_distance() -> void:
	var kiter := _enemy(scene.player.position + Vector2(60, 0), "kiter")
	kiter._special_cooldown = 99.0
	await physics(150)
	var gap: float = kiter.global_position.distance_to(scene.player.global_position)
	var d := GameData.difficulty()
	check(gap >= d.ai_kiter_range_min - 20.0 and gap <= d.ai_kiter_range_max + 40.0, "the kiter backs off to 150-220 px (%.0f px)" % gap)
