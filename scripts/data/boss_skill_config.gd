class_name BossSkillConfig
extends Resource
## v0.8.3 boss skills (docs/v082-boss-skills-spec.md). Defaults here and in
## data/bosses/boss_skills.tres; every value is overridable from config/tuning.csv as
## boss.<key> (boss.<id>.<skill>.<value>, boss.<id>.hp, boss.rules.*, boss.hit_cap_pct).
## Telegraphs are never shorter than ai.min_telegraph.

## Skills per boss in spec order (1..3 for a Mini Boss, 1..4 for a Final Boss).
const SKILLS := {
	"stone_guardian": ["rune_cleave", "shield_charge", "rune_circles"],
	"temple_colossus": ["hammer_slam", "falling_pillars", "shockwave_rings", "earthsplitter"],
	"arcane_bishop": ["arcane_bolts", "blink_nova", "prayer_beams"],
	"astral_nexus": ["star_spiral", "gravity_well", "meteor_fall", "mirror_images"],
	"steam_juggernaut": ["piston_punch", "steam_vents", "overheat_rush"],
	"forge_lord": ["molten_swipe", "slag_mortar", "chain_hook", "furnace_pulse"],
	"grove_warden": ["thorn_lance", "root_snare", "spore_grove"],
	"elder_treant": ["root_wave", "seed_volley", "call_saplings", "branch_sweep"],
}
const ULTIMATES := {
	"temple_colossus": "cathedral_collapse",
	"astral_nexus": "collapsing_starfield",
	"forge_lord": "forge_eruption",
	"elder_treant": "heart_of_the_forest",
}
const MINI_BOSSES := ["stone_guardian", "arcane_bishop", "steam_juggernaut", "grove_warden"]
const FINAL_BOSSES := ["temple_colossus", "astral_nexus", "forge_lord", "elder_treant"]
## Value names that get the Endless "+1 per tier" bonus (projectiles or landing spots).
const COUNT_KEYS := ["count"]
## Value names that grow with the phase 2 and Endless area multipliers.
const AREA_KEYS := ["radius", "length", "width", "inner", "outer", "core"]

const DEFAULTS := {
	"hit_cap_pct": 0.4,
	# Shared rules (spec section 1).
	"rules.mini_windup": 0.65,
	"rules.mini_cooldown": 2.2,
	"rules.mini_enrage_at": 0.5,
	"rules.mini_enrage_cooldown_mult": 0.75,
	"rules.mini_enrage_skill3_weight": 2.0,
	"rules.p1_windup": 0.55,
	"rules.p1_cooldown": 1.9,
	"rules.p2_at": 0.6,
	"rules.p3_at": 0.3,
	"rules.p2_windup": 0.45,
	"rules.p2_cooldown": 1.5,
	"rules.p2_damage_mult": 1.15,
	"rules.p2_area_mult": 1.15,
	"rules.ult_windup": 1.2,
	"rules.ult_repeat": 18.0,
	"rules.hardcore_ult_repeat": 14.0,
	"rules.hardcore_windup_mult": 0.9,
	"rules.tier_windup_step": 0.08,
	"rules.tier_area_step": 0.05,
	"rules.tier_area_max": 0.3,
	"rules.tier_count_step": 1.0,
	"rules.tier_count_max": 3.0,
	"rules.range_weight": 2.0,
	"rules.first_skill_delay": 1.2,
	"rules.stop_distance": 74.0,
	"rules.phase_shake_px": 7.0,
	"rules.phase_shake_time": 0.35,
	# v0.8.5b readability: the skill name above the boss on each cast (1 = on), how long it
	# stays, and the per-fight log user://boss_fights.log + Settings > Copy boss log (1 = on;
	# set 0 for builds that go to testers).
	"rules.skill_names": 1.0,
	"rules.skill_name_time": 1.1,
	"rules.fight_log": 1.0,
	# Boss HP (before the mode, Endless tier and Heart Clock multipliers). Owner 0.8.3: fights
	# of about 25 s (Mini) and 45 s (Final) in Normal; derived from the balance bot DPS model.
	"stone_guardian.hp": 1250.0,
	"arcane_bishop.hp": 1250.0,
	"steam_juggernaut.hp": 1250.0,
	"grove_warden.hp": 1250.0,
	"temple_colossus.hp": 6930.0,
	"astral_nexus.hp": 6930.0,
	"forge_lord.hp": 6930.0,
	"elder_treant.hp": 6930.0,
	# --- Stonebound -------------------------------------------------------------------------
	"stone_guardian.rune_cleave.damage": 14.0,
	"stone_guardian.rune_cleave.radius": 110.0,
	"stone_guardian.rune_cleave.arc": 110.0,
	"stone_guardian.rune_cleave.reach": 120.0,
	"stone_guardian.shield_charge.damage": 16.0,
	"stone_guardian.shield_charge.length": 220.0,
	"stone_guardian.shield_charge.width": 44.0,
	"stone_guardian.shield_charge.speed": 520.0,
	"stone_guardian.shield_charge.stun": 0.9,
	"stone_guardian.shield_charge.reach": 240.0,
	"stone_guardian.rune_circles.damage": 12.0,
	"stone_guardian.rune_circles.radius": 55.0,
	"stone_guardian.rune_circles.count": 3.0,
	"stone_guardian.rune_circles.delay": 0.9,
	"stone_guardian.rune_circles.spread": 95.0,
	"stone_guardian.rune_circles.reach": 600.0,
	"temple_colossus.hammer_slam.damage": 20.0,
	"temple_colossus.hammer_slam.radius": 120.0,
	"temple_colossus.hammer_slam.reach": 130.0,
	"temple_colossus.falling_pillars.damage": 18.0,
	"temple_colossus.falling_pillars.radius": 50.0,
	"temple_colossus.falling_pillars.count": 5.0,
	"temple_colossus.falling_pillars.delay": 1.0,
	"temple_colossus.falling_pillars.spread": 140.0,
	"temple_colossus.falling_pillars.obstacle_time": 4.0,
	"temple_colossus.falling_pillars.reach": 600.0,
	"temple_colossus.shockwave_rings.damage": 16.0,
	"temple_colossus.shockwave_rings.rings": 3.0,
	"temple_colossus.shockwave_rings.interval": 0.5,
	"temple_colossus.shockwave_rings.speed": 260.0,
	"temple_colossus.shockwave_rings.band": 18.0,
	"temple_colossus.shockwave_rings.max_radius": 380.0,
	"temple_colossus.shockwave_rings.reach": 320.0,
	"temple_colossus.earthsplitter.damage": 18.0,
	"temple_colossus.earthsplitter.length": 540.0,
	"temple_colossus.earthsplitter.width": 40.0,
	"temple_colossus.earthsplitter.speed": 560.0,
	"temple_colossus.earthsplitter.reach": 520.0,
	"temple_colossus.cathedral_collapse.damage": 40.0,
	"temple_colossus.cathedral_collapse.waves": 3.0,
	"temple_colossus.cathedral_collapse.safe_tiles": 2.0,
	"temple_colossus.cathedral_collapse.wave_gap": 0.35,
	# --- Arcane Echo ------------------------------------------------------------------------
	"arcane_bishop.arcane_bolts.damage": 10.0,
	"arcane_bishop.arcane_bolts.count": 3.0,
	"arcane_bishop.arcane_bolts.spread": 30.0,
	"arcane_bishop.arcane_bolts.speed": 150.0,
	"arcane_bishop.arcane_bolts.steer": 70.0,
	"arcane_bishop.arcane_bolts.life": 3.5,
	"arcane_bishop.arcane_bolts.reach": 420.0,
	"arcane_bishop.blink_nova.damage": 12.0,
	"arcane_bishop.blink_nova.radius": 80.0,
	"arcane_bishop.blink_nova.behind": 70.0,
	"arcane_bishop.blink_nova.reach": 600.0,
	"arcane_bishop.prayer_beams.damage": 14.0,
	"arcane_bishop.prayer_beams.beams": 4.0,
	"arcane_bishop.prayer_beams.length": 260.0,
	"arcane_bishop.prayer_beams.width": 20.0,
	"arcane_bishop.prayer_beams.duration": 3.0,
	"arcane_bishop.prayer_beams.turn": 40.0,
	"arcane_bishop.prayer_beams.tick": 0.5,
	"arcane_bishop.prayer_beams.reach": 260.0,
	"astral_nexus.star_spiral.damage": 10.0,
	"astral_nexus.star_spiral.count": 24.0,
	"astral_nexus.star_spiral.arms": 2.0,
	"astral_nexus.star_spiral.speed": 170.0,
	"astral_nexus.star_spiral.emit_time": 1.2,
	"astral_nexus.star_spiral.reach": 600.0,
	"astral_nexus.gravity_well.damage": 22.0,
	"astral_nexus.gravity_well.radius": 140.0,
	"astral_nexus.gravity_well.core": 60.0,
	"astral_nexus.gravity_well.pull_time": 2.5,
	"astral_nexus.gravity_well.pull_speed": 70.0,
	"astral_nexus.gravity_well.reach": 600.0,
	"astral_nexus.meteor_fall.damage": 22.0,
	"astral_nexus.meteor_fall.radius": 90.0,
	"astral_nexus.meteor_fall.count": 3.0,
	"astral_nexus.meteor_fall.interval": 0.6,
	"astral_nexus.meteor_fall.reach": 600.0,
	"astral_nexus.mirror_images.damage": 10.0,
	"astral_nexus.mirror_images.clones": 2.0,
	"astral_nexus.mirror_images.count": 1.0,
	"astral_nexus.mirror_images.volley_interval": 1.4,
	"astral_nexus.mirror_images.duration": 7.0,
	"astral_nexus.mirror_images.speed": 210.0,
	"astral_nexus.mirror_images.distance": 190.0,
	"astral_nexus.mirror_images.reach": 600.0,
	"astral_nexus.collapsing_starfield.damage": 38.0,
	"astral_nexus.collapsing_starfield.sweeps": 3.0,
	"astral_nexus.collapsing_starfield.lanes": 6.0,
	"astral_nexus.collapsing_starfield.gaps": 2.0,
	"astral_nexus.collapsing_starfield.dim": 0.45,
	"astral_nexus.collapsing_starfield.wave_gap": 0.35,
	# --- Forged Remnants --------------------------------------------------------------------
	"steam_juggernaut.piston_punch.damage": 16.0,
	"steam_juggernaut.piston_punch.length": 140.0,
	"steam_juggernaut.piston_punch.width": 50.0,
	"steam_juggernaut.piston_punch.reach": 150.0,
	"steam_juggernaut.steam_vents.damage": 12.0,
	"steam_juggernaut.steam_vents.count": 4.0,
	"steam_juggernaut.steam_vents.radius": 45.0,
	"steam_juggernaut.steam_vents.interval": 0.3,
	"steam_juggernaut.steam_vents.spread": 110.0,
	"steam_juggernaut.steam_vents.cloud_time": 2.0,
	"steam_juggernaut.steam_vents.slow": 0.3,
	"steam_juggernaut.steam_vents.reach": 600.0,
	"steam_juggernaut.overheat_rush.damage": 15.0,
	"steam_juggernaut.overheat_rush.charges": 3.0,
	"steam_juggernaut.overheat_rush.length": 200.0,
	"steam_juggernaut.overheat_rush.width": 44.0,
	"steam_juggernaut.overheat_rush.speed": 560.0,
	"steam_juggernaut.overheat_rush.overheat": 1.5,
	"steam_juggernaut.overheat_rush.reach": 320.0,
	"forge_lord.molten_swipe.damage": 20.0,
	"forge_lord.molten_swipe.radius": 130.0,
	"forge_lord.molten_swipe.arc": 140.0,
	"forge_lord.molten_swipe.lava_time": 3.0,
	"forge_lord.molten_swipe.lava_dps": 6.0,
	"forge_lord.molten_swipe.lava_width": 40.0,
	"forge_lord.molten_swipe.reach": 140.0,
	"forge_lord.slag_mortar.damage": 18.0,
	"forge_lord.slag_mortar.count": 4.0,
	"forge_lord.slag_mortar.radius": 55.0,
	"forge_lord.slag_mortar.interval": 0.25,
	"forge_lord.slag_mortar.pool_time": 4.0,
	"forge_lord.slag_mortar.pool_dps": 6.0,
	"forge_lord.slag_mortar.reach": 600.0,
	"forge_lord.chain_hook.damage": 14.0,
	"forge_lord.chain_hook.slam_damage": 18.0,
	"forge_lord.chain_hook.length": 300.0,
	"forge_lord.chain_hook.width": 26.0,
	"forge_lord.chain_hook.slam_radius": 90.0,
	"forge_lord.chain_hook.pull_time": 0.25,
	"forge_lord.chain_hook.reach": 300.0,
	"forge_lord.furnace_pulse.damage": 20.0,
	"forge_lord.furnace_pulse.inner": 100.0,
	"forge_lord.furnace_pulse.outer": 200.0,
	"forge_lord.furnace_pulse.pulses": 3.0,
	"forge_lord.furnace_pulse.reach": 220.0,
	"forge_lord.forge_eruption.damage": 42.0,
	"forge_lord.forge_eruption.slide_time": 0.5,
	"forge_lord.forge_eruption.duration": 6.0,
	"forge_lord.forge_eruption.safe_radius": 140.0,
	"forge_lord.forge_eruption.lava_damage": 10.0,
	"forge_lord.forge_eruption.lava_tick": 0.5,
	"forge_lord.forge_eruption.waves": 3.0,
	"forge_lord.forge_eruption.gaps": 2.0,
	"forge_lord.forge_eruption.gap_arc": 50.0,
	"forge_lord.forge_eruption.wave_speed": 200.0,
	"forge_lord.forge_eruption.band": 26.0,
	# --- Rootbound --------------------------------------------------------------------------
	"grove_warden.thorn_lance.damage": 15.0,
	"grove_warden.thorn_lance.length": 160.0,
	"grove_warden.thorn_lance.width": 36.0,
	"grove_warden.thorn_lance.reach": 170.0,
	"grove_warden.root_snare.damage": 10.0,
	"grove_warden.root_snare.radius": 50.0,
	"grove_warden.root_snare.delay": 0.8,
	"grove_warden.root_snare.root": 1.0,
	"grove_warden.root_snare.reach": 600.0,
	"grove_warden.spore_grove.dps": 5.0,
	"grove_warden.spore_grove.clouds": 3.0,
	"grove_warden.spore_grove.radius": 60.0,
	"grove_warden.spore_grove.duration": 4.0,
	"grove_warden.spore_grove.slow": 0.4,
	"grove_warden.spore_grove.heal_pct": 0.02,
	"grove_warden.spore_grove.spread": 120.0,
	"grove_warden.spore_grove.reach": 600.0,
	"elder_treant.root_wave.damage": 18.0,
	"elder_treant.root_wave.length": 720.0,
	"elder_treant.root_wave.width": 44.0,
	"elder_treant.root_wave.speed": 480.0,
	"elder_treant.root_wave.reach": 720.0,
	"elder_treant.seed_volley.damage": 8.0,
	"elder_treant.seed_volley.count": 8.0,
	"elder_treant.seed_volley.radius": 28.0,
	"elder_treant.seed_volley.grow_time": 2.0,
	"elder_treant.seed_volley.bush_time": 8.0,
	"elder_treant.seed_volley.bush_damage": 8.0,
	"elder_treant.seed_volley.reach": 600.0,
	"elder_treant.call_saplings.summons": 3.0,
	"elder_treant.call_saplings.max_alive": 6.0,
	"elder_treant.call_saplings.reach": 600.0,
	"elder_treant.branch_sweep.damage": 22.0,
	"elder_treant.branch_sweep.radius": 170.0,
	"elder_treant.branch_sweep.arc": 270.0,
	"elder_treant.branch_sweep.reach": 180.0,
	"elder_treant.heart_of_the_forest.damage": 36.0,
	"elder_treant.heart_of_the_forest.duration": 6.0,
	"elder_treant.heart_of_the_forest.ring_interval": 1.2,
	"elder_treant.heart_of_the_forest.gaps": 2.0,
	"elder_treant.heart_of_the_forest.gap_arc": 55.0,
	"elder_treant.heart_of_the_forest.ring_turn": 35.0,
	"elder_treant.heart_of_the_forest.ring_speed": 220.0,
	"elder_treant.heart_of_the_forest.band": 24.0,
	"elder_treant.heart_of_the_forest.blossoms": 3.0,
	"elder_treant.heart_of_the_forest.blossom_hits": 3.0,
	"elder_treant.heart_of_the_forest.heal_pct": 0.15,
}

## value name -> [min, max, EN text, TH text]
const VALUE_INFO := {
	"damage": [0, 10000, "damage per hit (HP)", "ดาเมจต่อครั้ง (HP)"],
	"slam_damage": [0, 10000, "slam damage after the pull (HP)", "ดาเมจทุบหลังดึง (HP)"],
	"lava_damage": [0, 10000, "lava damage per tick outside the safe circle (HP)", "ดาเมจลาวานอกวงปลอดภัยต่อครั้ง (HP)"],
	"bush_damage": [0, 10000, "thorn bush contact damage (HP)", "ดาเมจเมื่อชนพุ่มหนาม (HP)"],
	"dps": [0, 10000, "damage per second inside (HP/s)", "ดาเมจต่อวินาทีเมื่ออยู่ข้างใน (HP/วินาที)"],
	"lava_dps": [0, 10000, "lava strip damage per second (HP/s)", "ดาเมจแนวลาวาต่อวินาที (HP/วินาที)"],
	"pool_dps": [0, 10000, "lava pool damage per second (HP/s)", "ดาเมจบ่อลาวาต่อวินาที (HP/วินาที)"],
	"radius": [1, 2000, "radius (px)", "รัศมี (px)"],
	"slam_radius": [1, 2000, "slam radius (px)", "รัศมีทุบ (px)"],
	"safe_radius": [1, 2000, "final safe circle radius (px)", "รัศมีวงปลอดภัยสุดท้าย (px)"],
	"core": [1, 2000, "exploding centre radius (px)", "รัศมีจุดกลางที่ระเบิด (px)"],
	"inner": [1, 2000, "inner circle radius (px)", "รัศมีวงใน (px)"],
	"outer": [1, 2000, "outer ring radius (px)", "รัศมีวงนอก (px)"],
	"max_radius": [1, 3000, "largest ring radius (px)", "รัศมีวงใหญ่สุด (px)"],
	"arc": [1, 360, "angle (degrees)", "มุม (องศา)"],
	"gap_arc": [1, 180, "safe gap angle (degrees)", "มุมช่องปลอดภัย (องศา)"],
	"spread": [0, 1000, "spread around the target (px, or degrees for a fan)", "ระยะกระจายรอบเป้า (px หรือองศาถ้าเป็นแนวพัด)"],
	"length": [1, 3000, "length (px)", "ความยาว (px)"],
	"width": [1, 500, "width (px)", "ความกว้าง (px)"],
	"lava_width": [1, 500, "lava strip width (px)", "ความกว้างแนวลาวา (px)"],
	"band": [1, 500, "wave thickness (px)", "ความหนาของคลื่น (px)"],
	"behind": [0, 1000, "how far behind the hero it lands (px)", "ไปโผล่ข้างหลังฮีโร่ห่างกี่ px"],
	"distance": [0, 1000, "distance from the hero (px)", "ระยะห่างจากฮีโร่ (px)"],
	"reach": [0, 5000, "in range (double pick weight) when the hero is within this (px)", "ถือว่าอยู่ในระยะ (โอกาสเลือก x2) เมื่อฮีโร่อยู่ใกล้กว่านี้ (px)"],
	"count": [1, 100, "how many (Endless adds more per tier)", "จำนวน (โหมดไม่สิ้นสุดเพิ่มทุกเทียร์)"],
	"rings": [1, 50, "rings", "จำนวนวง"],
	"beams": [1, 16, "beams", "จำนวนลำแสง"],
	"arms": [1, 8, "spiral arms", "จำนวนแขนเกลียว"],
	"clones": [1, 8, "clones", "จำนวนร่างแยก"],
	"charges": [1, 10, "charges in a row", "พุ่งติดกันกี่ครั้ง"],
	"pulses": [1, 10, "pulses", "จำนวนจังหวะ"],
	"clouds": [1, 20, "clouds", "จำนวนกลุ่มควัน"],
	"summons": [0, 20, "Sporelings per cast", "สปอร์ลิงต่อครั้ง"],
	"max_alive": [0, 40, "most summoned Sporelings alive", "สปอร์ลิงที่เรียกอยู่พร้อมกันได้มากสุด"],
	"waves": [1, 20, "waves", "จำนวนระลอก"],
	"sweeps": [1, 20, "sweeps", "จำนวนรอบกวาด"],
	"lanes": [2, 20, "lanes across the room", "จำนวนแถวที่แบ่งห้อง"],
	"gaps": [1, 10, "safe gaps", "จำนวนช่องปลอดภัย"],
	"safe_tiles": [1, 8, "gold safe tiles per wave", "ช่องปลอดภัยสีทองต่อระลอก"],
	"blossoms": [0, 10, "Heart Blossoms", "จำนวนดอกหัวใจ"],
	"blossom_hits": [0.1, 100, "Heart Blossom HP in average weapon hits", "HP ดอกหัวใจ (นับเป็นจำนวนครั้งที่ตีโดนโดยเฉลี่ย)"],
	"delay": [0.05, 10, "warning before it lands (s, at least the stage wind-up)", "เวลาเตือนก่อนโดน (วินาที ไม่น้อยกว่าเวลาเตือนของช่วงนั้น)"],
	"interval": [0, 10, "time between each one (s)", "ระยะเวลาระหว่างแต่ละอัน (วินาที)"],
	"volley_interval": [0.1, 10, "time between volleys (s)", "ระยะเวลาระหว่างการยิงแต่ละชุด (วินาที)"],
	"ring_interval": [0.2, 10, "time between rings (s)", "ระยะเวลาระหว่างวง (วินาที)"],
	"wave_gap": [0, 10, "pause between waves (s)", "พักระหว่างระลอก (วินาที)"],
	"emit_time": [0.05, 10, "time to fire all orbs (s)", "เวลาที่ใช้ยิงลูกแสงทั้งหมด (วินาที)"],
	"duration": [0.1, 60, "lasts (s)", "อยู่นาน (วินาที)"],
	"cloud_time": [0.1, 60, "steam cloud lasts (s)", "ไอน้ำอยู่นาน (วินาที)"],
	"lava_time": [0.1, 60, "lava strip lasts (s)", "แนวลาวาอยู่นาน (วินาที)"],
	"pool_time": [0.1, 60, "lava pool lasts (s)", "บ่อลาวาอยู่นาน (วินาที)"],
	"obstacle_time": [0.1, 60, "pillars stay as obstacles (s)", "เสาอยู่เป็นสิ่งกีดขวางนาน (วินาที)"],
	"grow_time": [0.1, 60, "seeds grow into bushes after (s)", "เมล็ดโตเป็นพุ่มหนามหลังกี่วินาที"],
	"bush_time": [0.1, 60, "thorn bushes last (s)", "พุ่มหนามอยู่นาน (วินาที)"],
	"pull_time": [0.05, 10, "pull lasts (s)", "ดึงนาน (วินาที)"],
	"slide_time": [0.05, 10, "slide to the centre (s)", "เวลาเลื่อนไปกลางห้อง (วินาที)"],
	"life": [0.1, 30, "orbs fade after (s)", "ลูกแสงหายไปหลังกี่วินาที"],
	"tick": [0.05, 10, "damage at most once per (s)", "โดนได้ไม่เกิน 1 ครั้งต่อกี่วินาที"],
	"lava_tick": [0.05, 10, "lava damage every (s)", "ลาวาทำดาเมจทุกกี่วินาที"],
	"stun": [0, 10, "stunned after hitting a wall, pillar or pit (s)", "มึนงงหลังชนกำแพง เสา หรือหลุม (วินาที)"],
	"overheat": [0, 10, "overheats after the last charge (s)", "ร้อนเกินหลังพุ่งครั้งสุดท้าย (วินาที)"],
	"root": [0, 10, "roots the hero (s; Dash and Blink still work)", "ตรึงฮีโร่ (วินาที แดชและวาร์ปยังใช้ได้)"],
	"slow": [0, 0.95, "slows the hero (0.3 = 30% slower)", "ทำให้ฮีโร่ช้าลง (0.3 = ช้าลง 30%)"],
	"heal_pct": [0, 1, "boss heals this share of max HP (0.02 = 2%)", "บอสฟื้น HP เท่านี้ของ HP สูงสุด (0.02 = 2%)"],
	"speed": [1, 5000, "speed (px/s)", "ความเร็ว (px/วินาที)"],
	"wave_speed": [1, 5000, "fire wave speed (px/s)", "ความเร็วคลื่นไฟ (px/วินาที)"],
	"ring_speed": [1, 5000, "vine ring speed (px/s)", "ความเร็ววงเถาวัลย์ (px/วินาที)"],
	"pull_speed": [0, 2000, "pull strength (px/s)", "แรงดึง (px/วินาที)"],
	"steer": [0, 720, "turns toward the hero (degrees/s)", "เลี้ยวเข้าหาฮีโร่ (องศา/วินาที)"],
	"turn": [-720, 720, "turn speed (degrees/s)", "ความเร็วหมุน (องศา/วินาที)"],
	"ring_turn": [-360, 360, "gaps turn this much per ring (degrees)", "ช่องปลอดภัยหมุนต่อวง (องศา)"],
	"dim": [0, 1, "room darkness (0..1)", "ห้องมืดลงแค่ไหน (0 ถึง 1)"],
	"hp": [1, 1000000, "HP before mode, tier and Heart Clock multipliers", "HP ก่อนคูณโหมด เทียร์ และนาฬิกาหัวใจ"],
}

const RULE_INFO := {
	"hit_cap_pct": [0.05, 1, "No single boss hit (bosses and their hazards) deals more than this share of the hero's max HP after all multipliers (0.4 = 40%)", "บอสและสิ่งอันตรายของบอสตีครั้งเดียวไม่เกินสัดส่วนนี้ของ HP สูงสุดฮีโร่ หลังคูณทุกอย่าง (0.4 = 40%)"],
	"rules.mini_windup": [0.05, 5, "Mini Boss wind-up (s)", "มินิบอส: เวลาเตือนก่อนโจมตี (วินาที)"],
	"rules.mini_cooldown": [0.1, 30, "Mini Boss pause between skills (s)", "มินิบอส: พักระหว่างท่า (วินาที)"],
	"rules.mini_enrage_at": [0, 1, "Mini Boss enrages below this HP (0.5 = 50%)", "มินิบอสคลั่งเมื่อ HP ต่ำกว่า (0.5 = 50%)"],
	"rules.mini_enrage_cooldown_mult": [0.05, 2, "Mini Boss enraged: pause x this (0.75 = 25% shorter)", "มินิบอสคลั่ง: เวลาพักคูณเท่านี้ (0.75 = สั้นลง 25%)"],
	"rules.mini_enrage_skill3_weight": [1, 10, "Mini Boss enraged: skill 3 pick weight x this", "มินิบอสคลั่ง: โอกาสเลือกท่าที่ 3 คูณเท่านี้"],
	"rules.p1_windup": [0.05, 5, "Final Boss phase 1 wind-up (s)", "บอสใหญ่ช่วง 1: เวลาเตือน (วินาที)"],
	"rules.p1_cooldown": [0.1, 30, "Final Boss phase 1 pause between skills (s)", "บอสใหญ่ช่วง 1: พักระหว่างท่า (วินาที)"],
	"rules.p2_at": [0, 1, "Final Boss phase 2 starts below this HP (0.6 = 60%)", "บอสใหญ่ช่วง 2 เริ่มเมื่อ HP ต่ำกว่า (0.6 = 60%)"],
	"rules.p3_at": [0, 1, "Final Boss phase 3 (Ultimate) starts below this HP (0.3 = 30%)", "บอสใหญ่ช่วง 3 (ท่าไม้ตาย) เริ่มเมื่อ HP ต่ำกว่า (0.3 = 30%)"],
	"rules.p2_windup": [0.05, 5, "Final Boss phases 2 and 3 wind-up (s)", "บอสใหญ่ช่วง 2 และ 3: เวลาเตือน (วินาที)"],
	"rules.p2_cooldown": [0.1, 30, "Final Boss phases 2 and 3 pause between skills (s)", "บอสใหญ่ช่วง 2 และ 3: พักระหว่างท่า (วินาที)"],
	"rules.p2_damage_mult": [0.1, 10, "Final Boss phases 2 and 3: skill damage x this", "บอสใหญ่ช่วง 2 และ 3: ดาเมจท่าคูณเท่านี้"],
	"rules.p2_area_mult": [0.1, 10, "Final Boss phases 2 and 3: skill area x this", "บอสใหญ่ช่วง 2 และ 3: ขนาดพื้นที่ท่าคูณเท่านี้"],
	"rules.ult_windup": [0.05, 10, "Ultimate wind-up per wave (s)", "ท่าไม้ตาย: เวลาเตือนต่อระลอก (วินาที)"],
	"rules.ult_repeat": [1, 300, "Ultimate repeats every (s)", "ท่าไม้ตายใช้ซ้ำทุกกี่วินาที"],
	"rules.hardcore_ult_repeat": [1, 300, "Hardcore: Ultimate repeats every (s)", "ฮาร์ดคอร์: ท่าไม้ตายใช้ซ้ำทุกกี่วินาที"],
	"rules.hardcore_windup_mult": [0.1, 2, "Hardcore: wind-up x this (0.9 = 10% shorter)", "ฮาร์ดคอร์: เวลาเตือนคูณเท่านี้ (0.9 = สั้นลง 10%)"],
	"rules.tier_windup_step": [0, 1, "Endless: wind-up shorter per tier (0.08 = 8%)", "โหมดไม่สิ้นสุด: เวลาเตือนสั้นลงต่อเทียร์ (0.08 = 8%)"],
	"rules.tier_area_step": [0, 1, "Endless: skill area larger per tier (0.05 = 5%)", "โหมดไม่สิ้นสุด: พื้นที่ท่าใหญ่ขึ้นต่อเทียร์ (0.05 = 5%)"],
	"rules.tier_area_max": [0, 5, "Endless: most extra area (0.3 = +30%)", "โหมดไม่สิ้นสุด: พื้นที่เพิ่มได้มากสุด (0.3 = +30%)"],
	"rules.tier_count_step": [0, 10, "Endless: extra projectiles per tier", "โหมดไม่สิ้นสุด: กระสุนเพิ่มต่อเทียร์"],
	"rules.tier_count_max": [0, 20, "Endless: most extra projectiles", "โหมดไม่สิ้นสุด: กระสุนเพิ่มได้มากสุด"],
	"rules.range_weight": [1, 10, "Skills in range of the hero: pick weight x this", "ท่าที่อยู่ในระยะของฮีโร่: โอกาสเลือกคูณเท่านี้"],
	"rules.first_skill_delay": [0, 10, "First skill after the boss appears (s)", "ท่าแรกหลังบอสปรากฏ (วินาที)"],
	"rules.stop_distance": [0, 500, "Boss stops walking this close to the hero (px)", "บอสหยุดเดินเมื่อใกล้ฮีโร่เท่านี้ (px)"],
	"rules.phase_shake_px": [0, 50, "Phase change: screen shake strength (px)", "เปลี่ยนช่วง: จอสั่นแรงแค่ไหน (px)"],
	"rules.phase_shake_time": [0, 3, "Phase change: screen shake time (s)", "เปลี่ยนช่วง: จอสั่นนานกี่วินาที"],
	"rules.skill_names": [0, 1, "Show the skill name above the boss on each cast (1 = on, 0 = off)", "แสดงชื่อท่าเหนือหัวบอสทุกครั้งที่ใช้ (1 = เปิด 0 = ปิด)"],
	"rules.skill_name_time": [0.2, 5, "Skill name: seconds on screen", "ชื่อท่า: แสดงกี่วินาที"],
	"rules.fight_log": [0, 1, "Boss fight log file + Settings > Copy boss log (1 = on for alpha builds, 0 = off for testers)", "บันทึกการต่อสู้กับบอสลงไฟล์ + ปุ่มคัดลอกในตั้งค่า (1 = เปิดสำหรับรุ่นอัลฟ่า 0 = ปิดสำหรับผู้ทดสอบ)"],
}

const BOSS_EN := {"stone_guardian": "Ancient Guardian", "temple_colossus": "Temple Colossus", "arcane_bishop": "Aether Bishop", "astral_nexus": "Astral Nexus", "steam_juggernaut": "Steam Juggernaut", "forge_lord": "Molten Forge Lord", "grove_warden": "Grove Warden", "elder_treant": "Elder Treant"}
const BOSS_TH := {"stone_guardian": "ผู้พิทักษ์โบราณ", "temple_colossus": "ยักษ์ศิลาแห่งวิหาร", "arcane_bishop": "บิชอปอีเธอร์", "astral_nexus": "แกนดารา", "steam_juggernaut": "จักรกลไอน้ำยักษ์", "forge_lord": "เจ้าแห่งเตาหลอมลาวา", "grove_warden": "ผู้พิทักษ์พงไพร", "elder_treant": "พฤกษาบรรพกาล"}
const SKILL_NAMES := {
	"rune_cleave": ["Rune Cleave", "ฟันรูน"], "shield_charge": ["Shield Charge", "พุ่งโล่"], "rune_circles": ["Rune Circles", "วงรูน"],
	"hammer_slam": ["Hammer Slam", "ทุบค้อน"], "falling_pillars": ["Falling Pillars", "เสาถล่ม"], "shockwave_rings": ["Shockwave Rings", "วงคลื่นกระแทก"], "earthsplitter": ["Earthsplitter", "แยกพสุธา"], "cathedral_collapse": ["Cathedral Collapse", "วิหารถล่ม"],
	"arcane_bolts": ["Arcane Bolts", "ลูกแสงอาคม"], "blink_nova": ["Blink Nova", "วาร์ประเบิดแสง"], "prayer_beams": ["Prayer Beams", "ลำแสงสวดมนต์"],
	"star_spiral": ["Star Spiral", "เกลียวดารา"], "gravity_well": ["Gravity Well", "หลุมแรงโน้มถ่วง"], "meteor_fall": ["Meteor Fall", "อุกกาบาตตก"], "mirror_images": ["Mirror Images", "ร่างเงาสะท้อน"], "collapsing_starfield": ["Collapsing Starfield", "ทุ่งดาวล่มสลาย"],
	"piston_punch": ["Piston Punch", "หมัดลูกสูบ"], "steam_vents": ["Steam Vents", "ช่องไอน้ำ"], "overheat_rush": ["Overheat Rush", "พุ่งร้อนเกิน"],
	"molten_swipe": ["Molten Swipe", "กวาดลาวา"], "slag_mortar": ["Slag Mortar", "ปืนครกตะกรัน"], "chain_hook": ["Chain Hook", "ตะขอโซ่"], "furnace_pulse": ["Furnace Pulse", "จังหวะเตาหลอม"], "forge_eruption": ["Forge Eruption", "เตาหลอมปะทุ"],
	"thorn_lance": ["Thorn Lance", "หอกหนาม"], "root_snare": ["Root Snare", "บ่วงราก"], "spore_grove": ["Spore Grove", "ดงสปอร์"],
	"root_wave": ["Root Wave", "คลื่นราก"], "seed_volley": ["Seed Volley", "ห่าเมล็ด"], "call_saplings": ["Call the Saplings", "เรียกต้นอ่อน"], "branch_sweep": ["Branch Sweep", "กวาดกิ่ง"], "heart_of_the_forest": ["Heart of the Forest", "หัวใจแห่งพงไพร"],
}

## key (without the "boss." prefix) -> value. Missing keys fall back to DEFAULTS.
@export var values: Dictionary = {}


func _init() -> void:
	if values.is_empty():
		values = DEFAULTS.duplicate()


## Keys a kit asked for that do not exist (tests/v083_boss_skills_test.gd: must stay empty).
static var missing_keys: Array[String] = []


func value(key: String) -> float:
	if values.has(key):
		return float(values[key])
	if not DEFAULTS.has(key) and key not in missing_keys:
		missing_keys.append(key)
	return float(DEFAULTS.get(key, 0.0))


static func skills_for(boss_id: String) -> Array:
	return SKILLS.get(boss_id, [])


static func ultimate_for(boss_id: String) -> String:
	return String(ULTIMATES.get(boss_id, ""))


static func is_final(boss_id: String) -> bool:
	return boss_id in FINAL_BOSSES


## [min, max, en, th] for a key (without the "boss." prefix).
static func info(key: String) -> Array:
	if RULE_INFO.has(key):
		return RULE_INFO[key]
	var parts := key.split(".")
	var boss_id := parts[0]
	var value_name := parts[parts.size() - 1]
	var base: Array = VALUE_INFO.get(value_name, [0, 100000, "value", "ค่า"])
	var boss_en := String(BOSS_EN.get(boss_id, boss_id.replace("_", " ").capitalize()))
	var boss_th := String(BOSS_TH.get(boss_id, boss_id))
	if parts.size() == 2:
		return [base[0], base[1], "%s %s" % [boss_en, base[2]], "%s: %s" % [boss_th, base[3]]]
	var skill: Array = SKILL_NAMES.get(parts[1], [parts[1], parts[1]])
	return [base[0], base[1], "%s %s: %s" % [boss_en, skill[0], base[2]], "%s ท่า%s: %s" % [boss_th, skill[1], base[3]]]
