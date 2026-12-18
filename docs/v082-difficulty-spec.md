# v0.8.2 Spec: Difficulty Overhaul

Owner approved 2026-11-24. Build on 0.8.1-alpha.1. Output **0.8.2-alpha.1**. Applies to **all modes** (Normal, Hardcore, Endless).

**Phase renumbering (owner choice A):**

| Version | Phase |
|---|---|
| 0.8.2 | Difficulty Overhaul (this spec) |
| 0.8.3 | Boss Skills (`docs/v082-boss-skills-spec.md`; keep the file name, its version label becomes 0.8.3) |
| 0.8.4 | Living Dungeons (`docs/v083-map-spec.md` → 0.8.4) |
| 0.8.5 | UI Art Polish |
| 0.8.6 | Tuning + APK size |
| 0.9 | Online |

Every number below is a **default** and goes into `config/tuning.csv`, under the group named in each section.

## 0. Audit first (report before coding)

List the following. Then present the plan.
- Enemy types, their behaviours and frame specs.
- Enemies per room and the alive cap, per room type and per mode.
- Every healing source: Rest room, meta upgrades, cards, regen weapons, fusions, pickups.
- Every weapon/item drop source and its rate.
- Current enemy navigation cost with 12 enemies.

## 1. Heart Clock (`clock.*`)

- The run clock drives a **heart stage**. Stage = floor(run_time / 60 s), starting at 0.
- **Per stage**, enemies get **HP +8%**, **damage +6%** and **spawn rate +5%**. Stages add up linearly.
- **Heart Frenzy** starts at 10:00. From then on, add one extra stage every 30 s, with no cap.
- The clock pauses during card screens, menus, the world freeze and room transitions.
- **HUD**
  - A heart icon pulses at a speed tied to the stage.
  - A short pulse plays on each stage change.
  - During Frenzy: a faint red edge vignette plus a heartbeat SFX loop. Reduce motion turns off the pulse scale but keeps the colour.
- **Endless:** the clock and the existing tier scaling both apply and multiply together. Flag any tier where the bot's win chance drops to 0.
- Bosses: they get the clock's HP and damage scaling. The bonus spawn rate does not apply to them.

## 2. Enemy count ×4 (`spawn.*`)

- `spawn.count_mult = 4` (min 1, max 5). It multiplies the **existing** enemy count per room for every type. There are no new fodder types (owner choice a).
- The alive cap goes from today's cap to **40** (`spawn.alive_cap`). The Endless "+1 cap per tier" now counts from 40, up to a maximum of 50.
- **Hardcore** uses the same ×4 on top of its existing multipliers (owner: "try ×4 first"). Retune later from bot data.
- **EXP and gold per enemy** are divided by `spawn.reward_div = 4`, so a room gives about the same total as before (±10%).
- **Item drops never scale with the enemy count.**

**Performance work (required)**
- Replace per-enemy A* with **one flow field** on the 25×14 grid. Rebuild it from the player's cell every 0.25 s or when the player changes cell. Enemies read the direction of their cell.
- Object pooling for enemies, projectiles, VFX and damage numbers.
- Enemy–enemy: soft separation, not a full physics collision.
- Damage numbers: at most 20 on screen; merge the rest.
- **Target:** 60 fps on the desktop with 40 enemies alive, 10 lights and particles, measured and logged. Add the case to the phone-check list for the Redmi Note 13.

## 3. Smarter enemies (`ai.*`)

**Attack tokens**
- At most **6** enemies may attack (start a wind-up or fire) at the same time (`ai.attack_tokens`).
- The others circle or hold at 1.5–3 tiles from the player.
- Tokens are returned when the attack ends or the enemy dies.
- **Every ranged or special attack has a telegraph of at least 0.35 s.** Contact damage stays as now.

**4 new archetypes.** Code-drawn or tinted placeholders first; art from Batch E1. Each one appears in every theme with a theme tint.

| Archetype | Behaviour | Counter |
|---|---|---|
| **Kiter** (ranged) | Keeps 150–220 px away and backs off if the player comes close. Fires 1 aimed bolt (telegraph line 0.45 s). | Close the gap, dash |
| **Flanker** | Circles to the player's side or back (90–150° off the player's facing), then lunges (telegraph 0.4 s). Usually comes in pairs. | Keep moving, watch the sides |
| **Shield bearer** | Slow. Blocks 100% of damage from a 120° front arc and turns toward the player at a limited speed. | Hit it from the side or back, or dash past it. The Mage's blink is ideal |
| **Trapper** | Keeps away and places a slow trap (r 40, 3 s arming telegraph, slows 40% for 2 s, max 3 per trapper) on the player's predicted path. | Kill it first, read the floor |

**Spawn mix**
- New archetypes make up **25%** of a combat room's enemies from room 3, and **40%** from room 7.
- Elite rooms always include at least 2 different archetypes.

## 4. Limited healing (`heal.*`)

- No healing from kills and no heart drops.
- **Rest room** healing stays as now.
- **Flasks:** 2 per run (`heal.flask_count`).
  - Each heals 35% of max HP.
  - HUD button next to DASH, showing the flasks left.
  - Rest room: +1 flask (max 2). The shop sells a flask for 60 gold, max 1 per shop.
- **Regen weapons, cards and fusions: unchanged** (owner choice).
- **Map spec change (v0.8.4):** destructibles drop gold only, with no heal. The Root healing mushroom stays.

## 5. Scarcer items (`loot.*`)

- **Normal combat rooms drop no weapons/items**; they give gold and EXP only.
- Items come from these sources only: Elite rooms, Treasure rooms, bosses, the Shop and grade rewards (section 6).
- Every item reward is **pick 1 of 3** (when the inventory is full, the existing replace flow applies).
- Shop prices **+50%** (`loot.shop_price_mult = 1.5`).
- Rarity weights stay as they are; Hardcore keeps its rarity shift.

## 6. Room grades and skill rewards (`grade.*`)

- Every combat room and boss room is graded **S / A / B / C / D**.
- Score is 100, minus 10 per hit taken, minus 1 per 1% of max HP lost, plus up to +20 for speed (a full +20 under the room's par time, down to 0 at 2× par).
  - Par time per room type is a tuning value.
  - S ≥ 95, A ≥ 80, B ≥ 60, C ≥ 40, else D.

| Grade | Reward |
|---|---|
| S | Weapon/item pick 1 of 3 |
| A | Room gold ×2 |
| B–D | Normal |

- **Boss killed with no hits taken:** an extra pick 1 of 3 with rarity **Epic or higher**. These are new items; existing items are never upgraded.
- **Display:**
  - The grade stamps in after the ROOM CLEAR banner. The letter is drawn by the font on a badge frame.
  - The results screen shows each room's grade plus a run grade (the average).
- Save the best run grade per mode in local records. Leaderboard in v0.9.

## 7. Tests

- **Clock:**
  - stage math
  - pauses (cards, freeze, transitions)
  - Frenzy every 30 s
  - Endless stacking
- **Spawns:**
  - count ×4 per room
  - alive cap 40 respected
  - room EXP and gold within ±10% of 0.8.1
  - item drops unchanged by the enemy count
- **Flow field:** every reachable cell points toward the player; it updates after the player moves; enemies never get stuck in 500 seeded rooms.
- **AI:**
  - never more than 6 tokens in use
  - every ranged or special attack has a telegraph of at least 0.35 s
  - shield blocks the front arc and takes damage from the back
  - traps cap at 3 per trapper
- **Healing:** no kill heal; flask count, refill and cap; regen unchanged.
- **Loot:** normal rooms give no items; pick 1 of 3; shop ×1.5.
- **Grades:** score math with boundary cases; S and no-hit boss rewards.
- **Performance:** a log of desktop fps with 40 enemies.
- **Balance bot (report, do not tune yet):**
  - Normal, Hardcore and Endless win rate
  - median run time
  - average grade
  - Targets for later tuning: Normal win 50–70%, run 5–8 min.

## 8. Build and review

- Export 0.8.2-alpha.1 (versionCode 26).
- Review images:
  - a 40-enemy room
  - each archetype with its telegraph
  - the Heart HUD in stages 0 / 5 / Frenzy
  - the flask button
  - a grade stamp
  - the results screen with grades
  - all in EN and TH
