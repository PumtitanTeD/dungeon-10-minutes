# v0.7 Phase 2 Spec: Items, Fusion and Vine Warden

Owner approved 2026-11-21. Numbers marked *tuning* are starting values; keep them in data so they can change without code edits.

## Goal

At the end of this phase, a run plays like this:
- Clearing a room offers weapon upgrade cards.
- Weapons level from Lv1 to Lv5.
- Two different Lv5 weapons fuse into a unique weapon.
- The player can pick Vine Warden, who uses the new whip.

## Out of scope

- Path choice and room types (Phase 3).
- Coins, save files and unlocking (Phase 3). All three heroes are selectable in this phase.
- Room shapes and pathfinding (Phase 4).
- Gems, skins and APK size work.

## A. Remove the old fusion

- Delete the duplicate-weapon fusion: `M3RunState.fuse`, `MAX_FUSION`, the `fusion` field on slot items, the fusion term in the `WeaponRig` damage formula, and the fuse UI in the WEAPONS panel.
- Update or remove the tests that assert old fusion. List every test you changed.
- Keep rarity (7 tiers), rarity weights, slots, shop, treasure and the two synergies (Mark & Strike, Arc Volley) unchanged.

## B. Weapon levels and upgrade cards

- `M3RunState` keeps `weapon_levels: {weapon_type: 1..5}`. A type starts at Lv1 when first obtained.
- A card levels the **type**, so every held weapon of that type benefits. Levels persist for the run even if the weapon is sold or replaced.
- Card pool: next level for each held, non-fused type below Lv5.
- Define the cards as data (for example `data/upgrades/*.tres`).
- Bonuses of the same stat **add** together (Lv2 +20% plus Lv4 +20% = +40% damage).

| Type | Lv2 | Lv3 | Lv4 | Lv5 (special) |
|---|---|---|---|---|
| Sword | damage +20% | swing area +25% | damage +20% | each attack swings twice |
| Bow | damage +20% | +1 arrow, spread | attack speed +20% | arrows pierce 2 enemies |
| Staff | damage +20% | blast radius +30% | attack speed +25% | burn: 25% of hit damage per second for 2 s, refreshes, no stacking |
| Whip | damage +20% | reach +25% | lifesteal 3% of damage dealt | strikes front and back at once |

**How cards are offered (temporary, until Phase 3)**
- After a room clears, before the existing Shop/Treasure flow, show "choose 1 of 3" upgrade cards.
- If fewer than 3 upgrade cards exist, fill with general passive cards.
- If none exist, give +20 gold.
- Use the same modal style as the level-up choice.

## C. New fusion

**Rules**
- Both weapons of a recipe are held, and both types are Lv5.
- The player fuses from the recipe book in the WEAPONS panel.
- If more than one copy of a type is held, the player picks which slot is consumed.
- The two items become one fused item and free one slot.
- Fused rarity = the **lower** rarity of the two consumed items. Damage uses the normal rarity multiplier.
- Fused weapons cannot be upgraded or fused again, and are never offered in the card pool.
- Synergies need their own weapons, so they stop if those weapons were consumed.

**Recipe book**
- Lists all 6 recipes and the current level of each ingredient.
- A Fuse button is enabled only when a recipe is ready.
- Placeholder icons are fine.

| ID | Name | Ingredients | Effect | Base dmg | Attacks/s | Range | *tuning* extras |
|---|---|---|---|---|---|---|---|
| vinelash_bow | Vinelash Bow | Bow + Whip | arrows bounce to the nearest enemy 3 more times; lifesteal 3% | 11 | 1.4 | 300 | bounce search radius 160 |
| runeblade | Runeblade | Sword + Staff | each swing also sends a forward magic wave that explodes on contact | 14 | 1.8 | 90 | wave travel 200, blast radius 40 |
| storm_edge | Storm Edge | Sword + Bow | each swing also fires 3 energy blades in a 30° spread | 13 | 2.2 | 80 | blade range 220, pierce 1 |
| chain_blade | Chain Blade | Sword + Whip | 360° sweep around the hero | 11 | 1.6 | 150 | — |
| arcane_barrage | Arcane Barrage | Bow + Staff | arrows explode on hit | 10 | 1.2 | 300 | blast radius 50 |
| thunder_lash | Thunder Lash | Staff + Whip | whip hit chains lightning to 4 nearby enemies | 10 | 1.5 | 140 | chain radius 160, 70% damage per jump |

## D. Whip (new weapon)

- `weapon_type = "whip"`, display name "Vine Whip".
- Base damage 8, 1.6 attacks/s, range 140, shop price 40.
- Attack is a straight line in the attack direction, about 24 px wide, that hits **every** enemy on the line.
- Add the whip to the shop and treasure pools and to the `WeaponDefinition` enum.
- Placeholder visuals: a drawn green line is fine. Reserve the asset path `assets/pixel/whip/`.

## E. Heroes

Define heroes as data (`data/heroes/*.tres`): id, display name, starting weapon, trait, coin cost (stored now, used in Phase 3).

| Hero | Starting weapon | Trait | Cost |
|---|---|---|---|
| Warrior | Sword | damage taken −10% | free |
| Archer | Bow | weapon range +10% | free |
| Vine Warden (Rootbound druid) | Whip | regenerate 1% max HP every 3 s | 500 coins (Phase 3) |

- Character select shows all three.
- Vine Warden placeholder: reuse an existing hero sheet with a green tint. Reserve `assets/pixel/vine_warden/` so the owner's art can drop in later.

## F. Level-up passive caps

| Passive | Max picks |
|---|---|
| damage | 5 |
| attack_speed | 5 |
| max_hp | 5 |
| move_speed | 3 |
| critical_chance | 14 |

- A maxed passive is never offered.
- If fewer than 3 passives remain, show fewer cards.
- If none remain, give +20 gold.

## G. Tests: `tests/v07_phase2_test.gd`

Cover:
- Old fusion API gone.
- Weapon level up to Lv5 and the card pool.
- Fill rules when few cards remain.
- Additive bonuses.
- Every Lv5 special.
- Recipe readiness and slot freed.
- Lower-rarity rule (Rare + Epic → Rare, Divine + Divine → Divine).
- Fused weapons excluded from cards.
- Whip hits several enemies in a line.
- All three traits.
- Passive caps.

All existing suites must still pass.

## H. Build

- versionName `0.7.0-alpha.1`, versionCode 15, `Dungeon10` release preset.
- Output: `builds/android/Dungeon10-v0.7.0-alpha.1.apk`.
- Report anything that needs a real-phone check.
