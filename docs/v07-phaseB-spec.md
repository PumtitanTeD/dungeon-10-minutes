# v0.7 Phase B Spec: Room Shapes, Pathfinding and Polish

Owner approved 2026-11-21. This phase starts from the committed Phase 3. Values marked *tuning* go in data. Output: **0.7.0-alpha.2** (versionCode 16).

## Goal

Rooms stop being plain rectangles. Each room has a shape, pillars or pits. Enemies walk around obstacles instead of sticking to walls.

## Out of scope

- Balance and run-length tuning. That waits for tester numbers; see section F.
- New enemies or bosses.
- Gems, skins and APK size work.
- Final art: use placeholder tiles where art is missing.

## A. Room layouts as data

- Replace the hard-coded `inset_segments` with **layout grids** stored as data (for example `data/layouts/*.tres`).
- A grid matches the current arena: 25 × 14 cells of 32 px, starting at (80, 50).
- Cell codes:

| Code | Meaning | Player and enemies | Projectiles |
|---|---|---|---|
| `.` | floor | walk | pass |
| `#` | wall or pillar | blocked | blocked |
| `o` | pit | blocked | pass over |
| `P` | player spawn (floor) | walk | pass |
| `E` | exit portal (floor) | walk | pass |
| `s` | enemy spawn point (floor) | walk | pass |

- Build collision from the grid by merging cells into as few rectangles as possible.
- Pits go on their own collision layer so bodies stop but arrows and spells pass.
- Draw walls and pillars with the theme's existing wall tiles. Draw pits with a dark placeholder tile.
- Reserve an atlas slot for pit art, which the owner will supply later.
- Keep `open`, `cross` and `corners`, converted to grids, with the same feel as now.
- Add these 6 layouts (*tuning*; exact cells are yours, keep the description):

| ID | Shape | Notes |
|---|---|---|
| circle | ellipse arena, corners are wall | big; allowed for bosses |
| l_shape | L-shaped room, one quarter walled off | player spawn and exit at the two ends |
| plus | plus-shaped room, 4 arms | exit at the end of one arm |
| pillars | open room with 4–6 pillars of 1×1 or 2×2 | allowed for bosses |
| pit | wide pit in the middle with 2 bridges, 3 cells wide | fight across the pit with ranged weapons |
| ring | solid block in the center, players circle around it | |

**Rules for every layout (test them all)**
- Every floor cell is reachable from P, using flood fill that treats pits as blocked.
- E is reachable, and at least 4 s points are at least 160 px from P.
- No corridor is narrower than 3 cells (96 px), so bosses and enemy groups fit.

**Which layouts each room type uses** (*tuning*):

| Room type | Layouts |
|---|---|
| Mini Boss, Final Boss | open, circle, pillars |
| Shop, Rest, Event | open, circle |
| Combat, Elite, Challenge, Treasure | any layout |

- Do not repeat the same layout in two rooms in a row.

## B. Enemy pathfinding

- Use `AStarGrid2D` on the same 25 × 14 grid. Walls and pits are solid. Allow diagonal moves only when both side cells are open.
- Enemies keep the current direct chase while they have a clear line to the player. When a wall or pit blocks that line, they follow the A* path to the player's cell.
- Repath at most every 0.25 s per enemy and spread updates across frames, so 8+ enemies do not repath on the same frame.
- Boss charges stop at walls and pits instead of passing through. Keep everything else about boss AI the same.
- Ranged enemies keep their current range logic. They only path when they cannot see the player.

## C. Polish from the alpha.1 report

1. **Full-inventory reward:** closing the replace dialog now asks "Discard this weapon?" with Yes / Back. Back returns to the replace dialog.
2. **Test save isolation:** tests must not touch the real dev save. Point `MetaProgress` at a test path (for example `user://test_progress.cfg`) during tests, and clean it up after.
3. **Fix `tools/m6_balance_audit.gd`** for the v0.7 economy (per-room gold and coins, 12 rooms, path weights). Its output should include estimated run time, gold, coins and weapons per run, averaged over 200 seeded runs.

## D. Tests: `tests/v07_phaseB_test.gd`

Cover:
- Every layout: reachability, spawn distance, corridor width, P and E present.
- Pits block bodies but not projectiles.
- Collision rectangles match the grid.
- Room-type layout rules and no back-to-back repeat.
- An enemy behind a wall reaches the player through the A* path within a time limit.
- Repath throttling.
- Boss charge stops at walls.
- Discard confirmation.
- The test save is isolated.

All existing suites must still pass.

## E. Build

- versionName `0.7.0-alpha.2`, versionCode 16, `Dungeon10` release preset.
- Output: `builds/android/Dungeon10-v0.7.0-alpha.2.apk`.
- Real-phone checks to list:
  - each layout's readability at 960×540
  - enemies getting stuck
  - FPS with 8+ enemies pathing

## F. Run-length tuning (separate step, not now)

After testers report real run times, the owner will send target numbers. Then tune only the values in `data/run/run_config.tres` and the room data, re-run the balance audit, and build again. Do not tune before that.
