# v0.8.1 Spec: Game Feel, Animation and Tuning Config

Owner approved 2026-11-24. Build on committed v0.8.0-alpha.1. Output: **0.8.1-alpha.1** (versionCode 25). No new gameplay systems. Every timing and size below is a **tuning** value in the config from section D.

## A. Big moments

**1. Level-up during combat**
- At the moment the hero levels up:
  - **freeze the world** for 1.2 s: enemies, projectiles, spawns, timers and the run clock all stop; input is ignored
  - the hero glows
  - play the level-up VFX (Batch 7 `vfx/level_up`) around the hero
  - "LEVEL UP!" pops in (scale 0 → 1.15 → 1) above the hero, with a short chime
- Then the game resumes. Cards are still chosen after the room is cleared, as now.
- If several levels come in the same moment, play one freeze and show "LEVEL UP ×N".
- Do not freeze again within 2 s of the last freeze. Queue the badge count instead.

**2. Room clear**
- When the last enemy dies:
  1. Slow motion to 30% speed for 0.5 s.
  2. Play `vfx/room_clear_wave` (Batch 7), centred on the last kill and expanding across the room.
  3. Leftover projectiles and hazards dissolve.
  4. The "ROOM CLEAR" banner (Batch 7 art) slides in and holds for 1.5 s.
  5. Then the existing post-clear sequence starts (level-ups → reward → path cards).
- Boss kill: same, with a longer slow motion (1.0 s) and a stronger screen shake.

**3. EXP curve**
- Each level needs **25% more EXP than the level before** (rounded): `need(L+1) = round(need(L) × 1.25)`.
- Keep the current Lv1→2 requirement as the base.
- The growth rate and the base are config values.

## B. Animation everywhere (code tweens, no art needed)

Use one shared animation helper so every screen feels the same.

| Where | Animation |
|---|---|
| Card screens (path, level-up, upgrade, reward, rest, event) | Cards slide up and fade in one after another (0.06 s stagger). On pick: the chosen card scales to 1.1 and glows; the others fade and drop; then the screen closes. |
| Panels and modals | Open: scale 0.92 → 1 and fade in (0.2 s). Close: the reverse (0.15 s). |
| Hall tabs and mode select | The content slides sideways when switching. |
| Buttons | Press scales to 0.95; release returns with a small overshoot. |
| Gold and coins | Numbers count up. A "+N" floats up from where it was earned. |
| HP bar | The damage part drains with a short trailing bar. Heals fill up green. |
| EXP bar | Fills smoothly; flashes at level up. |
| Room change | Fade to black (0.25 s), new room, fade in. The room number pops in. |
| Item pickup | The item icon flies to the WEAPONS button, which pulses. |
| Boss intro banner | Slides in from the top. |
| Results screen | Stats appear line by line; NEW RECORD! stamps in. |

**Settings: "Reduce motion" toggle**
- When on: no slides, scale bounces, slow motion, screen shake or flying icons. Only short fades remain.
- The world freeze still happens, but shorter (0.4 s).
- The tap lock after a screen opens stays.

## C. Batch 7 art (from GPT Work)

- `vfx/level_up` (256×256, 8 frames)
- `vfx/room_clear_wave` (256×256, 8 frames, ring that expands; scaled up in code)
- `ui/banner_room_clear.png` and `ui/banner_level_up.png` (480×96, transparent)
- `ui/banner_boss_defeated.png` (480×96, transparent)

The banners have no text. The game draws the localized text on top.

## D. Tuning config (owner edits, then re-exports)

**The file**
- One file: `config/tuning.csv`, easy to edit in Excel.
- Columns: `key,value,min,max,description_th,description_en`.
- Values are numbers. Keys use dotted names (`weapon.sword.damage`, `card.sword.2.value`, `fx.hit.shake_px`).
- At startup the game loads the CSV and **overrides** the matching data values. The `.tres` files stay as the defaults.
- Thai descriptions say in plain words what the number does and its unit (%, seconds, px).

**What the CSV must cover**

| Group | Values |
|---|---|
| Weapons | base damage, attacks/s and range for sword, bow, staff and whip, plus every fusion weapon's damage, rate, range and extras |
| Upgrade cards | the value of all 16 weapon cards; the effect and max picks of every level-up passive |
| Rarity | damage multipliers; drop weights for normal, elite and Hardcore |
| Enemies | HP, damage and speed multipliers per enemy type; boss HP and damage; enemies per room and spawn speed |
| Modes | every Hardcore multiplier; Endless per-tier multipliers, enemy cap and boss interval |
| Economy | gold and coins per room type; shop prices; stash sell prices; meta upgrade prices and effects |
| Hero | base HP, speed, dash cooldown; hero traits |
| EXP | base and growth (1.25) |
| Effects | hit shake px/time, white flash time, vignette strength, level-up freeze time, room-clear slow motion and banner time, card stagger and animation times, tap-lock time |

**Validation**
- A wrong value (not a number, outside min/max, unknown key) never crashes the game.
- It logs a warning, uses the default, and fails a dedicated test, so mistakes show up before export.

**Documentation**
- Add `docs/tuning-guide.md` in Thai: how to open the CSV in Excel, save it as CSV UTF-8, re-export, and the 10 most useful keys.

## E. Tests

Cover:
- Freeze stops enemies, projectiles and the clock, and resumes.
- The 2 s freeze cooldown.
- Room-clear order and slow-motion timing.
- The EXP curve (Lv5, Lv10 values).
- CSV load, override, bad values falling back to defaults, an unknown key being flagged, and every override key existing.
- Reduce motion.
- Animations do not change any game result (simulated runs with animations on and off give the same outcome for the same seed).

## F. Build

- Export 0.8.1-alpha.1.
- Render a short review sequence: a level-up freeze, the room-clear sequence, and the card stagger, as frames.
