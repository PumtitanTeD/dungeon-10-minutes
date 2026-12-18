# v0.8.3 Spec: Boss Skills (draft for owner review)

Version label updated 2026-11-24 (owner phase renumbering, `docs/v082-difficulty-spec.md`): this phase is now **0.8.3**. The file name stays `v082-boss-skills-spec.md`.

Owner request 2026-11-24:
- Every **Mini Boss has 3 skills**.
- Every **Final Boss has 4 skills plus 1 Ultimate (5)**.
- Severity, range and difficulty must **truly** rise: from Mini to Final, from phase to phase, and with Endless tiers and Hardcore.

**Current code (checked):** all 8 bosses share the same 2 attacks (a charge and a close slam) with one HP-50% phase. This spec replaces that with per-boss skill kits. Boss art and animations stay as they are; skills use the existing `attack` / `dash` animations plus new VFX (art from GPT Work, with code-drawn placeholders first).

## 1. Shared rules

**Telegraph language** (code-drawn, every skill)
- A **red ground shape** (circle, cone, line, ring, rectangle) fills from transparent to solid during the wind-up. When it is full, the hit lands.
- **Gold-outlined tiles** = guaranteed safe zones (used by Ultimates).
- Every skill is dodgeable by moving or by Dash; the dash i-frames work as now.
- No skill deals damage without a telegraph.

**Escalation**

| | Wind-up (telegraph) | Hit damage (player base HP 100) | Area | Cooldown between skills |
|---|---|---|---|---|
| Mini Boss | 0.65 s | 10–16 | radius 50–120 px | 2.2 s |
| Final Boss phase 1 | 0.55 s | 14–22 | 60–170 px | 1.9 s |
| Final Boss phase 2 | 0.45 s | ×1.15 | ×1.15 | 1.5 s |
| Final Ultimate | 1.2 s per wave | 34–42 | most of the room, with safe zones | — |

- **Mini Boss:** at 50% HP its cooldowns drop by 25% and skill 3 becomes more frequent.
- **Final Boss phases:**
  - P1 (100–60%): skills 1–2.
  - P2 (60–30%): adds skills 3–4 and uses the faster values.
  - P3 (below 30%): **Ultimate cast immediately once**, then every 18 s. All skills keep the P2 values.
  - The boss is **not invulnerable** during the Ultimate.
- **Endless tiers** (on top of the existing HP/damage tier multipliers): per tier, wind-up −8% (minimum 0.3 s), projectile counts +1 where a skill fires several, areas +5% (maximum +30%).
- **Hardcore:** wind-up −10% and the Ultimate repeats every 14 s.
- The **contact damage** of the boss body stays as now.
- **All numbers** (damage, radius, wind-up, counts, cooldowns, thresholds) go into `config/tuning.csv` under `boss.<id>.<skill>.<value>`.

**Skill selection:** the boss picks a random usable skill and does not repeat the last skill twice in a row. Skills whose range fits the player's distance get double weight.

## 2. Skill kits

### Stonebound

**Mini: Ancient Guardian** (`stone_guardian`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Rune Cleave | 110° cone, radius 110, in front | 14 |
| 2 | Shield Charge | line 220 px; **stunned 0.9 s if it hits a wall or pillar** (punish window) | 16 |
| 3 | Rune Circles | 3 circles (r 55): one under the player, two near; they erupt after 0.9 s | 12 each |

**Final: Temple Colossus** (`temple_colossus`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Hammer Slam | circle r 120 around the boss; cracks the floor for visual effect | 20 |
| 2 | Falling Pillars | 5 circles (r 50) around the player, land after 1.0 s; the pillars **stay 4 s as obstacles** (block movement and enemy shots) | 18 |
| 3 | Shockwave Rings | 3 rings expanding from the boss, 0.5 s apart; Dash through them | 16 |
| 4 | Earthsplitter | a line of stone spikes travelling along the ground toward the player | 18 |
| U | **Cathedral Collapse** | the room splits into a 3×3 grid; all tiles except 2 gold safe tiles get a falling-ceiling telegraph; 3 waves, and the safe tiles move each wave | 40 |

### Arcane Echo

**Mini: Aether Bishop** (`arcane_bishop`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Arcane Bolts | a fan of 3 slow orbs that steer slightly toward the player | 10 each |
| 2 | Blink Nova | marks a spot behind the player, teleports there, then a nova r 80 | 12 |
| 3 | Prayer Beams | 4 beams in a cross rotating slowly around the boss for 3 s | 14 per touch (0.5 s ticks) |

**Final: Astral Nexus** (`astral_nexus`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Star Spiral | 24 orbs in a 2-arm spiral | 10 each |
| 2 | Gravity Well | circle r 140 pulls the player to its centre for 2.5 s; the centre (r 60) then explodes | 22 |
| 3 | Meteor Fall | 3 big circles (r 90), one after another, aimed where the player is | 22 |
| 4 | Mirror Images | 2 clones appear and fire bolts; one hit kills a clone | 10 per bolt |
| U | **Collapsing Starfield** | the room dims; lasers sweep the room in lines with 1–2 gaps (horizontal, then vertical, then diagonal); 3 sweeps | 38 |

### Forged Remnants

**Mini: Steam Juggernaut** (`steam_juggernaut`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Piston Punch | line 140 × 50 px | 16 |
| 2 | Steam Vents | 4 vents burst in sequence (r 45), each leaving a steam cloud for 2 s that slows the player 30% | 12 |
| 3 | Overheat Rush | 3 charges in a row, re-aiming between them; then **overheats 1.5 s** (punish) | 15 each |

**Final: Molten Forge Lord** (`forge_lord`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Molten Swipe | 140° cone r 130; leaves a lava strip for 3 s | 20 (+6/s on lava) |
| 2 | Slag Mortar | 4 slag balls landing where the player was (r 55); each leaves a lava pool for 4 s | 18 |
| 3 | Chain Hook | a line toward the player; if hit, the player is pulled to the boss and a slam follows (circle r 90) | 14 + 18 |
| 4 | Furnace Pulse | alternating danger: inner circle (r 100), then outer ring (100–200), then inner again | 20 |
| U | **Forge Eruption** | the boss moves to the centre; lava creeps in from the room edges (a safe circle shrinks to r 140 over 6 s) while fire waves with 2 gaps spread from the boss | 42 |

### Rootbound

**Mini: Grove Warden** (`grove_warden`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Thorn Lance | line thrust 160 px | 15 |
| 2 | Root Snare | circle r 50 under the player, erupts after 0.8 s; a hit **roots the player 1 s** | 10 |
| 3 | Spore Grove | 3 spore clouds (r 60, 4 s) that slow 40% and deal 5/s; **the boss heals 2%/s while standing in one**, so lure it out | 5/s |

**Final: Elder Treant** (`elder_treant`)

| # | Skill | Telegraph and effect | Dmg |
|---|---|---|---|
| 1 | Root Wave | a wave of roots erupting along a line across the room toward the player | 18 |
| 2 | Seed Volley | 8 seeds land around the room; after 2 s they grow into thorn bushes (obstacles, 8 contact dmg) unless destroyed (1 hit each) | 8 |
| 3 | Call the Saplings | summons 3 Sporelings (the existing enemy); at most 6 alive | — |
| 4 | Branch Sweep | 270° sweep r 170 with **one 90° safe gap** shown in the telegraph | 22 |
| U | **Heart of the Forest** | the boss roots in place; vine rings pulse outward with rotating gaps for 6 s; 3 Heart Blossoms spawn in the room. If they are **not destroyed within 6 s, the boss heals 15%** | 36 |

## 3. Boss intro

The existing boss banner stays. On P2 and P3 transitions, show the localized phase line:
- P2: "The Heart beats faster…"
- P3: the Ultimate name.
- Screen shake on each transition.

## 4. Art (separate GPT Work batches; code-drawn placeholders first)

One VFX set per skill (about 20 sets): impact, projectile, area or decal as each skill needs, at the same pixel style and sizes as the existing m59 effects. A brief is written after the owner approves this design.

## 5. Tests

- Each boss has the right number of skills (3 or 4+U).
- Every damaging skill has a telegraph of at least its minimum wind-up.
- Phase thresholds and Ultimate timing.
- Safe zones exist in every Ultimate wave (a simulated player standing in a safe tile takes no damage).
- Pull, root and slow are cleared after their duration.
- Endless and Hardcore scaling is applied.
- Every skill value is in the tuning CSV.
- The bot from the balance-audit tool survives each Mini Boss at least 60% of the time at full HP.
