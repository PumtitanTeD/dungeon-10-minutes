# M0-M5 Test Plan

Statuses use **PASS**, **FAIL**, **NOT TESTED**, or **BLOCKED** and must describe real evidence.

| Area | Check | Current status | Evidence / next action |
|---|---|---:|---|
| Source | Required project, export preset, scene, script, and documentation files exist | PASS | `tests/verify_m0_structure.ps1` |
| Scope | No Block, multiplayer or M6+ systems exist | PASS | Structural script scans source-only paths |
| Configuration | 960×540, landscape, Compatibility renderer, nearest texture filter | PASS | Static checks against `project.godot` |
| Godot import | Headless editor import and parse pass | PASS | Godot 4.7.2 portable, exit 0 after joystick coordinate fix |
| Godot runtime | Main scene loads and runs for a bounded 120-frame headless smoke | PASS | Exit 0; only host root-certificate-store warning |
| Keyboard | Input actions move the player | PASS (automated) | `tests/m0_runtime_test.gd`; physical WASD/arrows still require manual confirmation |
| Movement | Diagonal magnitude matches cardinal movement | PASS (automated) | Godot runtime distance comparison |
| Collision | Right wall blocks exit and player can move away | PASS | Automated physics check plus owner-confirmed four-wall/corner test on Android |
| Joystick | One touch pointer is captured; unrelated second touch is ignored | PASS | Simulated event check plus owner-confirmed real-phone second-touch test |
| Joystick | Drag updates direction and release returns to neutral | PASS | Simulated event check plus owner-confirmed real-phone drag/release test |
| Responsive UI | 960×540 landscape render is legible | PASS | Desktop render passed; owner confirmed landscape/UI on the 2400×1080 Android app surface |
| Android export | Debug APK builds and validates | PASS | Godot export exit 0; APK is nonempty, signed, and reports package `com.ntkkland.dungeon10` |
| Android install | APK installs and opens on owner phone | PASS (ADB) | Authorized Xiaomi `23129RAA4G`; install succeeded, cold start was `Status: ok`, process remained foreground, and no critical app log was found |
| AI art | One-pass 4×4 sheet exists with transparency | PASS (artifact only) | Original generated PNG is registered in `asset-register.md` |
| AI art | Exact 32×32 grid, import, and playback meet the quality gate | FAIL / DEFERRED | Source image is 1263×1246, not divisible into 4 equal 32×32 cells; correction belongs to M4 |
| Owner gate | Owner explicitly confirms M0 closure | PASS | Owner reported manual tests 4/4 PASS and requested closure on 2026-10-26 |

## Closure result

- Automated checks: 58 passed, 0 failed (13 runtime plus 45 structural).
- Owner Android checks: 4 passed, 0 failed.
- AI sprite feasibility handoff: passed as non-final evidence; exact-grid correction remains deferred to M4.
- No M1 system was introduced.

## M2 automated coverage

- Seeded 5–7 room generation, 3–5 combat rooms, Mini Boss then Final Boss.
- Progressive spawn completion, safe spawn bounds, locked/unlocked physical exit, duplicate transition guard, and HP persistence.
- Distinct boss tuning, two telegraphed patterns, Final Boss phase 2, Victory, Defeat, and fresh-run reset.
- Ten complete runs with seeds 1001–1010 must all reach Victory without a softlock.

## M3 automated coverage

- Exact-once EXP/Gold rewards, pause and three unique passive choices, pending levels and stat recalculation.
- Sword/Bow/Staff damage, independent auto attack, Mark bonus, bounded Arc chain, weighted rarities, six-slot replacement, atomic fusion.
- Purchase validation, one-time treasure, pending reward stability, healing pickup, run reset and ten complete seeds 501–510.

## M4 automated coverage

- Character selection gates run start; Warrior starts Sword and Archer Bow; New Run returns to selection.
- Seven 4×24 actor sheets have exact 32×32 frames with nonempty art and transparent margins. Twenty-four directional state animations have four aligned frames each.
- Three normal enemy visuals, distinct bosses, eight dungeon tiles and six VFX are importable. VFX has no collision body.
- Ten more seeded routes retain both boss encounters. Full M0–M4 regression and Android results are recorded in `M4-handoff.md`.

## M5 automated coverage

- Cached animation resources remain shared and exact-grid; focus loss clears both touch pointers and Dash while preserving modal pause on resume.
- Deferred room transitions cannot alter a new run; Victory rejects Dash and late damage; room-local VFX are cleaned up.
- Modal buttons remain reachable, five defeat/retry cycles and repeated purchases/Level Up choices reset cleanly, and 20 complete alternating-hero seeds reach Victory.
- Desktop profile samples normal/dense combat, boss, transitions, inventory and Shop; the owner-approved 10-minute continuous stress samples FPS, memory, node count and run progress each minute.

## Phone check list (Redmi Note 13)

Desktop tests do not replace these. Mark each PASS / FAIL with the build number.

| Build | Check | What to look for |
|---|---|---|
| 0.8.2-alpha.1 | 40 enemies alive (room 7+ combat, or Endless) | Smooth play near 60 fps, no long hitches when many enemies die; desktop log in `docs/v082-performance.md` |
| 0.8.2-alpha.1 | Heart Clock | Heart beats faster each minute; after 10:00 a faint red edge and a heartbeat sound; pause stops the sound |
| 0.8.2-alpha.1 | Archetypes | Kiter aim line, Flanker crouch, Trapper ring and Shield arc are readable before the hit |
| 0.8.2-alpha.1 | Flask button | Next to DASH, easy to tap mid-fight, count is readable, empty state is clear |
| 0.8.2-alpha.1 | Joysticks | 60% see-through when idle, solid while touched |
| 0.8.2-alpha.1 | Grades | Stamp after ROOM CLEAR is readable; results list each room's grade |
| 0.8.2-alpha.1 | Thai text | No Thai word split across lines on cards (e.g. HP Regen) |
| 0.8.2-alpha.1 | Batch 9 HUD | HP/EXP bars, plates, DASH and pause art are sharp (no blur) |
| 0.8.2-alpha.2 | Dash near walls | Down-left along the bottom wall slides left; 8-way snap feels right; the longer dash is not too far |
| 0.8.2-alpha.2 | Joystick | Small pushes move at full speed; Settings > Analog movement brings back slow walking |
| 0.8.2-alpha.2 | Level-up freeze | You can walk and aim during LEVEL UP, nothing hits you, weapons stay quiet |
| 0.8.2-alpha.2 | Spawn markers | Red ground rings 0.5 s before enemies appear; no enemy appears next to you |
| 0.8.2-alpha.2 | Combat numbers | Damage numbers readable but not noisy with 20+ enemies; +HP next to the HP bar; the setting turns both off |
| 0.8.2-alpha.2 | Low HP | Red edge grows below half HP and clears at once after a flask |
| 0.8.2-alpha.2 | Path cards | Skulls readable at a glance; twist name and effect fit in Thai; SHOP button after fights |
| 0.8.2-alpha.2 | Shop | All items visible without scrolling in EN and TH; buttons easy to tap |
| 0.8.2-alpha.2 | Twists | Darkness readable (eyes, shots, pickups visible); goblin catchable with dash; Time Trial countdown visible |
| 0.8.2-alpha.2 | Divine | Divine card rays and sparkles, burst and chime; aura in play is subtle, fps stays smooth |
| 0.8.2-alpha.3 | Astral Blinker unlock | 800 coins in Training Hall > Heroes; the card unlocks; a run starts with the Staff |
| 0.8.2-alpha.3 | Blink | Vanish, a short trail and the reappear read clearly; passes through enemies and over pits; never lands in a pit; feels safe (no hits during the blink) |
| 0.8.2-alpha.3 | Astral Charge | Star icon by the level badge and a glowing crystal after a blink; the next hit flashes brighter; the star goes after 3 s |
| 0.8.2-alpha.3 | Star bolt | The bolt is visible and the blast lands where it arrives; other heroes' staffs look as before |
| 0.8.2-alpha.3 | Hero select | Four cards readable and easy to tap on the phone in EN and TH; the locked card and its hint are clear |
| 0.8.2-alpha.3 | Results | Victory and defeat backdrops look right on the phone; text readable on the stat rows; NEW RECORD! stamp |
| 0.8.2-alpha.4 | Main menu | Logo sharp on the phone; glow pulse subtle (still with Reduce motion); buttons easy to tap; side box readable in EN and TH |
| 0.8.5-alpha.1 | New Archer | Same size and feet line as the other heroes; bow attack reads clearly in all 4 directions |
| 0.8.5-alpha.1 | Training Hall | Batch 13 art sharp; buy buttons readable (dark text on gold); tabs, pips and XP bars clear in EN and TH |
| 0.8.5-alpha.1 | Colour skin | At hero level 5 the COLOUR button works; the hero looks right in a run (skin tones unchanged) |
| 0.8.5-alpha.1 | Boss Rush | 8 bosses in a row; the pick between bosses is easy to tap; results show bosses and coins (20 per boss + 100) |
| 0.8.5-alpha.2 | Walls and pillars | Walk up to the top wall and around pillars: the hero stops at the art, never one cell early; he walks behind a pillar's top and in front of its base |
| 0.8.5-alpha.2 | Clutter | Logs, chains, shells and small decor never stop you; no tiny dark squares on the floor |
| 0.8.5-alpha.2 | Bosses | Skill name above the boss on each cast; PHASE 2 / PHASE 3 banners; Settings > COPY BOSS LOG pastes the fights |
| 0.8.5-alpha.2 | HUD and results | Gold / room / kills plates have no dark gaps; results title centred on the Redmi's wide screen |
