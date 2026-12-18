extends RefCounted
## v0.8.3 boss fight MODEL for the balance bot and tests/v083_boss_skills_test.gd (INFERRED,
## report only). It walks the real skill rules (phases, pick without repeats, wind-ups, Hardcore,
## Endless, the hit cap, the Ultimate timer) using the values in boss.* and gives each damaging
## opportunity a hit chance:
##   area skills:  P_BASE x sqrt(area / AREA_REF) x sqrt(REF_WINDUP / wind-up), within P_MIN..P_MAX
##   rings, orbs, beams, clones and Ultimate waves: the fixed chances below.
## The boss loses HP continuously at the bot DPS x uptime (as in the bot).
## Usage: const Model := preload("res://tools/boss_fight_model.gd"); Model.simulate(...)

const P_BASE := 0.3
const P_MIN := 0.05
const P_MAX := 0.6
const AREA_REF := 31416.0       # a circle of r 100
const REF_WINDUP := 0.55
const P_RING := 0.15            # per shockwave ring (Dash through or stay out of range)
const P_ORB := 0.22             # per orb volley
const P_BEAM := 0.08            # per prayer beam tick window
const P_CLONE := 0.12           # per clone volley
const CLONE_LIFE := 0.6         # share of clone volleys fired before the clone is killed
const P_ULT := 0.12             # per Ultimate wave (gold safe zones shown)
const P_DOT := 0.5              # chance to stand in a lingering zone for DOT_TIME
const DOT_TIME := 1.0
const STUN_CHANCE := 0.4        # Shield Charge hits a wall, pillar or pit
const HEAL_CHANCE := 0.5        # Heart Blossoms left standing
const SAPLING_DAMAGE := 10.0    # Sporeling hit (base enemy damage)
const MAX_TIME := 900.0


static func cfg() -> BossSkillConfig:
	return GameData.boss_skills()


static func value(boss_id: String, skill: String, name: String) -> float:
	return cfg().value("%s.%s.%s" % [boss_id, skill, name])


static func rule(name: String) -> float:
	return cfg().value("rules." + name)


## Boss HP in a room (mode x Endless tier x Heart Clock).
static func boss_hp(boss_id: String, mode: RunModeDefinition, tier: int, clock: float) -> float:
	return cfg().value(boss_id + ".hp") * mode.boss_hp_mult * mode.tier_hp_mult(tier) * GameData.difficulty().clock_hp_mult(clock)


static func damage_mult(mode: RunModeDefinition, tier: int, clock: float) -> float:
	return mode.boss_damage_mult * mode.tier_damage_mult(tier) * GameData.difficulty().clock_damage_mult(clock)


## One fight. Returns {"time", "hits": [raw boss hit before armor, capped], "summon_hits":
## [Sporeling hits, not capped], "boss_hp", "casts"}.
## player_dps x uptime is the damage the boss takes per second.
static func simulate(boss_id: String, mode: RunModeDefinition, tier: int, clock: float, player_dps: float, player_max_hp: float, rng: RandomNumberGenerator, uptime := 0.55) -> Dictionary:
	var final := BossSkillConfig.is_final(boss_id)
	var hardcore := mode.id == "hardcore"
	var endless_tier := tier if mode.endless else 0
	var total_hp := boss_hp(boss_id, mode, endless_tier, clock)
	var hp := total_hp
	var eff_dps := maxf(1.0, player_dps * uptime)
	var mult := damage_mult(mode, endless_tier, clock)
	var cap := player_max_hp * cfg().value("hit_cap_pct")
	var skills := BossSkillConfig.skills_for(boss_id)
	var ultimate := BossSkillConfig.ultimate_for(boss_id)
	var time := rule("first_skill_delay")
	hp -= eff_dps * time
	var phase := 1
	var enraged := false
	var ult_timer := -1.0
	var last := ""
	var hits: Array[float] = []
	var summon_hits: Array[float] = []
	var casts := 0
	while hp > 0.0 and time < MAX_TIME:
		var share := hp / total_hp
		if final:
			if phase == 1 and share <= rule("p2_at"):
				phase = 2
			if phase == 2 and share <= rule("p3_at"):
				phase = 3
				ult_timer = 0.0
		elif not enraged and share <= rule("mini_enrage_at"):
			enraged = true
		var skill := ""
		if final and phase == 3 and ult_timer <= 0.0:
			skill = ultimate
		else:
			var usable: Array = skills.slice(0, 2) if final and phase == 1 else skills
			var choices: Array = []
			var weights: Array[float] = []
			for index in range(usable.size()):
				if usable[index] == last and usable.size() > 1:
					continue
				choices.append(usable[index])
				# Half the time the hero is within reach (x range_weight), half not.
				var weight := (1.0 + rule("range_weight")) * 0.5
				if not final and enraged and index == 2:
					weight *= rule("mini_enrage_skill3_weight")
				weights.append(weight)
			skill = _weighted(choices, weights, rng)
			last = skill
		var ctx := {
			"boss": boss_id, "skill": skill, "ult": skill == ultimate, "final": final, "phase": phase,
			"hardcore": hardcore, "tier": endless_tier, "mult": mult, "cap": cap, "rng": rng,
		}
		var result := _cast(ctx)
		casts += 1
		for amount in result.hits:
			hits.append(amount)
		for amount in result.get("summon_hits", []):
			summon_hits.append(amount)
		var pause: float = 0.0
		if not final:
			pause = rule("mini_cooldown") * (rule("mini_enrage_cooldown_mult") if enraged else 1.0)
		else:
			pause = rule("p1_cooldown") if phase == 1 else rule("p2_cooldown")
		var step: float = float(result.time) + pause
		time += step
		hp -= eff_dps * step
		hp = minf(total_hp, hp + float(result.get("heal", 0.0)) * total_hp)
		if skill == ultimate:
			ult_timer = rule("hardcore_ult_repeat") if hardcore else rule("ult_repeat")
		elif ult_timer > 0.0:
			ult_timer -= step
	# The last step overshoots; take the time back to the moment the boss hit 0 HP.
	if hp < 0.0:
		time -= -hp / eff_dps
	return {"time": maxf(0.0, time), "hits": hits, "summon_hits": summon_hits, "boss_hp": total_hp, "casts": casts}


static func windup(ctx: Dictionary, delay := 0.0) -> float:
	var base := 0.0
	if bool(ctx.ult):
		base = rule("ult_windup")
	elif not bool(ctx.final):
		base = rule("mini_windup")
	else:
		base = rule("p1_windup") if int(ctx.phase) == 1 else rule("p2_windup")
	base = maxf(base, delay)
	base *= rule("hardcore_windup_mult") if bool(ctx.hardcore) else 1.0
	base *= maxf(0.0, 1.0 - rule("tier_windup_step") * int(ctx.tier))
	return maxf(base, GameData.difficulty().ai_min_telegraph)


static func area_mult(ctx: Dictionary) -> float:
	if bool(ctx.ult):
		return 1.0
	var mult := rule("p2_area_mult") if bool(ctx.final) and int(ctx.phase) >= 2 else 1.0
	return mult * (1.0 + minf(rule("tier_area_step") * int(ctx.tier), rule("tier_area_max")))


static func count(ctx: Dictionary, name := "count") -> int:
	return maxi(1, int(round(v(ctx, name))) + int(minf(rule("tier_count_step") * int(ctx.tier), rule("tier_count_max"))))


static func v(ctx: Dictionary, name: String) -> float:
	return value(String(ctx.boss), String(ctx.skill), name)


static func hit(ctx: Dictionary, name := "damage") -> float:
	var p2 := rule("p2_damage_mult") if bool(ctx.final) and int(ctx.phase) >= 2 and not bool(ctx.ult) else 1.0
	return minf(v(ctx, name) * float(ctx.mult) * p2, float(ctx.cap))


static func p_area(area: float, seconds: float) -> float:
	return clampf(P_BASE * sqrt(maxf(0.0, area) / AREA_REF) * sqrt(REF_WINDUP / maxf(0.05, seconds)), P_MIN, P_MAX)


## One cast: {"time": seconds the boss is busy, "hits": [damage], "heal": share of max HP}.
static func _cast(ctx: Dictionary) -> Dictionary:
	var rng: RandomNumberGenerator = ctx.rng
	var hits: Array[float] = []
	var summon_hits: Array[float] = []
	var a := area_mult(ctx)
	var w := windup(ctx)
	var busy := w + 0.4
	var heal := 0.0
	var roll := func(p: float, amount: float) -> void:
		if rng.randf() < p:
			hits.append(amount)
	match String(ctx.skill):
		"rune_cleave", "molten_swipe":
			var r := v(ctx, "radius") * a
			roll.call(p_area(r * r * deg_to_rad(v(ctx, "arc")) * 0.5, w), hit(ctx))
			if String(ctx.skill) == "molten_swipe":
				roll.call(P_DOT, minf(v(ctx, "lava_dps") * float(ctx.mult) * DOT_TIME, float(ctx.cap)))
		"shield_charge":
			roll.call(p_area(v(ctx, "length") * v(ctx, "width") * a * a, w), hit(ctx))
			busy += 0.5 + (v(ctx, "stun") if rng.randf() < STUN_CHANCE else 0.0)
		"rune_circles", "falling_pillars":
			w = windup(ctx, v(ctx, "delay"))
			var r := v(ctx, "radius") * a
			roll.call(p_area(count(ctx) * PI * r * r * 0.5, w), hit(ctx))
			busy = w + 0.4
		"hammer_slam", "blink_nova":
			var r := v(ctx, "radius") * a
			roll.call(p_area(PI * r * r, w), hit(ctx))
		"root_snare":
			w = windup(ctx, v(ctx, "delay"))
			var r := v(ctx, "radius") * a
			roll.call(p_area(PI * r * r, w), hit(ctx))
			busy = w + 0.2
		"shockwave_rings":
			for _ring in range(int(v(ctx, "rings"))):
				roll.call(P_RING, hit(ctx))
			busy += v(ctx, "rings") * v(ctx, "interval")
		"earthsplitter", "root_wave", "piston_punch", "thorn_lance":
			roll.call(p_area(v(ctx, "length") * v(ctx, "width") * a * a, w), hit(ctx))
		"arcane_bolts":
			roll.call(P_ORB + 0.03 * (count(ctx) - 3), hit(ctx))
		"prayer_beams":
			for _tick in range(int(v(ctx, "duration") / maxf(0.1, v(ctx, "tick")))):
				roll.call(P_BEAM, hit(ctx))
			busy += v(ctx, "duration")
		"star_spiral":
			roll.call(P_ORB * 0.7, hit(ctx))
			roll.call(P_ORB * 0.7, hit(ctx))
			busy += v(ctx, "emit_time")
		"gravity_well":
			roll.call(0.25, hit(ctx))
			busy += v(ctx, "pull_time")
		"meteor_fall", "slag_mortar":
			var r := v(ctx, "radius") * a
			for _drop in range(count(ctx)):
				roll.call(p_area(PI * r * r, w), hit(ctx))
			busy += count(ctx) * v(ctx, "interval")
			if String(ctx.skill) == "slag_mortar":
				roll.call(P_DOT * 0.5, minf(v(ctx, "pool_dps") * float(ctx.mult) * DOT_TIME, float(ctx.cap)))
		"mirror_images":
			var volleys := int(v(ctx, "duration") / maxf(0.1, v(ctx, "volley_interval")) * v(ctx, "clones") * CLONE_LIFE)
			for _volley in range(volleys):
				roll.call(P_CLONE, hit(ctx))
		"steam_vents":
			var r := v(ctx, "radius") * a
			for _vent in range(int(ceil(count(ctx) * 0.5))):
				roll.call(p_area(PI * r * r, w), hit(ctx))
			busy += count(ctx) * v(ctx, "interval")
		"overheat_rush":
			for _charge in range(int(v(ctx, "charges"))):
				roll.call(p_area(v(ctx, "length") * v(ctx, "width") * a * a, w), hit(ctx))
			busy = (w + 0.45) * v(ctx, "charges") + v(ctx, "overheat")
		"chain_hook":
			var hooked: bool = rng.randf() < p_area(v(ctx, "length") * v(ctx, "width") * a * a, w)
			if hooked:
				hits.append(hit(ctx))
				roll.call(0.5, hit(ctx, "slam_damage"))
				busy += v(ctx, "pull_time") + w
		"furnace_pulse":
			var inner := v(ctx, "inner") * a
			var outer := v(ctx, "outer") * a
			for pulse in range(int(v(ctx, "pulses"))):
				var shape_area := PI * inner * inner if pulse % 2 == 0 else PI * (outer * outer - inner * inner)
				roll.call(p_area(shape_area, w), hit(ctx))
			busy = (w + 0.1) * v(ctx, "pulses")
		"spore_grove":
			roll.call(P_DOT, minf(v(ctx, "dps") * float(ctx.mult) * DOT_TIME * 1.2, float(ctx.cap)))
		"seed_volley":
			var r := v(ctx, "radius") * a
			for _seed in range(int(ceil(count(ctx) * 0.3))):
				roll.call(p_area(PI * r * r, w), hit(ctx))
			roll.call(0.15, hit(ctx, "bush_damage"))
		"call_saplings":
			for _sapling in range(int(v(ctx, "summons"))):
				if rng.randf() < 0.2:
					summon_hits.append(SAPLING_DAMAGE * float(ctx.mult))
		"branch_sweep":
			var r := v(ctx, "radius") * a
			roll.call(p_area(r * r * deg_to_rad(v(ctx, "arc")) * 0.5, w), hit(ctx))
		"cathedral_collapse", "collapsing_starfield":
			var waves := int(v(ctx, "waves") if ctx.skill == "cathedral_collapse" else v(ctx, "sweeps"))
			for _wave in range(waves):
				roll.call(P_ULT, hit(ctx))
			busy = waves * (w + v(ctx, "wave_gap"))
		"forge_eruption":
			for _wave in range(int(v(ctx, "waves"))):
				roll.call(P_ULT, hit(ctx))
			for _tick in range(2):
				roll.call(P_ULT, hit(ctx, "lava_damage"))
			busy = v(ctx, "slide_time") + w + v(ctx, "duration")
		"heart_of_the_forest":
			for _ring in range(int(v(ctx, "duration") / maxf(0.2, v(ctx, "ring_interval")))):
				roll.call(P_ULT * 0.7, hit(ctx))
			if rng.randf() < HEAL_CHANCE:
				heal = v(ctx, "heal_pct")
			busy = v(ctx, "duration") + 0.4
	return {"time": busy, "hits": hits, "summon_hits": summon_hits, "heal": heal}


static func _weighted(choices: Array, weights: Array[float], rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for weight in weights:
		total += weight
	var pick := rng.randf() * total
	for index in range(choices.size()):
		pick -= weights[index]
		if pick <= 0.0:
			return choices[index]
	return choices[choices.size() - 1]


## A fight at full HP with no flasks: true when the hero survives (armor ignored).
static func survives(boss_id: String, mode: RunModeDefinition, tier: int, clock: float, player_dps: float, player_max_hp: float, rng: RandomNumberGenerator, uptime := 0.55) -> bool:
	var fight := simulate(boss_id, mode, tier, clock, player_dps, player_max_hp, rng, uptime)
	var hp := player_max_hp
	for amount in fight.hits + fight.summon_hits:
		hp -= float(amount)
		if hp <= 0.0:
			return false
	return true
