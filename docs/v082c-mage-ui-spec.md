# v0.8.2c Spec: Astral Blinker + Hero Select and Results Skin

Owner approved 2026-11-27 (phase A).
- Build on the committed 0.8.2-alpha.2.
- Output **0.8.2-alpha.3 (versionCode 29)**.
- Every number goes into `config/tuning.csv` under `hero.astral.*` and `ui.*`.

**Art (all owner approved, in the project root; add each to .gitignore):**
- `Dungeon10_AstralBlinker_Frames_FINAL.zip`: 144 frames, 512×288, feet y=254, the same standard as the Vine Warden
- `Dungeon10_AstralBlinker_VFX_FINAL.zip`: `vfx/astral/*`
- `Dungeon10_Batch10_HeroSelect_FINAL.zip`: `ui_skin/hero_select/*`
- `Dungeon10_Batch11_Results_FINAL.zip`: `ui_skin/results/*`

## A. New hero: Astral Blinker

**Identity**
- A young star-mage, the last survivor of the Arcane kingdom's observatory.
- EN "Astral Blinker", TH "นักเวทดวงดาว". Add a one-line localized description for hero select.

**Unlock:** 800 coins in the Training Hall Heroes tab, like the Vine Warden.

**Starting weapon:** Staff (the existing weapon).
- While the Astral Blinker holds a Staff, its projectile uses `star_bolt` (4-frame loop) and its hit uses `star_bolt_impact`.
- Other heroes' staffs look unchanged.

**Base stats** (proposal, tuning keys)
- HP 85 (a little frailer than the Warrior)
- Speed: the same as the Warrior
- Dash cooldown: the same as the Warrior

**Dash = Blink (signature)**
1. Uses the normal dash input and cooldown, and today's dash distance (including the ×1.35 from 0.8.2b).
2. **Teleport:** the hero vanishes at the start point and reappears at the end point. In between, the path passes through enemies and over pits.
3. **Walls still stop it,** and the 0.8.2b wall slide applies.
4. **Landing:** if the end point is in a pit, a wall or an obstacle, use the nearest valid floor cell back along the path. Never land in a pit.
5. **Timing:**

| Step | When | What happens |
|---|---|---|
| Vanish | 0.10 s | dash frames 00–01 + `blink_vanish` at the start |
| Gone | 0.06 s | hidden and invulnerable; `blink_trail_glow` stretched between the two points |
| Appear | 0.12 s | dash frame 03 + `blink_reappear` at the end |

   I-frames last for the whole blink plus today's dash i-frame tail.
6. Enemies lose their attack target during "gone". Their telegraphs that already started still land where they were aimed.

**Trait: Astral Charge**
- After each blink, the **next attack deals +30% damage** (`hero.astral.charge_bonus = 0.30`).
- For an area weapon, the next attack instance counts.
- The charge expires after 3 s if unused, and does not stack.
- **Feedback:**
  - the floating crystal glows brighter (code tint or particles)
  - a small star icon next to the level badge on the HUD while charged
  - a bright `star_bolt_impact` on the charged hit

**Animations:** idle 4, walk 8, attack 8 (projectile released on frame 04), dash 4 (as above), hurt 4, death 8. Four directions, at the same runtime scale as the other 512×288 heroes.

## B. Hero select (Batch 10)

- **4 hero cards in a row:** Warrior, Archer, Vine Warden, Astral Blinker. Each card shows:
  - `hero_card` (9-slice, margins 56)
  - the portrait (`portrait_<id>`, 512×512 drawn at card scale)
  - name
  - the three stats, using `stat_hp` / `stat_atk` / `stat_spd` with the hero's real values
  - the trait, one line
- **Selected:** `hero_card_selected_glow` plus the existing pick animation.
- **Locked:** `hero_lock_overlay` plus the coin price. Tapping a locked hero explains how to unlock it (Training Hall).
- Through the UI skin system, with a code-drawn fallback.
- Fits 960×540 in EN and TH with no scrolling. If 4 cards do not fit with readable text, use a selected-hero detail panel plus 4 smaller portrait tiles, and report the choice.

## C. Results screen (Batch 11)

- **Backdrop:** `results_victory_bg` on a win, `results_defeat_bg` on a loss, full screen and opaque.
- **Header:** `results_title_victory` / `results_title_defeat` with the localized title.
- **Panel:** `modal_panel`.
  - Stat lines on `stat_row`: time, rooms, kills, run grade, per-room grades, gold/coins.
  - The final weapons on `weapon_tile` with rarity gems.
- **Record:** "NEW RECORD!" on `record_stamp`, rotated −8°, stamped in with the existing animation (a fade only with Reduce motion).
- Keep the existing buttons and their behaviour.
- EN and TH, no overlap at 960×540.

## D. Tests

- **The hero exists and unlocks:**
  - price 800
  - locked and unlocked states persist in the save
  - selecting it starts a run with a Staff
- **Blink:**
  - passes through enemies and over pits
  - stops at walls, with the wall slide
  - never lands in a pit, a wall or an obstacle (500 random blinks in seeded rooms)
  - invulnerable during the blink
  - enemy contact does not hurt mid-blink
- **Astral Charge:**
  - +30% on the next hit only
  - expires after 3 s
  - does not stack
  - the HUD icon shows and hides
- **The star_bolt visuals** apply only to this hero's staff.
- **Hero select:**
  - 4 cards
  - locked overlay and price
  - EN/TH text fit
  - the skin fallback
- **Results:**
  - the victory and defeat backdrops are chosen correctly
  - record stamp shown only on a new record
  - EN/TH fit
- All existing suites pass.

## E. Build

- **Review images in EN and TH:**
  - hero select (all unlocked, and with the Astral Blinker locked)
  - the Astral Blinker idle/walk in all 4 directions in a room
  - a blink sequence over a pit (vanish / trail / appear)
  - the charged hit
  - results victory with a record
  - results defeat
- Export **0.8.2-alpha.3 (versionCode 29)**, commit locally after owner approval, report and stop. No push.
