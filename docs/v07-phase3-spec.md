# v0.7 Phase 3 Spec: Path Choice, Room Types, Coins and Save

Owner approved 2026-11-21. This phase continues straight after Phase 2. Both phases ship together as **0.7.0-alpha.1**. Values marked *tuning* go in data.

## Goal

The player picks the next room from 3 cards after every clear. Rooms differ in difficulty and reward. Coins persist between runs and unlock things from a main-menu shop.

## Out of scope

- Non-rectangular rooms and pathfinding (next phase).
- Gems, skins, real money and APK size work.

## A. Run structure

12 rooms in total:

| Room | Content |
|---|---|
| 1 | Combat (fixed) |
| 2–5 | Chosen from cards |
| 6 | Mini Boss (fixed) |
| 7–11 | Chosen from cards |
| 12 | Final Boss (fixed) |

- Beating the Final Boss = victory.
- Themes keep changing per room as they do now. Bosses use the theme of their room.
- Combat difficulty still scales with room index, using the existing enemy_count / spawn_interval / max_active ramp stretched over 12 rooms (*tuning*: cap enemy_count at 8).
- Target run time is 6–10 minutes. Measure it in simulation and report it. Do not tune balance beyond the values here.

## B. Path cards

- After a room clears (and after any level-up choice), show 3 cards. The player taps one, then walks through the exit to that room.
- Before rooms 6 and 12, skip the cards and show one fixed boss card.
- Each card shows:
  - the room type icon
  - difficulty as 1–3 skulls
  - the main reward icon
  - for upgrade-card rewards, the weapon type (for example "Bow upgrade")
- The 3 cards in one set have different room types.
- **"???" card:** 25% chance per set, at most 1 per set (*tuning*). It hides the type and reward until entered.
- Placement rules:
  - no Shop twice in a row
  - no Rest before room 4
  - no Elite in room 2
- Room-type weights (*tuning*): Combat 35, Elite 15, Challenge 10, Treasure 10, Shop 12, Event 10, Rest 8.
- The Phase 2 temporary flow (upgrade cards after every room) is **removed**. Upgrade cards now come from room rewards. EXP level-up stays.
- The existing post-clear Shop/Treasure buttons are **removed**. Shop and Treasure are now rooms.

## C. Room types

Gold per kill stays at 5. The room-clear gold below **replaces** `room_gold`.

| Type | Content | Skulls | Gold | Coins | Reward |
|---|---|---|---|---|---|
| Combat | normal wave | 1 | 20 | 5 | 1 upgrade card for the weapon type shown on the card |
| Elite | 2–3 enemies with ×2.5 HP and ×1.5 damage, visibly tinted | 3 | 45 | 12 | 1 weapon, rolled with Elite rarity weights |
| Challenge | normal wave plus one condition: "take no hit" or "clear in 30 s" (random, shown on entry) | 3 | 50 / 15 on fail | 15 / 5 on fail | success: choose 2 upgrade cards; fail: none |
| Treasure | light wave (2 enemies), then a chest | 1 | 10 | 3 | 1 weapon, existing rarity weights (current treasure flow) |
| Shop | no fight | 0 | 0 | 0 | existing shop offers, plus 1 upgrade card for 70 gold and reroll for 20 (+10 per use) |
| Rest | no fight | 0 | 0 | 0 | choose: heal 40% max HP, or 1 upgrade card |
| Event | no fight; one event at random | 0 | 0 | 0 | see below |
| Mini Boss | existing | — | 60 | 20 | 1 weapon of Epic or higher |
| Final Boss | existing | — | 0 | 30 | victory |

**Elite rarity weights** (Common → Divine): 0, 25, 35, 22, 12, 4, 2.

**Events** (each is a choice popup):
1. Blood Altar: lose 20% current HP for a random upgrade card, or leave.
2. Gambler: pay 30 gold; 50% chance of a Rare-or-better weapon, 50% nothing. Or leave.
3. Lost Pack: take a Common weapon, or take 15 gold.

**Rules for upgrade-card rewards**
- When no upgrade card is available (all held types at Lv5 or fused), give 20 gold instead.
- Combat rewards pick their weapon type when the card set is made, so the card can show it.

## D. Coins and save

- Coins are earned per room (table above) and kept on death.
- The results screen shows coins earned this run and the new total.
- Save to `user://progress.cfg` (ConfigFile, `version = 1`):
  - coins
  - unlocked heroes
  - meta upgrade levels
  - unlocked cards
  - best time
  - wins
  - runs played
- Save at run end and after every purchase. A missing or corrupt file starts fresh without crashing.
- `user://menu_settings.cfg` stays untouched.
- Add a test-only API to set coins. No debug button in the shipped UI.

## E. Meta shop (main menu → "UPGRADES")

| Item | Effect per level | Max | Base price | + per level |
|---|---|---|---|---|
| Max HP | +5% max HP | 5 | 80 | 40 |
| Damage | +4% all damage | 5 | 100 | 50 |
| Starting gold | +20 gold at run start | 3 | 60 | 30 |
| Path reroll | +1 reroll of the 3 path cards per run | 2 | 150 | 150 |
| Second wind | revive once per run at 50% HP | 1 | 400 | — |
| Unlock card: Regen | adds "regen 1% max HP / 3 s" (max 3 picks) to the level-up pool | 1 | 120 | — |
| Unlock card: Gold rush | adds "gold +15%" (max 3) | 1 | 100 | — |
| Unlock card: Armor | adds "damage taken −6%" (max 5) | 1 | 150 | — |
| Hero: Vine Warden | unlocks the hero | 1 | 500 | — |

- Vine Warden is **locked** by default from this phase on. Character select shows the lock and the price.
- Meta bonuses apply at run start and add to in-run bonuses.

## F. Tests: `tests/v07_phase3_test.gd`

Cover:
- 12-room structure and fixed boss slots.
- Card set rules: distinct types, "???" cap, placement rules, weights from data.
- Each room type's rewards, Challenge success and fail, all 3 events.
- Shop upgrade card and reroll pricing.
- Coins kept on death.
- Save round-trip, version field, corrupt-file recovery.
- Meta shop prices, max levels and effects.
- Vine Warden lock and unlock.
- A simulated full run reporting room count and estimated time.

Update older tests that used the removed post-clear Shop/Treasure buttons, and list them.

## G. Build

- One build after Phases 2 and 3: versionName `0.7.0-alpha.1`, versionCode 15.
- Output: `builds/android/Dungeon10-v0.7.0-alpha.1.apk`.
- Real-phone checks to list: card readability at 960×540, path-card flow feel, meta shop by touch, run length.
