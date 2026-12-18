# v0.8.2b Spec: Player Feedback Pass

Owner approved 2026-11-27. The list comes from friends' play tests of 0.8.2-alpha.1, plus the owner's 0.8.2 review notes.
- Build on the committed 0.8.2-alpha.1.
- Output: **0.8.2-alpha.2 (versionCode 28)**.
- Every number below is a default and goes into `config/tuning.csv`.

## A. Bugs

**A1. The path card with 2 cards gives nothing**
- Some path cards promise 2 cards, but after the room no choice screen appears and the player gets nothing.
- Find the cause and fix it.
- Test: every reward/choice screen in every room type offers at least 1 option. If a pool is empty, fall back to gold, and never show an empty screen.

**A2. Low-HP red screen**
- The red tint stays after the player heals. Fix it: the tint must always follow the **current** HP.
- It starts below 50% HP and gets stronger as HP drops, reaching its maximum at 15% HP or less. It is stronger than today's maximum.
- **Hit shake scales with low HP:** ×1 at full HP, up to ×2 at 20% HP or less.
- Reduce motion: the tint stays, the shake does not.
- Tuning keys: `fx.lowhp.*`.

## B. Controls and feel

**B1. Dash near walls**
- When a dash would run into a wall, the rest of the dash **slides along the wall** instead of stopping. For example, with a wall to the south, pressing down-left dashes left.
- Snap the dash direction to the nearest of 8 directions when the input is within ±12° of one.
- Dash distance **+35%** (`hero.dash_distance_mult = 1.35`).

**B2. Joystick speed**
- Any stick input past the dead zone (15%) moves the hero at **full speed**; direction stays analog.
- Settings toggle **"Analog movement"** (default off) restores today's behaviour.

**B3. Level-up freeze**
- During the freeze, **only the world stops**: enemies, projectiles, spawns and the clock.
- The player can move and aim, but **weapons do not fire**, and the player is invulnerable until the freeze ends.

**B4. Combat numbers**
- **Damage numbers:** small, above the enemy hit, rise 16 px and fade over 0.5 s. Hits on the same enemy within 0.15 s merge into one number. At most 20 on screen.
- **Heal numbers:** green "+N" next to the player's HP bar, not over the play area.
- Settings toggle **"Combat numbers"** (default on) controls both.

**B5. Spawn safety**
- Enemies never spawn within **160 px** of the player.
- Each spawn first shows a **0.5 s ground marker**. The enemy is inactive and cannot deal damage until it appears.

## C. Difficulty

**C1. Enemy count**
- Combat and challenge rooms: count and alive-at-once multipliers **×2.5**, down from ×4 (`spawn.count_mult_combat`, `spawn.alive_mult_combat`).
- Elite and boss rooms keep today's values.
- The EXP and gold divider follows the room's multiplier, so room totals stay about the same as 0.8.1 (±10%).
- This applies to all modes.

**C2. Hardcore**

| Multiplier | Today | New |
|---|---|---|
| Enemy HP | ×1.8 | ×1.5 |
| Enemy damage | ×1.6 | ×1.4 |
| Player damage | ×0.7 | ×0.8 |

- Boss values stay as they are.
- **Ramp for the first 3 rooms:** effective multiplier = 1 + (m − 1) × f, with f = **0.50 / 0.70 / 0.85** for rooms 1 / 2 / 3, and 1.0 from room 4.
- The ramp applies to the HP, damage and player-damage multipliers.

## D. Shop

- **Remove the Shop room** from the path pool and spread its weight over the remaining types proportionally.
- After clearing every combat, challenge, elite or treasure room, the path-choice screen shows a **"Shop" button** that can be opened once per room.
- **Stock (owner update 2026-11-27):** the same full stock as today's shop, plus the flask (60 gold, only while the player has fewer than 2).
- **No reroll button.** The stock re-rolls only when the player enters a new room.
- **Layout:** every item is visible at once at 960×540, with no scrolling, in EN and TH.
- **No selling in the run.** The stash sell in the Training Hall is unchanged.
- Prices keep ×1.5.
- Uses the Batch 8 skin (stone ribbon, modal, buttons).

## E. Events

- After the player picks an Event room, **no Event card appears for the next 3 rooms**. After that it can be rolled again (`path.event_cooldown_rooms = 3`).

## F. Room Twists (so path choices stop feeling the same)

- From room 2, each **combat** path card has a **40%** chance to carry 1 twist. At most 2 twisted cards per choice.
- The card shows the twist's icon (code-drawn placeholder for now), its name and a one-line effect, localized EN/TH.
- Every twist has `twist.<id>.enabled` and `twist.<id>.weight`.

| id | Twist | Effect |
|---|---|---|
| swarm | Swarm | enemy count ×1.5, enemy HP ×0.6, gold +50% |
| bounty | Bounty | one marked enemy (HP ×3, glowing mark); killing it gives +15 coins |
| goblin | Gold Goblin | a treasure goblin appears at the start and flees. It must be catchable with dash; it escapes after 12 s. Killing it gives 40–80 gold |
| timed | Time Trial | clear within 40 s for room gold ×2; a countdown shows on the HUD |
| dark | Darkness | everything is dark except a 140 px radius around the hero. Telegraphs, enemy eyes and pickups stay visible. EXP +50%. Uses a screen mask, independent of the v0.8.4 lighting |
| cursed | Cursed | flasks cannot be used in this room; the reward is a weapon pick 1 of 3 |
| escort | Elite Escort | one elite joins the room; a guaranteed weapon pick 1 of 3 |
| shrine | Shrine | after the clear, pick 1 of 3 blessings for the next 2 rooms: damage +15%, move speed +15% or attack speed +15% |

- Twists stack with grades. The Time Trial uses its own 40 s limit, not the grade par.

**Difficulty skulls (owner, 2026-11-27):**
- Every path card, twisted cards included, shows the existing skull difficulty rating.
- A twist adds to the room's base skulls:
  - +1: Swarm, Elite Escort, Darkness, Cursed, Time Trial
  - +0: Bounty, Gold Goblin, Shrine
- The Hardcore ramp and the Heart Clock stage also count, using the same rule as today.
- Testers found the current skulls hard to read, so make them clear at a glance:
  - Always 5 slots: filled skulls for the rating, dim empty outlines for the rest.
  - Bigger (at least 20 UI px).
  - Coloured by level: 1–2 pale, 3 orange, 4–5 red.
  - A small label "Difficulty" / "ความยาก" next to them.
- Mystery cards show "?" skulls.
- Tuning: `twist.<id>.skulls`.
- Test: each twist adds its skulls, and the display caps at 5.

## G. Divine rarity

Make Divine look special. Code particles, respecting Combat effects and Reduce motion.
- **Card:** slowly rotating white-gold rays behind the card, rising sparkles and a shimmering gold edge.
- **Pickup / reward reveal:** a gold-white burst plus a short chime.
- **In run:** a subtle white-gold aura and occasional sparkles on the Divine weapon's attacks.

## H. Carried over from the 0.8.2 review

1. Frenzy vignette: red only on the outer ~15% of the screen edges, with a soft falloff, a lower peak opacity and a tuning key.
2. HUD top row: no overlaps in EN or TH at 960×540 (EN "Room 1 / 12 COMBAT" touches the Kills panel today).
3. Make the `m1_core_runtime_test` "enemy accepts lethal weapon damage" check deterministic.
4. Add the Astral Blinker, Batch 10 and Batch 11 ZIPs to `.gitignore`.

## I. Tests

- **A1:** fallback for every room type and reward pool.
- **A2:** the tint updates after a heal, and its strength curve.
- **B1:** wall slide on all 4 walls and corners, 8-direction snap, distance ×1.35.
- **B2:** full speed past the dead zone; the toggle.
- **B3:** the player moves during the freeze, weapons are silent, and the player is invulnerable.
- **B4:** damage-number merge and cap 20; heal numbers at the HP bar; the toggle.
- **B5:** no spawn within 160 px in 500 seeded rooms; inactive during the marker.
- **C1/C2:** counts, alive caps, reward totals ±10%, the Hardcore ramp per room.
- **D:** no Shop rooms; the shop button once per room; the stock rules; no sell option.
- **E:** the event cooldown of 3 rooms.
- **F:** each twist's rule, the toggles, at most 2 twisted cards.
- **G:** the Divine effects respect Reduce motion.
- **Balance bot:** report only, no tuning.

## J. Build

- Review images in EN and TH:
  - path cards with twists
  - the shop modal
  - each twist in play (Darkness, Goblin, Bounty mark, Time Trial HUD)
  - damage and heal numbers
  - the low-HP tint at 40% and 10% HP
  - a Divine card
- Export **0.8.2-alpha.2 (versionCode 28)**, commit locally, report and stop. No push.

## Art to request later (GPT Work)

- 8 twist icons, 64×64, in the Batch 9 style.
- A gold goblin sprite set.
- The placeholders stay until then.
