# v0.8.4 Spec: Living Dungeons (map overhaul)

Version label updated 2026-11-24 (owner phase renumbering, `docs/v082-difficulty-spec.md`): this phase is now **0.8.4** and builds after 0.8.3 (Boss Skills). The file name stays `v083-map-spec.md`.

Owner request 2026-11-24: make the maps spectacular, interesting, with gimmicks, and more fun. Art from GPT Work batches M1–M4 (`Dungeon10_Asset_Brief_v08_All.md`). Build after v0.8.3. Output 0.8.4-alpha.1. All gameplay values go in `config/tuning.csv` under `map.*`.

## A. Look

**1. New tilesets (Batch M1): modular kit per theme** (owner change 2026-11-28; replaces the old 16-tile auto-tile atlas plan)
- Floors: 8 variants + decals (`approved/<theme>_floor_and_decals.png`; Arcane in `floors/`), picked with a fixed seed per room, with random 90° turns / flips where the baked lighting allows. 0–12 decals on non-path cells. 2×2 ornaments and small 1-cell props.
- Walls (`walls/<theme>/`): `wall_top_fill` cap with `wall_top_edge_N/E/S/W` and `wall_top_corner_out_*` / `corner_in_*` overlays chosen from the 8 grid neighbours; `wall_face` (32×64) + `wall_face_deco_1..6` under any wall with floor to its south (some decorated, torches on some); `wall_side_E/W`; `door_south` / `door_north` (96×64) as closed decoration in the outer walls (the exit stays the gate at E); `pillar_2x2` (64×96) on lone interior 2×2 wall blocks.
- Pits and liquid: `pit_set` and `liquid_set_00..03` (96×96 nine-piece sets; the liquid animates over 4 frames). Liquid is a new layout code `~`: it stops bodies, lets shots pass, is decor only.
- Large props (`props/<theme>/`): they block movement on their footprint only (the bottom cell row of the image).
- The layout grid and the reachability / corridor rules stay as they are.

**2. Lighting**
- `CanvasModulate` darkens the room (*tuning* per theme).
- `PointLight2D` on torches, braziers, lava, crystals, mushrooms and the exit gate, using the `light_glow` texture.
- The hero carries a soft light.
- Cap of 10 lights per room.
- **Settings → "Lighting" toggle** for weak phones. When off, use the flat modulate only.

**3. Ambient**
- One particle layer per theme: dust (stone), sparkles (arcane), embers (forged), fireflies (root).
- Plus a slow fog overlay.
- Both follow the Combat effects / Reduce motion settings.

**4. Animated decor:** torches and braziers (4 per room, on wall cells), gears, waterfalls of light, and so on, from Batch M3.

## B. Interactables (Batch M2). Every theme has 1 destructible and 3 gimmicks

**Common to all themes: destructible props** (urn, crate, barrel, and so on)
- 1 HP for weapons.
- They block enemy and player projectiles until broken.
- Breaking one: 25% chance of 3–8 gold. **No heal** (v0.8.2 limited healing: destructibles drop gold only).
- 2–6 per combat room, never on a P, E or s cell, and never closing a corridor.

| Theme | Gimmick 1 | Gimmick 2 | Gimmick 3 |
|---|---|---|---|
| Stone | **Crumbling floor**: cracks when stepped on, falls after 0.8 s and becomes a pit for 6 s, then restores. Enemies fall too and die (bosses are immune). | **Dart plates**: stepping on one fires stone darts from the nearest wall along that row or column (telegraph 0.4 s). 10 dmg to anyone, enemies included. | **Rune statue** (destructible, 3 hits): breaking it gives everyone in r 120 +20% damage for 8 s (player only). |
| Arcane | **Teleport pads** in pairs: the player steps on one and appears at the other; 2 s cooldown; enemies do not use them. | **Mana pool**: standing in it gives +25% attack speed. | **Crystal turret**: fires slow orbs at the **nearest unit**, enemies included; it can be destroyed (4 hits). |
| Forged | **Conveyor belts**: push anything on them (player, enemies, items) at 60 px/s in the belt direction. | **Steam vents** on a timer: 1 s telegraph, a 1 s burst (12 dmg, knock-back), then 3 s off. | **Explosive barrel**: shoot it, then it explodes after 0.4 s (r 90, 30 dmg to enemies, 15 to the player). Great for crowds. |
| Root | **Tall grass**: the player inside is hidden; enemies lose track after 1 s and wander. Attacking reveals the player. | **Healing mushroom**: walk over it to heal 8 HP, once; it regrows next room. | **Spore pod**: explodes when hit or touched (r 70) and slows everyone 40% for 2 s. |

- Each layout cell code can place gimmicks.
- Add a **decoration pass** that places them by rules (counts per room type, kept off paths, the corridor rule kept).
- **Rest, Shop and Event rooms** get only decor and lights, with no hazards.

## C. New layouts

Add 6 layouts, 2 favouring each theme pair (corridor ≥3 cells kept):

| Layout | Description |
|---|---|
| **bridge** | 2 islands joined by narrow bridges over pits |
| **gauntlet** | dart-plate or conveyor lanes |
| **garden** | grass patches + pillars |
| **forge floor** | conveyor loop around a centre |
| **ring of pillars** | pillars in a circle |
| **split hall** | 2 halves with 3 doorways |

Gimmick-heavy layouts are tagged so path cards can show a small "hazard" hint.

## D. Boss arenas (Batch M4)

- Each theme gets a **hand-made arena layout** used for its Mini and Final boss rooms, with an animated **centrepiece** (it blocks movement, and some Ultimates use it as cover or as the origin point) and a large floor **arena decal** under the fight.
- The arenas leave space for every boss skill area and safe zone from the Boss Skills spec (0.8.3, `docs/v082-boss-skills-spec.md`).
- Check with the boss-skill tests.
- On entering an arena:
  - the camera does a short zoom-out pulse
  - the torches light up one after another
  - then the boss banner shows

## E. Rules and tests

- All gimmicks affect enemies where stated. Kills by hazards count as player kills.
- Hazards never spawn on the player at room entry, and never inside the 3 cells around P.
- **Performance:** 60 fps target on the Redmi Note 13 with lighting on, 12 enemies, 10 lights and particles. Measure on the desktop and list for the phone check.
- **Tests:**
  - every layout plus decoration pass still passes reachability and corridor rules (500 seeded rooms)
  - each gimmick's behaviour (fall and restore, darts hit enemies, teleport cooldown, conveyor push, barrel chain, grass stealth, mushroom once)
  - destructible drop rates
  - lighting toggle
  - boss arena space for every skill
- Review images: one room per theme with lights on, every gimmick and each boss arena, in EN.
