extends SceneTree
## v0.8.3 boss skills (docs/v082-boss-skills-spec.md, section 5):
## - each boss has the right number of skills (3, or 4 + Ultimate) and every skill casts;
## - every damaging skill telegraphs at least its minimum wind-up (ai.min_telegraph), also in
##   Hardcore and at a high Endless tier;
## - phase thresholds, Mini Boss enrage, Ultimate timing (P3 at once, then every 18 s / 14 s);
## - a hero standing on a safe spot in every Ultimate wave takes no damage (and one standing in
##   the danger does);
## - root, pull, yank and slow end after their duration; root stops walking but not Dash;
## - Endless and Hardcore scaling; the 40% hit cap; boss HP from boss.<id>.hp;
## - every skill value is in config/tuning.csv and no kit reads a missing key;
## - summons, clones, seeds and Heart Blossoms give no rewards and never hold the room;
## - the balance-bot boss model survives each Mini Boss at least 60% of the time at full HP.

const TEST_SAVE := "user://v083_boss_test_progress.cfg"
const BossModel := preload("res://tools/boss_fight_model.gd")
const BOSSES := {
	"stone_ruins": ["stone_guardian", "temple_colossus"],
	"arcane_ruins": ["arcane_bishop", "astral_nexus"],
	"forged_remnants": ["steam_juggernaut", "forge_lord"],
	"rootbound": ["grove_warden", "elder_treant"],
}

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var state: M3RunState
var player: CharacterBody2D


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


func wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	Tuning.load_from(Tuning.CSV_PATH)
	BossSkillConfig.missing_keys.clear()
	_test_kits_and_data()
	_test_scaling_math()
	_test_bot_model()
	await _new_scene()
	await _test_boss_hp_and_cap()
	await _new_scene()
	await _test_phases()
	await _new_scene()
	await _test_effects()
	await _new_scene()
	await _test_rings_dash()
	await _new_scene()
	await _test_no_rewards()
	await _new_scene()
	await _test_blink_untargetable()
	await _new_scene()
	await _test_charge_stun()
	await _new_scene()
	await _test_controller_mode()
	Engine.time_scale = 3.0
	for mode in [["normal", 0], ["hardcore", 0], ["endless", 6]]:
		await _new_scene()
		await _test_cast_all(String(mode[0]), int(mode[1]))
	for theme in BOSSES:
		await _new_scene()
		await _test_ultimate_safe(theme)
	Engine.time_scale = 1.0
	check(BossSkillConfig.missing_keys.is_empty(), "no kit read a value missing from the config %s" % str(BossSkillConfig.missing_keys))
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
	scene.clear_effects()
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	player = scene.player
	player.position = Vector2(480, 300)
	player.set_physics_process(false)
	player.health.max_health = 1e6
	player.health.reset_health()
	player.health.post_hit_invincibility = 0.0
	player.basic_sword.enabled = false
	for weapon in player.weapon_rig.equipped_weapons():
		weapon.enabled = false
	scene.run_state = "combat"


func _boss(theme: String, kind: String, at := Vector2(480, 180), mode_id := "normal", tier := 0) -> BossEnemy:
	var boss := scene.boss_scene.instantiate() as BossEnemy
	boss.boss_kind = kind
	boss.theme_id = theme
	boss.mode_id = mode_id
	boss.tier = tier
	boss.position = at
	scene.add_child(boss)
	boss._attack_timer = 9999.0
	boss.health.post_hit_invincibility = 0.0
	return boss


## Waits until a cast started without await has ended.
func _until_idle(boss: BossEnemy, limit := 30.0) -> void:
	var waited := 0.0
	while is_instance_valid(boss) and boss.state == "casting" and waited < limit:
		await physics_frame
		waited += 1.0 / Engine.physics_ticks_per_second


func _hurt_to(boss: BossEnemy, share: float) -> void:
	boss.health.current_health = boss.health.max_health * share
	boss.health.health_changed.emit(boss.health.current_health, boss.health.max_health)


# --- Data ------------------------------------------------------------------------------------------

func _test_kits_and_data() -> void:
	for theme in BOSSES:
		var mini: String = BOSSES[theme][0]
		var final: String = BOSSES[theme][1]
		check(BossSkillConfig.skills_for(mini).size() == 3 and BossSkillConfig.ultimate_for(mini) == "", "%s (Mini) has 3 skills and no Ultimate" % mini)
		check(BossSkillConfig.skills_for(final).size() == 4 and BossSkillConfig.ultimate_for(final) != "", "%s (Final) has 4 skills plus 1 Ultimate" % final)
		check(RoomTheme.boss(theme, false) == mini and RoomTheme.boss(theme, true) == final, "%s maps to %s and %s" % [theme, mini, final])
	var kits := {"stone_ruins": StoneKit.new(), "arcane_ruins": ArcaneKit.new(), "forged_remnants": ForgedKit.new(), "rootbound": RootKit.new()}
	for theme in BOSSES:
		var all_methods := true
		for boss_id in BOSSES[theme]:
			var skills: Array = BossSkillConfig.skills_for(boss_id).duplicate()
			if BossSkillConfig.ultimate_for(boss_id) != "":
				skills.append(BossSkillConfig.ultimate_for(boss_id))
			for skill in skills:
				all_methods = all_methods and kits[theme].has_method("_skill_" + skill)
		check(all_methods, "%s kit implements every skill" % theme)
	# Every value is a CSV row (boss.<key>) and loads without warnings.
	var csv := FileAccess.get_file_as_string(Tuning.CSV_PATH)
	var missing: Array[String] = []
	for key in BossSkillConfig.DEFAULTS:
		if not csv.contains("\nboss.%s," % key):
			missing.append(key)
	check(missing.is_empty(), "every boss value is in config/tuning.csv (%d keys, missing %s)" % [BossSkillConfig.DEFAULTS.size(), str(missing)])
	check(Tuning.last_report.warnings.is_empty(), "tuning CSV loads without warnings %s" % str(Tuning.last_report.warnings))
	check(csv.contains("\nboss.hit_cap_pct,0.4,"), "boss.hit_cap_pct = 0.40 (owner)")
	var per_skill := true
	for boss_id in BossSkillConfig.SKILLS:
		var skills: Array = BossSkillConfig.skills_for(boss_id).duplicate()
		for skill in skills:
			per_skill = per_skill and BossSkillConfig.DEFAULTS.has("%s.%s.reach" % [boss_id, skill])
	check(per_skill, "every skill has a reach value (range weighting)")
	# Tuning applies: a CSV override reaches the config.
	var config := GameData.boss_skills()
	var before := config.value("stone_guardian.rune_cleave.damage")
	check(Tuning.has_key("boss.stone_guardian.rune_cleave.damage") and Tuning.current_value("boss.stone_guardian.rune_cleave.damage") == before, "boss skill values are live tuning keys")
	# Art: every listed effect is on disk with its frame count; the ZIPs are ignored by Git.
	var frames_ok := true
	for kind in BossFx.KINDS:
		for index in range(int(BossFx.KINDS[kind][0])):
			frames_ok = frames_ok and ResourceLoader.exists(BossFx.FOLDER + "%s/%02d.png" % [kind, index])
	check(frames_ok and BossFx.KINDS.size() == 39, "all 39 boss effects load from assets/pixel/vfx/boss")
	var ignore := FileAccess.get_file_as_string("res://.gitignore")
	check(ignore.contains("Dungeon10_BatchB1_Stone_FINAL.zip") and ignore.contains("Dungeon10_BatchB2_Arcane_FINAL.zip") and ignore.contains("Dungeon10_BatchB3_Forged_FINAL.zip") and ignore.contains("Dungeon10_BatchB4_Root_FINAL.zip"), "the four boss art ZIPs are in .gitignore")
	# Phase lines in EN and TH.
	var lines_ok := Loc.has_key("boss.phase2")
	for boss_id in BossSkillConfig.FINAL_BOSSES:
		lines_ok = lines_ok and Loc.has_key("boss.%s.ult" % boss_id)
	Loc.set_language("th")
	var th_ok := Loc.t("boss.phase2") != "boss.phase2" and Loc.t("boss.phase2") != "The Heart beats faster…"
	Loc.set_language("en")
	check(lines_ok and th_ok and Loc.t("boss.phase2") == "The Heart beats faster…", "phase lines exist in EN and TH")


func _test_scaling_math() -> void:
	var boss := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate() as BossEnemy
	boss.boss_kind = "mini"
	boss.theme_id = "stone_ruins"
	var min_windup := GameData.difficulty().ai_min_telegraph
	check(is_equal_approx(boss.windup(), 0.65), "Mini wind-up 0.65 s")
	boss.mode_id = "hardcore"
	check(is_equal_approx(boss.windup(), 0.65 * 0.9), "Hardcore: wind-up -10% (0.585 s)")
	boss.mode_id = "endless"
	boss.tier = 2
	check(is_equal_approx(boss.windup(), 0.65 * 0.84) and is_equal_approx(boss.area_mult(), 1.1) and boss.count_bonus() == 2, "Endless tier 2: wind-up -16%, area +10%, +2 projectiles")
	boss.tier = 12
	check(boss.windup() == min_windup and is_equal_approx(boss.area_mult(), 1.3) and boss.count_bonus() == 3, "Endless tier 12: wind-up floor %.2f s, area cap +30%%, projectile cap +3" % min_windup)
	boss.mode_id = "hardcore"
	boss.tier = 0
	boss.boss_kind = "final"
	boss.phase = 2
	check(is_equal_approx(boss.windup(), 0.45 * 0.9) and boss.windup() >= min_windup, "Hardcore Final P2: 0.45 s x 0.9 = 0.405 s (above the floor)")
	check(is_equal_approx(boss.windup(0.0, true), 1.2 * 0.9), "Hardcore Ultimate wave wind-up 1.08 s")
	check(boss.ult_repeat() == 14.0, "Hardcore Ultimate repeats every 14 s")
	boss.mode_id = "normal"
	check(boss.ult_repeat() == 18.0, "Normal Ultimate repeats every 18 s")
	boss.phase = 1
	check(is_equal_approx(boss.windup(), 0.55) and is_equal_approx(boss.cooldown(), 1.9), "Final P1: 0.55 s wind-up, 1.9 s pause")
	boss.phase = 2
	check(is_equal_approx(boss.windup(), 0.45) and is_equal_approx(boss.cooldown(), 1.5) and is_equal_approx(boss.area_mult(), 1.15) and is_equal_approx(boss.skill_damage(20.0), 23.0), "Final P2: 0.45 s, 1.5 s, area x1.15, damage x1.15")
	check(is_equal_approx(boss.skill_damage(40.0, true), 40.0), "Ultimates do not take the P2 damage bonus")
	boss.free()


func _test_bot_model() -> void:
	var normal := GameData.mode("normal")
	var rng := RandomNumberGenerator.new()
	for boss_id in BossSkillConfig.MINI_BOSSES:
		for hero_hp in [100.0, 85.0]:
			rng.seed = 830 + int(hero_hp)
			# Bot DPS such that the fight lasts the owner's 25 s target, Heart Clock stage 2.
			var clock := 150.0
			var dps := BossModel.boss_hp(boss_id, normal, 0, clock) / (25.0 * 0.55)
			var survived := 0
			var times: Array[float] = []
			for _trial in range(200):
				if BossModel.survives(boss_id, normal, 0, clock, dps, hero_hp, rng):
					survived += 1
				times.append(float(BossModel.simulate(boss_id, normal, 0, clock, dps, hero_hp, rng).time))
			times.sort()
			var share := survived / 200.0
			check(share >= 0.6, "bot model survives %s at full HP %.0f%% of 200 fights (hero %d HP, median fight %.1f s; need >= 60%%)" % [boss_id, share * 100.0, int(hero_hp), times[100]])
	# The model never lets one boss hit exceed the cap.
	var hardcore := GameData.mode("hardcore")
	var capped := true
	for boss_id in BossSkillConfig.FINAL_BOSSES:
		var fight := BossModel.simulate(boss_id, hardcore, 0, 900.0, 400.0, 100.0, rng)
		for amount in fight.hits:
			capped = capped and float(amount) <= 40.0 + 0.001
		capped = capped and fight.has("summon_hits")
	check(capped, "model: Hardcore at Heart Clock 15:00 still caps every boss hit at 40 HP of 100")


# --- Scene tests -----------------------------------------------------------------------------------

func _test_boss_hp_and_cap() -> void:
	var config := GameData.boss_skills()
	for theme in BOSSES:
		for kind in ["mini", "final"]:
			var boss := _boss(theme, kind)
			boss.hp_mult = 1.0
			await physics(1)
			check(is_equal_approx(boss.health.max_health, config.value(boss.boss_id + ".hp")), "%s HP comes from boss.%s.hp (%d)" % [boss.boss_id, boss.boss_id, int(boss.health.max_health)])
			boss.queue_free()
			await physics(1)
	# Hit cap: a huge damage multiplier still deals at most 40% of the hero's max HP per hit.
	player.health.max_health = 100.0
	player.health.reset_health()
	var colossus := _boss("stone_ruins", "final", Vector2(480, 250))
	colossus.damage_mult = 50.0
	await physics(1)
	player.global_position = Vector2(480, 300)
	var armor: float = 1.0 - player.damage_reduction()
	await colossus.cast("hammer_slam")
	check(is_equal_approx(100.0 - player.health.current_health, 40.0 * armor), "hit cap: Hammer Slam x50 is capped at 40 of 100 HP before armor (took %.1f)" % (100.0 - player.health.current_health))
	player.health.reset_health()
	colossus.damage_mult = 1.0
	colossus._attack_timer = 9999.0
	await colossus.cast("hammer_slam")
	check(is_equal_approx(100.0 - player.health.current_health, 20.0 * armor), "Hammer Slam deals its base 20 under the cap (took %.1f)" % (100.0 - player.health.current_health))
	colossus.queue_free()


func _test_phases() -> void:
	var final := _boss("arcane_ruins", "final")
	await physics(1)
	var phases: Array[int] = []
	final.phase_changed.connect(func(value: int): phases.append(value))
	check(final.phase == 1 and final.usable_skills().size() == 2, "Final P1 uses skills 1-2")
	_hurt_to(final, 0.61)
	check(final.phase == 1, "still P1 at 61% HP")
	_hurt_to(final, 0.59)
	check(final.phase == 2 and final.usable_skills().size() == 4 and phases == [2], "P2 below 60%: skills 1-4")
	_hurt_to(final, 0.29)
	check(final.phase == 3 and final.ult_timer == 0.0 and phases == [2, 3], "P3 below 30%: the Ultimate is due at once")
	var banner: Node = scene.m3_interface.find_child("BossName", true, false)
	check(banner != null, "boss banner exists for the phase line")
	# The boss casts the Ultimate as soon as it is idle, then waits ult_repeat.
	final._attack_timer = 0.0
	Engine.time_scale = 3.0
	var waited := 0.0
	while final.skill_log.is_empty() and waited < 3.0:
		await physics(1)
		waited += 1.0 / 60.0
	check(not final.skill_log.is_empty() and final.skill_log[0] == "collapsing_starfield", "P3: the first cast is the Ultimate (%s)" % str(final.skill_log))
	while final.state == "casting":
		await physics(1)
	Engine.time_scale = 1.0
	check(final.ult_timer > 17.0 and final.ult_timer <= 18.0, "after the Ultimate it repeats in 18 s (%.2f)" % final.ult_timer)
	check(not final.is_dead() and final.health.current_health > 0.0, "the boss is not invulnerable but survives the Ultimate here")
	final.health.take_damage(10.0)
	check(final.health.current_health < final.health.max_health * 0.29, "the boss takes damage during P3")
	final.queue_free()
	# Phase line text.
	scene.m3_interface.show_boss_phase("astral_nexus", 2)
	check((scene.m3_interface.find_child("BossLine", true, false) as Label).text == Loc.t("boss.phase_line", {"n": 2, "text": "The Heart beats faster…"}), "P2 shows the phase line (v0.8.5b: with the phase number)")
	scene.m3_interface.show_boss_phase("astral_nexus", 3)
	check((scene.m3_interface.find_child("BossLine", true, false) as Label).text == Loc.t("boss.phase_line", {"n": 3, "text": Loc.t("boss.astral_nexus.ult")}), "P3 shows the Ultimate name")
	# Mini Boss enrage at 50%: shorter pause, skill 3 picked more.
	var mini := _boss("stone_ruins", "mini")
	await physics(1)
	player.global_position = Vector2(480, 520) + Vector2(2000, 0)
	var calm := _pick_share(mini, "rune_circles")
	var calm_pause := mini.cooldown()
	_hurt_to(mini, 0.51)
	check(not mini.enraged, "Mini not enraged at 51%")
	_hurt_to(mini, 0.49)
	var angry := _pick_share(mini, "rune_circles")
	check(mini.enraged and is_equal_approx(mini.cooldown(), calm_pause * 0.75), "Mini enrages below 50%%: pause x0.75 (%.2f -> %.2f)" % [calm_pause, mini.cooldown()])
	check(angry > calm + 0.1, "enraged: skill 3 is picked more often (%.0f%% -> %.0f%%)" % [calm * 100.0, angry * 100.0])
	# Never the same skill twice in a row.
	var repeats := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	mini.last_skill = ""
	for _pick in range(300):
		var skill := mini.pick_skill(rng)
		if skill == mini.last_skill:
			repeats += 1
		mini.last_skill = skill
	check(repeats == 0, "no skill is picked twice in a row")
	mini.queue_free()
	player.global_position = Vector2(480, 300)


func _pick_share(boss: BossEnemy, skill: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hits := 0
	for _pick in range(3000):
		boss.last_skill = ""
		if boss.pick_skill(rng) == skill:
			hits += 1
	return hits / 3000.0


func _test_effects() -> void:
	player.set_physics_process(true)
	player.global_position = Vector2(300, 300)
	await physics(2)
	# Root: no walking, Dash still works, ends after its time.
	player.apply_root(0.5)
	player._touch_vector = Vector2.RIGHT
	var start := player.global_position
	await physics(10)
	check(player.is_rooted() and player.global_position.distance_to(start) < 1.0, "rooted: no walking")
	check(player.request_dash(Vector2.RIGHT), "rooted: Dash still works")
	await physics(20)
	check(player.global_position.x > start.x + 40.0, "rooted: the dash moved the hero")
	await wait(0.5)
	check(not player.is_rooted(), "root ends after its duration")
	var walked := player.global_position
	await physics(10)
	check(player.global_position.x > walked.x + 5.0, "walking works again after the root")
	player._touch_vector = Vector2.ZERO
	# Slow.
	player.apply_slow(0.3, 0.3)
	check(is_equal_approx(player.slow_factor(), 0.7), "slow: 30% slower")
	await wait(0.4)
	check(player.slow_factor() == 1.0 and not player.is_slowed(), "slow ends after its duration")
	# Pull.
	player.global_position = Vector2(300, 300)
	await physics(2)
	player.apply_pull(Vector2(420, 300), 120.0, 0.3)
	await physics(10)
	check(player.global_position.x > 305.0 and player.is_pulled(), "pull draws the hero toward the centre")
	await wait(0.35)
	var pulled := player.global_position
	await physics(10)
	check(not player.is_pulled() and pulled.distance_to(player.global_position) < 1.0, "pull ends after its duration")
	# Yank (Chain Hook) and a dash breaks it.
	player.global_position = Vector2(300, 300)
	await physics(2)
	player.apply_yank(Vector2(450, 300), 0.25)
	await wait(0.35)
	check(not player.is_yanked() and player.global_position.distance_to(Vector2(450, 300)) < 12.0, "yank carries the hero to the boss and ends")
	player._dash_cooldown_remaining = 0.0
	player.apply_yank(Vector2(200, 300), 1.0)
	player.request_dash(Vector2.UP)
	check(not player.is_yanked(), "a dash breaks the yank")
	await physics(30)
	# A real Root Snare roots for 1 s; leaving a steam cloud ends its slow; all effects clear on reset.
	var warden := _boss("rootbound", "mini", Vector2(480, 120))
	await physics(1)
	player.global_position = Vector2(480, 330)
	player._touch_vector = Vector2.ZERO
	await physics(2)
	await warden.cast("root_snare")
	check(player.is_rooted(), "Root Snare hit roots the hero")
	await wait(1.0)
	check(not player.is_rooted(), "Root Snare root ends after 1 s")
	player.apply_root(5.0)
	player.apply_pull(Vector2.ZERO, 50.0, 5.0)
	player.apply_slow(0.4, 5.0)
	player.prepare_for_room(Vector2(300, 300))
	check(not player.is_rooted() and not player.is_pulled() and not player.is_slowed(), "room change clears root, pull and slow")
	warden.queue_free()
	player.set_physics_process(false)


func _test_rings_dash() -> void:
	player.health.max_health = 100.0
	player.health.reset_health()
	player.global_position = Vector2(480, 300)
	var kit := StoneKit.new()
	var boss := _boss("stone_ruins", "final", Vector2(480, 160))
	await physics(1)
	kit.boss = boss
	var ring := kit.wave_ring(Vector2(480, 300) + Vector2(-120, 0), 400.0, 18.0, 300.0, 16.0, "stone/shockwave_ring", [], true)
	player._dash_remaining = 9999.0
	await wait(0.6)
	player._dash_remaining = 0.0
	check(player.health.current_health == 100.0, "Shockwave Rings: a dashing hero passes through")
	ring = kit.wave_ring(Vector2(480, 300) + Vector2(-120, 0), 400.0, 18.0, 300.0, 16.0, "stone/shockwave_ring", [], true)
	await wait(0.6)
	check(player.health.current_health < 100.0, "Shockwave Rings: a hero not dashing is hit (%.0f)" % player.health.current_health)
	# A ring with a gap: the hero in the gap is safe.
	player.health.reset_health()
	ring = kit.wave_ring(Vector2(480, 300) + Vector2(-120, 0), 400.0, 18.0, 300.0, 16.0, "vine", [[0.0, deg_to_rad(40.0)]])
	await wait(0.6)
	await wait(0.4)
	check(player.health.current_health == 100.0, "a hero in a ring gap is safe (took %.0f)" % (100.0 - player.health.current_health))
	boss.queue_free()


func _test_no_rewards() -> void:
	var nexus := _boss("arcane_ruins", "final", Vector2(480, 160))
	await physics(1)
	var exp_before := state.exp
	var gold_before := state.gold
	var kills_before: int = scene.kills
	var living_before: int = scene._living_enemies
	Engine.time_scale = 3.0
	await nexus.cast("mirror_images")
	Engine.time_scale = 1.0
	var clones := get_nodes_in_group("boss_clones")
	check(clones.size() == 2, "Mirror Images makes 2 clones")
	var clone_tint := false
	for clone in clones:
		for child in clone.get_children():
			if child is AnimatedSprite2D and (child as AnimatedSprite2D).sprite_frames == nexus.pixel_animator.sprite_frames:
				clone_tint = (child as CanvasItem).modulate.is_equal_approx(ArcaneKit.CLONE_TINT)
	check(clone_tint, "clones use the boss sprite tinted cyan and semi-transparent")
	check(not nexus.kit.can_cast("mirror_images"), "no new clones while clones are alive")
	for clone in clones:
		player.apply_weapon_damage(clone, 5.0, "sword")
	await physics(2)
	check(get_nodes_in_group("boss_clones").is_empty(), "one hit kills a clone")
	check(state.exp == exp_before and state.gold == gold_before and scene.kills == kills_before and scene._living_enemies == living_before, "clones give no EXP, Gold or kill credit and do not hold the room")
	nexus.queue_free()
	await physics(2)
	# Heart Blossom HP = blossom_hits x the average weapon hit; Saplings respect the cap.
	var treant := _boss("rootbound", "final", Vector2(480, 200))
	await physics(1)
	treant.kit.skill = "heart_of_the_forest"
	var expected: float = 3.0 * treant.kit.average_hit()
	treant.kit.skill = "call_saplings"
	Engine.time_scale = 3.0
	await treant.cast("call_saplings")
	await treant.cast("call_saplings")
	await treant.cast("call_saplings")
	await wait(0.6)
	var summons := get_nodes_in_group("boss_summons").size()
	check(summons == 6, "Call the Saplings: 3 per cast, at most 6 alive (%d)" % summons)
	check(not treant.kit.can_cast("call_saplings"), "no more Saplings at the cap")
	check(scene._living_enemies == living_before, "summons do not hold the room")
	var heart_started := [false]
	treant.ultimate_wave.connect(func(_i, _p): heart_started[0] = true)
	treant.cast("heart_of_the_forest")
	await wait(0.3)
	var blossoms := get_nodes_in_group("heart_blossoms")
	check(blossoms.size() == 3 and is_equal_approx((blossoms[0] as BossTarget).max_hp, expected), "Heart Blossoms: 3, each with %.1f HP (3 average hits)" % expected)
	for blossom in blossoms:
		(blossom as BossTarget).take_damage(99999.0)
	treant.health.current_health = treant.health.max_health * 0.5
	await _until_idle(treant)
	Engine.time_scale = 1.0
	check(is_equal_approx(treant.health.current_health, treant.health.max_health * 0.5), "all Heart Blossoms destroyed: no heal")
	# Boss death frees every summon, hazard and target.
	treant.health.take_damage(treant.health.max_health * 2.0)
	await physics(2)
	check(get_nodes_in_group("boss_summons").filter(func(node): return not node.is_queued_for_deletion()).is_empty() and get_nodes_in_group("boss_spawned").filter(func(node): return not node.is_queued_for_deletion()).is_empty(), "boss death clears its summons and hazards")
	await wait(1.0)


func _test_blink_untargetable() -> void:
	var boss := _boss("arcane_ruins", "mini", Vector2(480, 160))
	await physics(1)
	boss._attack_timer = 0.0
	player.blink_phase = "gone"
	await physics(10)
	check(boss.skill_log.is_empty() and boss.state == "idle", "no skill starts while the Astral Blinker is gone")
	var orb := boss.kit.orb(Vector2(300, 300), Vector2.RIGHT * 100.0, 5.0, "arcane/arcane_orb", 26.0, 3.0, 200.0)
	orb.velocity = Vector2.UP * 100.0
	await physics(10)
	check(absf(orb.velocity.angle() - Vector2.UP.angle()) < 0.01, "orbs do not steer while the hero is gone")
	player.blink_phase = ""
	await physics(10)
	check(absf(orb.velocity.angle() - Vector2.UP.angle()) > 0.05, "orbs steer again once the hero is back")
	boss.queue_free()


func _test_charge_stun() -> void:
	scene.arena.apply_room("ring", "stone_ruins", 0)
	await physics(2)
	var block_left := RoomLayout.ORIGIN.x + 8 * RoomLayout.CELL
	var y := RoomLayout.cell_center(Vector2i(0, 6)).y
	var guardian := _boss("stone_ruins", "mini", Vector2(block_left - 120.0, y))
	player.global_position = Vector2(block_left + 200.0, y)
	await physics(2)
	guardian.cast("shield_charge")
	var stunned := false
	var waited := 0.0
	while waited < 2.5 and not stunned:
		await physics(1)
		waited += 1.0 / 60.0
		stunned = guardian.is_stunned()
	check(stunned and guardian.global_position.x < block_left, "Shield Charge into a pillar stuns the boss")
	await wait(1.0)
	check(not guardian.is_stunned(), "the stun ends after 0.9 s")
	await _until_idle(guardian)
	guardian.queue_free()


func _test_controller_mode() -> void:
	scene.run_state = "select"
	scene.auto_spawn = true
	scene.select_character("warrior", "hardcore")
	await frames(2)
	for index in range(scene.dungeon.size()):
		if String(scene.dungeon[index].type) == DungeonGenerator.ROOM_MINI_BOSS:
			scene.current_room_index = index
			break
	scene.player.set_physics_process(false)
	scene.m3_interface.force_close()
	scene._enter_current_room()
	scene.m3_interface.force_close()
	paused = false
	await wait(GameData.feedback().spawn_marker_time + 1.0)
	var boss := get_first_node_in_group("bosses") as BossEnemy
	print("controller: mode %s room %d type %s run_state %s boss %s" % [scene.selected_mode, scene.current_room_index, String(scene.get_current_room().get("type", "")), scene.run_state, str(boss)])
	check(boss != null and boss.mode_id == "hardcore" and boss.tier == 0, "the controller passes the run mode to the boss")
	check(boss != null and is_equal_approx(boss.health.max_health, GameData.boss_skills().value(boss.boss_id + ".hp") * boss.hp_mult), "room boss HP = boss.<id>.hp x mode, tier and clock")


## Casts every skill of every boss in a mode; checks wind-ups and telegraphs.
func _test_cast_all(mode_id: String, tier: int) -> void:
	var floor_time := GameData.difficulty().ai_min_telegraph
	for theme in BOSSES:
		for kind in ["mini", "final"]:
			scene.clear_effects()
			player.global_position = Vector2(480, 330)
			var boss := _boss(theme, kind, Vector2(480, 170), mode_id, tier)
			await physics(1)
			if kind == "final":
				_hurt_to(boss, 0.5)
			var skills := boss.usable_skills()
			var cast_ok := true
			var telegraphs_ok := true
			var damaging_ok := true
			for skill in skills:
				var before := boss.telegraph_log.size()
				await _until_idle(boss)
				if boss.state == "stunned":
					await wait(2.0)
				await boss.cast(skill)
				boss._attack_timer = 9999.0
				if not is_instance_valid(boss):
					cast_ok = false
					break
				if boss.state == "stunned":
					await wait(2.0)
				var logged := boss.telegraph_log.slice(before)
				if skill != "call_saplings":
					cast_ok = cast_ok and not logged.is_empty()
					var damaging := false
					for entry in logged:
						telegraphs_ok = telegraphs_ok and float(entry.windup) >= floor_time - 0.0001
						damaging = damaging or bool(entry.damaging)
					damaging_ok = damaging_ok and damaging
			check(cast_ok, "[%s t%d] %s: every skill casts and telegraphs (%s)" % [mode_id, tier, boss.boss_id, ", ".join(skills)])
			var short: Array = boss.telegraph_log.filter(func(entry): return float(entry.windup) < floor_time - 0.0001)
			check(telegraphs_ok and damaging_ok, "[%s t%d] %s: every damaging skill telegraphs >= %.2f s (short: %s, damaging %s)" % [mode_id, tier, boss.boss_id, floor_time, str(short), str(damaging_ok)])
			if mode_id == "endless" and tier >= 3:
				var shortest := 99.0
				for entry in boss.telegraph_log:
					shortest = minf(shortest, float(entry.windup))
				check(is_equal_approx(shortest, floor_time), "[endless t%d] %s: wind-ups reach the %.2f s floor, never below" % [tier, boss.boss_id, floor_time])
			boss.clear_spawned()
			boss.queue_free()
			await physics(2)
			await wait(0.3)


## Every Ultimate wave has a safe spot: a hero moved onto it each wave takes no damage; a hero
## left in the danger is hit.
func _test_ultimate_safe(theme: String) -> void:
	player.health.max_health = 1000.0
	player.health.reset_health()
	var final := _boss(theme, "final", Vector2(480, 270))
	await physics(1)
	_hurt_to(final, 0.25)
	final._attack_timer = 9999.0
	final.ult_timer = 9999.0
	# Fixed kit randomness so the safe and danger spots are repeatable.
	final.kit.rng.seed = 8303
	player.global_position = final.global_position + Vector2(0, 60)
	var waves: Array = []
	final.ultimate_wave.connect(func(index: int, points: Array):
		waves.append(points.size())
		if not points.is_empty():
			player.global_position = points[0])
	var ult := BossSkillConfig.ultimate_for(final.boss_id)
	await final.cast(ult)
	final._attack_timer = 9999.0
	final.ult_timer = 9999.0
	await wait(2.5)
	var all_safe := waves.size() > 0
	for count in waves:
		all_safe = all_safe and int(count) > 0
	check(all_safe, "%s: every Ultimate wave has a gold safe spot (%d waves)" % [ult, waves.size()])
	check(player.health.current_health == 1000.0, "%s: a hero on the safe spots takes no damage (took %.0f)" % [ult, 1000.0 - player.health.current_health])
	# Control: standing still in the danger is hit at least once.
	scene.clear_effects()
	await physics(2)
	player.health.reset_health()
	final.state = "idle"
	final.global_position = Vector2(480, 270)
	var danger := Vector2(140, 110) if theme != "forged_remnants" else Vector2(150, 110)
	for connection in final.ultimate_wave.get_connections():
		final.ultimate_wave.disconnect(connection.callable)
	final.ultimate_wave.connect(func(_index: int, _points: Array): player.global_position = danger)
	player.global_position = danger
	await _until_idle(final)
	final.state = "idle"
	await final.cast(ult)
	final._attack_timer = 9999.0
	final.ult_timer = 9999.0
	await wait(2.5)
	check(player.health.current_health < 1000.0, "%s: a hero left in the danger is hit (took %.0f; casts %s, telegraphs %d, hero at %s)" % [ult, 1000.0 - player.health.current_health, str(final.skill_log), final.telegraph_log.size(), str(player.global_position)])
	final.queue_free()
	await physics(2)
