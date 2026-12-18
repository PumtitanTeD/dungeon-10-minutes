# Decision Log

## 2026-10-25 — M0 implementation baseline

- Project root remains `<project-root>`; no nested project was created.
- Godot regular build + GDScript remains the locked engine choice. A portable `4.7.2.stable.official.ed1daf0bf` build was found under the user's Downloads folder and used for validation. `project.godot` keeps the broadly compatible `4.0` feature marker and the Compatibility renderer.
- Reference viewport is 960×540, landscape, with `canvas_items` stretch and `expand` aspect handling.
- M0 player remains a 32×32 engine-drawn placeholder. Generated art-proof output is evidence only and is not wired into gameplay.
- Arena bounds are a fixed 800×440 inner rectangle in the 960×540 reference viewport. Static collision walls, rather than coordinate clamping, enforce the boundary.
- Movement combines normalized keyboard and one captured touch pointer, then caps the vector length to prevent faster diagonal movement.
- The right side contains no interactive controls and remains available for a future approved milestone.
- No Android export preset is committed: no version-matched export templates, JDK 17, Android SDK, or owned package identifier were available, so a preset could not be validated without inventing configuration.
- Git is initialized locally for M0 safety. No commit was made because author identity is unset; after the first stage, the sandbox denied `.git/index.lock` writes, so the final fixes and generated Godot UID sidecars require the owner to run the staging commands in `M0-handoff.md`.

## Scope guard

M0 contains no enemies, attacks, weapons, right joystick, Dash, Block, HP, EXP, inventory, shop, dungeon generation, bosses, save progression, monetization, accounts, cloud features, or multiplayer.

## 2026-10-26 — M0-FIX verification

- Reconfirmed portable Godot `4.7.2.stable.official.ed1daf0bf`; import, bounded runtime, runtime checks, structural checks, and a fresh 960×540 Compatibility-renderer pass.
- With owner approval, installed a user-local Temurin JDK 17, Android SDK packages, and version-matched Godot 4.7.2 export templates. Global PATH and Git identity were not changed.
- Added a validated `Android Debug` preset for `com.ntkkland.dungeon10`, enabled the Android-required ETC2/ASTC import setting, and exported a signed arm64 Debug APK to the ignored `builds/android/` directory. No Gameplay code changed.
- The `--headless --write-movie` path crashes in Godot 4.7.2's Dummy Renderer at `texture_2d_get`; the same two-frame render succeeds with the normal Compatibility renderer. This is recorded as a tooling limitation rather than hidden.
- Staged all legitimate M0 project files successfully. Initial commit remains blocked only by missing owner Git name/email.
- Kept the failed 1263×1246 AI sprite proof unchanged and deferred its exact-grid correction to M4.

## 2026-10-26 — M1.1 dual joystick and persistent aim

- Reused one virtual-joystick script for left movement and right aim instances; each instance owns one independent pointer and continues tracking its pointer outside the initial control rectangle until release.
- Preserved the legacy `movement_changed` signal for M0 regression and added the role-neutral `direction_changed` signal used by both instances.
- Split movement-facing state from normalized persistent aim state. Neutral right-stick or IJKL release does not replace the last valid aim, and `get_aim_direction()` is the only interface reserved for the future M1.2 weapon layer.
- Added IJKL aim actions without changing WASD/arrow movement, and added a temporary engine-drawn aim indicator. No weapon, attack, enemy, Dash, HP, EXP, Block, or later milestone system was added.
- Added `builds/.gdignore` so ignored APK/render outputs cannot generate false Godot import errors.
- Automated verification covers right-first touch, simultaneous pointers, independent release, third-touch rejection, outside drag/release, aim persistence and normalization, M0 movement/collision regression, import, bounded runtime, and rendered layout.

## 2026-10-26 — M1 Core Combat

- Added a reusable `HealthComponent` with configurable maximum health and post-hit invincibility; dead actors reject further damage.
- Added `WeaponBase` plus a configurable automatic Basic Sword. Sword hits use a physics shape query on the enemy collision layer and keep movement independent from attacking.
- Added collision-aware directional Dash with last-movement fallback, mobile button, Space key, exact distance trimming, and cooldown.
- Added one placeholder melee enemy with detection, chase, close attack cooldown, hit feedback, health, and death. The arena controller spawns three safe positions and supports death/retry or `R` reset.
- Death and reset clear both joystick pointer owners and touch movement to prevent stuck mobile input. Block remains absent.
- M2 rooms, progression, EXP, loot, bosses, final art, and later features remain out of scope.

## 2026-10-26 — M2 Dungeon System

- Added deterministic 5–7 room linear runs: 3–5 progressive combat waves, Mini Boss, then Final Boss.
- Room transitions require entering an unlocked physical exit; HP persists while room-local enemies, effects, and touch state reset.
- Added two telegraphed boss patterns, distinct tuning, Final Boss phase 2, and Victory/Defeat/New Run tracking for elapsed time, room, and kills.
- Ten varied seeded runs complete without softlock in automation. Inventory, EXP, skills, loot, shops, economy, permanent progression, final art, multiplayer, and Block remain out of scope.

## 2026-10-26 — M3 Roguelike & RPG Systems

- Added run-only EXP, passive leveling, six weapon slots, Sword/Bow/Staff definitions, rarity and atomic fusion.
- Kept the M2 route length unchanged; Shop and Treasure are interactions after room clear. Gold and healing rewards use run-seeded randomness.
- Mark & Strike and Arc Volley require equipped weapon combinations. Automated tests exercise damage effects and reset behavior.
# M4 visual production decision (2026-10-26)

Use the generated image only as an art direction reference. Produce exact 32×32 runtime sheets locally with a reproducible Godot generator because AI sheets cannot guarantee cell size or pivot alignment. Keep M0–M3 collision, damage and progression logic; select only the initial character and starting weapon. Reuse the existing modal for landscape selection and a common sprite animator for all seven actor types.

## 2026-10-26 — M5 optimization and QA

Desktop profiling showed 20 simultaneous enemies allocate 1.58 MB and take 10.0 ms to spawn while each instance rebuilds the same 96-frame animation resource. Cache one immutable `SpriteFrames` per actor; preserve per-instance playback. Focus and run-state guards address input/transition risks. Hide touch controls while modal UI is open because a 960×540 render showed Dash overlapping Close. Reprofile under the same conditions and keep Android performance separate.

An Android screenshot revealed that Defeat remained visible on top of character selection after New Run. Reset now clears the old result panel and a focused regression covers Victory and repeated Defeat retries.

## 2026-11-23 — v0.8 alpha 1: defaults chosen where the spec was silent

Owner spec: `docs/v08-spec.md`. These defaults were picked by the agent and need owner review.

- Art paths: Batch 6 `ui/*.png` go to `assets/ui/icons/` (as Batch 4); `vfx/*` go to `assets/pixel/vfx/` (as Batch 2 status art under `assets/pixel/`).
- Run setup: hero select → mode select → stash pick. The stash pick is skipped when the stash is empty. The hero screen button now reads NEXT.
- Hardcore rarity shift applies to every rarity roll in the run (drops, treasure, elite, shop, boss, gambler). When Common and Uncommon are already 0 (boss minimum rarity) only the Rare / Epic+ ratio shifts.
- Hardcore extraction with a full stash (20/20) (owner decision 2026-11-24): the player picks a weapon, then picks one stash item to replace. The replaced item is sold for its normal coin price, and the results show the amount. "Don't keep anything" stays available on both screens. There is no skip when the stash has room.
- Endless tier multipliers compound per tier (tier 2 = HP x2.25, damage x1.69) and also apply to bosses. Tier = bosses beaten. Spawn speed +10% per tier = spawn interval / (1 + 0.1 x tier). Enemy count +1 per tier applies to every fighting non-boss room, capped at 12.
- Endless Final Boss gives its room coins only (its data reward is "victory", which Endless ignores).
- Quitting an Endless run counts as its end for records (the floor reached is stored).
- The first result in a mode counts as NEW RECORD!.
- v1 saves: old totals become Normal stats; the old best time is kept as one result marked `migrated` (no hero or date). The save is rewritten as version 2 at once.
- Results kept: 200 (data). The oldest results that are not in any top-5 list are dropped first.
- Dash: `dash_dust` replaces the old atlas dash streak; on hit, `player_hit` replaces the old atlas hit spark. `player_hit` follows the Combat effects setting. The white flash is a small canvas shader so it reads as white on dark pixels.
- HUD: mode icon under the portrait; Endless tier below the EXP line. The LEVEL UP badge moved down 36 px to make room.

## v0.8.2b player feedback pass (0.8.2-alpha.2, owner approved 2026-11-27)

- A1 cause (INFERRED from code): a failed Challenge gave only `fail_gold` (15) and the only sign was a short line on the path screen, so it looked like the promised 2 cards were lost. A card pick with nothing to upgrade also turned into gold silently. Owner choice (a): keep 15 gold and always show a "Challenge failed: +15 Gold" notice with the reason; every gold fallback (no cards, every passive maxed) now has a notice. Challenge time limit 30 → 45 s.
- Kill EXP and gold are divided by the room's own count multiplier (room `reward_div`): x2.5 combat, challenge and treasure rooms (owner: treasure as combat), x4 elite rooms; Swarm rooms include its x1.5, so the room's kill total stays the same and the Swarm reward is the +50% room-clear gold. `spawn.reward_div` is only the fallback for a room without a divider.
- The Shop room stays in code at pool weight 0. The in-run shop opens from the path screen after combat, challenge, elite and treasure rooms, once per room; its stock is rolled when it opens, so it changes only in a new room. No reroll, no selling. The flask is listed only while the hero holds fewer than 2.
- Difficulty skulls (no rule existed in code before, so this is a proposal for the owner): base skulls + twist skulls + 1 in Hardcore from room 4 (after the ramp) + 1 per 5 Heart Clock stages, capped at 5. All in `skulls.*` and `twist.<id>.skulls`.
- Level-up freeze: the tree stays paused (enemies, shots, spawns and the clock stop); the hero switches to "process always", so it moves and aims, its weapons skip their turn and it takes no damage. The touch blocker is no longer shown during the freeze.
- Spawn markers apply to every spawn, bosses included. A waiting enemy counts as spawned and alive (the room cannot clear early) but is not in the tree, so it cannot act, be targeted or deal damage. If the hero walks onto a marker, the spawn moves to a safe point and a new marker starts.
- Dash: when it hits a wall, the part of the direction along the wall continues (at least 20% must remain, otherwise it stops, e.g. head-on or into a corner).
- Room Twists roll after the room types and before the mystery card; a mystery card hides its twist and skulls ("?"). Twist icons are code-drawn placeholders at `assets/ui/icons/twist_<id>.png` (drop-in); the Gold Goblin is code-drawn until `assets/pixel/goblin/goblin_frames.tres` exists.
- Shrine blessing: picked after the shrine room clears; active in the next 2 rooms (not the shrine room itself). Cursed blocks flasks until the hero leaves the room.
- Combat numbers (damage numbers and heal numbers) share one setting, default on. Heal numbers are shown only while the HP bar is visible.
- Owner review of 0.8.2-alpha.2 (2026-11-27): skull rule, per-room reward divider and the shop cards without a kind label are approved. Low-HP tint softened: `fx.lowhp.max_alpha` 0.72 → 0.45 and `fx.lowhp.edge` 0.34 → 0.18, so the red stays on the outer edges and the centre stays clear.

## v0.8.2c Astral Blinker, hero select and results skin (0.8.2-alpha.3, owner approved 2026-11-27)

- Star bolt (owner answer 1): only the Astral Blinker's plain Staff fires a real `star_bolt`. It flies from the hero to today's blast point (up to 165 px ahead) at `hero.astral.bolt_speed` (900 px/s); the blast (same radius, burn and damage) lands on arrival with the damage value from when it was fired. Like today's blast, the bolt is not stopped by walls. Other heroes' staffs and the fused staff weapons are unchanged.
- Fire timing (answer 2): cooldown-driven as before; the attack animation plays as the bolt leaves. No frame-04 delay.
- Blink i-frames (answer 3): invulnerable for vanish + gone + appear (0.28 s) plus `hero.astral.blink_iframe_tail` 0.10 s. Other heroes' dashes are unchanged (no i-frames).
- Blink path: a wall-only sweep (physics layer 1: room walls and pillars) with the 0.8.2b wall slide; enemies and pits never stop it. Landing: if the hero's 30x30 body at the end touches a wall, pillar or pit, the landing walks back along the path in 4 px steps to the last free spot. The destination is fixed when the blink starts; the hero moves there at the start of "gone".
- "Gone" (0.06 s): enemies and bosses start no new attack and stand still; a telegraph, lunge or wind-up already started still resolves (the hero is invulnerable). Enemy bolts already in the air pass harmlessly during the i-frames.
- Astral Charge: "the next attack" is the next weapon attack instance that lands a hit (a whiff keeps the charge). Every hit of that same attack instance gets +30% (area weapons, multi-arrow volleys). Lasts `hero.astral.charge_time` 3 s, never stacks (a new blink only refreshes the time). Crystal glow: an additive halo with sparkles on the floating crystal (position per facing measured from the frames) plus a slightly brighter sprite. HUD star under the level badge. The charged hit shows a brighter, larger `star_bolt_impact`.
- Per-hero HP: new optional `HeroDefinition.max_hp` (0 = `hero.base.hp`). Only the Astral Blinker sets it (85).
- Price: the Astral Blinker costs 800 coins; the Vine Warden stays at 500 (answer 5).
- Hero select (answer 6): 4 cards in one row of the 900 px modal (no scroll; EN and TH fit, so the detail-panel fallback was not needed). Each card: `hero_card` frame, Batch 10 portrait, name, role and weapon line, HP/ATK/SPD with icons and the real starting values (HP includes the meta Max HP level), one trait line. The 3-line story left the cards and is shown under each hero in the Training Hall Heroes tab (EN and TH). Locked: `hero_lock_overlay` covers the card with the name and price on it; tapping a locked hero puts the unlock hint in the subtitle.
- Results (answer 7): full-screen opaque `results_victory_bg` / `results_defeat_bg`, the `results_title_*` plate above a 640x456 `modal_panel`. The time/kills line and each stats line sit on `stat_row` plates; weapons on `weapon_tile` with the rarity gem in the tile socket; NEW RECORD! on `record_stamp`. The stamp art is already drawn tilted about -5.7 degrees, so the stamp turns a further -2.3 degrees and the text follows the plate: it reads at `ui.results.record_angle` (-8). Retry and Back to menu now sit side by side. Hardcore extraction screens are unchanged.
- `Dungeon10_AstralBlinker_Frames_FINAL.zip` was committed by mistake in `d11e04d` (0.8.1). It is now in `.gitignore`, but Git keeps tracking it until it is removed from the index (owner decision).
- Owner review of 0.8.2-alpha.3 (2026-11-27): approved. In TH all four hero names are Thai (นักรบ, นักธนู, ผู้พิทักษ์เถาวัลย์, นักเวทดวงดาว; EN stays English). The names come from `hero.<id>.name`, so hero select, the Training Hall, records and the unlock texts all follow. The Frames ZIP was removed from the Git index (`git rm --cached`, file kept on disk).

## v0.8.2d main menu skin (0.8.2-alpha.4, owner approved 2026-11-27)

- Batch 12 through the UI skin system (roles `menu_logo`, `menu_logo_glow`, `menu_button_*`, `menu_button_primary_*`, `side_panel` in `ui_skin_map.tres`); every role falls back to the code-drawn look (text title, flat buttons, flat box).
- The logo (0.5x) replaces the text title on the main menu only, top-left over the button column; its visible part starts at the column edge. It fits EN and TH at 0.5x, so it was not scaled down. With the logo the column starts at 2.5% from the top (was 8%) so HOW TO PLAY keeps a margin above the screen edge.
- Glow pulse: logo_glow alpha 0.7..1.0 over 3.2 s; no pulse with Reduce motion.
- Menu column buttons use menu_button (normal/pressed art), PLAY menu_button_primary with dark text. Submenu Back buttons and the first-launch language buttons keep their old style.
- Side box (owner answer 1): read-only, bottom-right, version + best Normal time + wins + current language. "Wins" counts victories in every mode. It is 200x150 (not ~190) and starts just under the two heroes in the background art, and the side_panel art is drawn at 0.35x so its border stays thin: at 190 px it would cover the archer. It hides under submenus and the language picker. The old bottom-right version label moved into the box.

## v0.8.3b performance and APK size (0.8.3-alpha.2, owner approved 2026-11-28)

- Owner decision 2026-11-27: the import/APK size work moves from 0.8.6 into 0.8.3b; 0.8.6 is now the new-weapons phase. Target under 100 MB with no visible quality loss.
- Runtime frames are downscaled to about 2x their on-screen size and cropped to their opaque bounds (AtlasTexture margin keeps frame size and feet line). Approved source PNGs stay untouched. Owner reviews side-by-side images for one hero, one enemy and one boss before everything is converted.
- Warm-up loads actor resources in the background (ResourceLoader threaded loading) from the main menu / hero select; run start waits only for what is still missing, with a small loading indicator after 0.5 s.
- Owner answer A2 (2026-11-27): boss frames are cropped and packed only, lossless, never downscaled. Heroes are downscaled to 0.625 and enemies to 0.31-0.66 (1/32 steps, about 2x on-screen).
- Cause of the first-spawn hitch (measured on desktop): `PixelAnimator.configure()` loaded the actor's SpriteFrames on the main thread at first spawn. That meant 80-160 separate full-size frames, 230-545 ms per type in a warm editor run and 2.5-4.7 s in the first cold run. The runtime sets load in about 35 ms each, and the warm-up loads them on background threads. No shader compiles: only the hero uses a shader, and the additive and flash materials are drawn once at hero select anyway.
- Result: APK 227.8 MB -> 140.9 MB. Runtime frames are 103 MB of that, and bosses are about 70% of the frames.
- Owner review of 0.8.3-alpha.2 (2026-11-28): keep A2 (lossless bosses, 141 MB). The 8 illustration `.import` files (lossy WebP 0.85: intro 1-5, results victory/defeat, approved_main_menu) are force-added to Git so the setting is reproducible; other `.import` files stay ignored. `Dungeon10_BatchM1_Tilesets_FINAL.zip` is owner-approved art for 0.8.4, ignored by Git and not used yet.
- Flow field (owner, same review): before, it rebuilt every `spawn.flow_interval` (0.25 s), 5.6 ms median / 25 ms max per rebuild on desktop. Now it rebuilds only when the player changes cell, the layout changes, or `invalidate()` is called. The search uses integer arrays and a cached walkable mask, runs into a back buffer at most 1 ms per frame, and is swapped in when finished. The first field of a room is built at once. With 40 enemies, the worst frame is 1.2-1.4 ms on desktop (headless). `spawn.flow_interval` stays in `config/tuning.csv` but no longer has any effect.
- Owner approved 0.8.3-alpha.2 (2026-11-28). `Dungeon10_BatchM2_Interactables_FINAL.zip` is also owner-approved art for 0.8.4: ignored by Git, not used yet.
- Next phase (owner note): remove the unused `spawn.flow_interval` key, and fix the `v081_ui_anim` timing flake ("the chosen card scales up").

## v0.8.4 Living Dungeons (0.8.4-alpha.1, awaiting owner review)

- Spec `docs/v083-map-spec.md` (version label 0.8.4). Owner change 2026-11-28: Batch M1 is a modular kit per theme, not a 16-tile atlas (spec section A1 updated).
- Owner answers to the plan (2026-11-28): exit gate at E, doors are closed decoration; the outer top wall face is cropped by 14 px; prop footprint = bottom cell row of the image; 2x2 ornaments are 2 sets of TL/TR/BL/BR quarters (checked by pixel continuity); new layout code `~` liquid (stops bodies, shots pass, decor only); bridges are 3 cells wide; breakables and solid gimmicks stay off rows 5-7 (the P->E lane); arena centrepiece at top-centre with a test that no safe zone overlaps it; old atlas PNGs kept; healing mushroom heals 8 HP once.
- Defaults chosen where the spec was silent (all in `map.*`): a hero still on a crumbling floor when it falls takes `map.crumble_player_damage` (10) and is moved to the nearest safe floor; the mushroom only triggers when the hero is hurt; the arena centrepiece is 3x2 cells (columns 11-13, rows 0-1) drawn at scale 0.5 so Forge Eruption's safe circle and the statue top stay clear; Cathedral Collapse and Collapsing Starfield never pick a safe tile / lane that overlaps it; rooms built without a type (tests, menus) get no blocking props or hazards; the zoom-out pulse starts slightly zoomed in and eases to 1.0 (no empty screen edge).
- Path cards: the next room's layout is decided by the same seeded pick as before, so the controller predicts it when the cards are made and marks gimmick-heavy layouts (`hazard = true`: gauntlet, garden, forge floor).
- New layouts favour two themes each (bridge: stone/arcane; gauntlet: stone/forged; garden: root/arcane; forge floor: forged/stone; ring of pillars: arcane/root; split hall: forged/root). Adding them changes which layout a given seed picks, so old suites that assumed the room-1 layout now apply the open room first.
- Performance: gimmicks are ticked by one `MapRuntime` loop with a per-frame cell lookup. Map art (about 93 small PNGs per theme) loads on background threads one file at a time (more at once raced in the headless dummy renderer); a room waits for its theme's art behind the black fade. The placeholder room built before a run draws no map art.
- Result: APK 140.9 MB -> 145.2 MB (map art about 5.6 MB of PNG sources, default import). Review images: `builds/v084-review/` (EN and TH).
- Owner review of 0.8.4-alpha.1 (2026-11-28), fixes in the same build (versionCode 33):
  - Brighter rooms: `map.dark.*` stone 0.82, arcane 0.80, forged 0.84, root 0.82 (were 0.55 / 0.50 / 0.55 / 0.55); `map.light_energy` 1.1 so torch glow still shows. Before / after: `builds/v084-review/dark_before_after_<theme>.png`.
  - Exit gate bug: the portal kept the previous room's theme when a room was built outside the controller's room change. The Arena now sets the portal's theme on every room; tested per theme and through real room changes.
  - Arena centrepiece: 3x2 cells at columns 11-13, rows 6-7 (room middle), drawn at 75%; the art top is at y 120, below the top HUD. Forge Eruption's centre (and safe circle) moves down below it; its safe spots step inward when a gap points out of the room. Every gold safe zone is clipped so it never covers the centrepiece (Heart of the Forest's rotating gaps included), and safe spots on it move to nearby floor.
  - The top wall row is partly behind the HUD; the room's top edge still reads (wall faces and torches show between the HUD panels).
  - Warm-up: room 1's map art goes to the front of the queue (fixed a StringName/String mismatch that listed room 1's theme twice).
  - Approved defaults: crumbling floor 10 damage + move to safe floor, mushroom only when hurt, arena zoom ease-out.
  - Map perf check: three 4 s windows, at least 2 must stay under 4 ms (headless Windows shows 5-20 ms OS scheduling spikes even in trivial code).

## v0.8.5 heroes, Training Hall and Boss Rush (0.8.5-alpha.1, owner approved 2026-11-28)

- Owner approved the 0.8.5 plan (2026-11-28): +1% max HP and +1% damage per hero level (max +10% at Lv10); Lv5 colour skin, earned in play and never sold; Boss Rush as a 4th mode with 20 coins per boss + 100 for all 8; the 4 archetypes become theme-neutral actors tinted per theme, placeholder kept until the art arrives; AGENTS.md updated (earned colour skins and Boss Rush in scope). Every value is in `config/tuning.csv`.
- Archer: `Dungeon10_Archer_Frames_FINAL.zip` (144 frames, 512x288, feet on y 255 like the Astral Blinker) replaces the old frames in `assets/pixel/m58/archer/frames/`; the old frames are kept in `frames_v07/` (excluded from the APK). Runtime atlas rebuilt with the 0.8.3b tools at the hero factor 0.625. The new Archer is about 187 px tall in the source, like the other three heroes (the old one was 218 px), so it now matches their on-screen size.
- Training Hall: Batch 13 through the UI skin map (`hall_*` roles, code-drawn fallback): hall_bg behind the panel, hall_panel frame, tabs with the new icons, shop_row / shop_row_owned rows (the left 9-slice margin holds the icon well), gold buy and BACK buttons with dark text, coin plate, level bar with xp_fill, pips, market lock plate.
- Hero levels: XP 10 per room cleared, 25 per boss, 50 for a win, banked at the end of every run (death and quit too). Heroes start at level 0; level n needs 100 + 50 x (n - 1) XP (3250 XP to level 10). The results show the XP at the end of the coins line (a new line did not fit the Hardcore results panel).
- Colour skin: a hue turn of the saturated parts in the hero's existing flash shader (skin tones and greys kept), toggled per hero in the Heroes tab from level 5. Defaults: warrior 0.6 (royal blue), archer 0.45 (teal), vine warden 0.9 (autumn), astral 0.3 (crimson).
- Save: `user://progress.cfg` version 3 (hero XP, skin toggles). Version 1 and 2 saves migrate. A version 2 save's best grade per mode is now kept on load (before, `best_grade` was dropped when the save was read back).
- Boss Rush: 8 rooms, the 4 Mini Bosses in theme order (stone, arcane, forged, root) then the 4 Final Bosses, each in its arena; the order does not depend on the seed. The pick between bosses replaces the boss weapon reward; the grade reward still comes first after a fight. No stash item (the stash step is skipped), no extraction, death ends the run. Records: own column, most bosses beaten first, then time. The Heart Clock is off in Boss Rush (owner review of 0.8.5-alpha.1, 2026-11-28): mode flag `heart_clock`, key `mode.boss_rush.heart_clock` = 0. No clock stages there: no HP / damage / spawn growth, no Frenzy, no clock skulls; the HUD heart stays calm.
- Not done (not in the approved plan): main menu button icons (owner note from the 0.8.2-alpha.4 review: only RECORDS has an icon). Owner to decide.
- Owner review (2026-11-28): approved. Skin colours as proposed. The Boss Rush mode icon and the main menu button icons come later with the art. Re-exported as 0.8.5-alpha.1 (versionCode 34 kept) with the Heart Clock off in Boss Rush.

## v0.8.5b phone fixes (0.8.5-alpha.2, awaiting owner review)

- Owner phone test of 0.8.5-alpha.1 (Redmi), plan approved 2026-11-28 with answers: prop split approved; breakables keep blocking until broken; crumbled holes must read as pits and pit-looking small decor goes; boss log in alpha builds only.
- Collision offset (shared cause, VERIFIED in code): sprites are centred on the body origin, so the drawn feet are below it (hero about 33 px); the 30x30 movement collider was centred on the origin, about one cell above the feet. Fix (`scripts/actor_feet.gd`): every hero, enemy and boss moves on a small box on its drawn feet (hero 24x14, enemy 22x12, boss 44x18), measured from its own frames. The origin stays, so aim, weapons, hits and effects keep their place. Cell lookups (flow field, floor gimmicks, grass, traps) use the feet point; spawns, teleports, crumble rescue and boss blinks place the feet on the target point.
- Y-sort: the world, the arena and its new TallSprites node are Y-sorted. Pillars, blocking props and inner wall faces with floor above them are Sprite2D nodes drawn where the room layers drew them, sorting at their footprint top - 4 px (Arena.SORT_LEAD). This orders every hero and enemy correctly (feet 4..36 px below the origin) and bosses for 2-row blocks. Flat room layers, floor gimmicks and breakables stay under actors (z -1); effects, telegraphs, markers and pickups added to the world are raised above actors, as tree order did before.
- Clutter: only MapKit.BLOCKING_PROPS stop movement (owner split). Small decor pieces 6-7 of every sheet are dark floor fragments that read as tiny pits (the Root screenshot case) and are no longer used; `map.small_props_max` 6 -> 3. A crumbled floor tile now draws the theme's pit art with a dark rim.
- Bosses: phases were working (VERIFIED by 10 real fights per boss with tools/v085b_boss_bot.gd). "Only 3 skills" comes from the design: a Final Boss uses only skills 1-2 for the first 40% of its HP, and a Mini Boss has 3 skills. Bot result (docs/v085b-boss-report.md): all 4 Finals reached P2 and P3 in 10/10 fights, every Mini enraged 10/10, every skill of every boss was cast (lowest: mirror_images 11 casts in 10 fights; each Ultimate exactly once per fight). Added: the skill name above the boss on every cast (`boss.rules.skill_names`, `skill_name_time`), the phase banner now names the phase and also shows on a Mini Boss enrage, and the per-fight log `user://boss_fights.log` with Settings > COPY BOSS LOG (`boss.rules.fight_log` = 1; set 0 for tester builds).
- HUD: GoldLabel and ProgressLabel still had the old dark StyleBoxFlat_hud box from main.tscn, drawn over the Batch 9 plates. Every plate label is now transparent and the gold text starts 8 px after the icon.
- Results: on wide phones (stretch aspect "expand") the viewport is wider than 960 px; the centred panel moved but the title plate, record stamp and boss banner used fixed x. They are now centre-anchored. NEW RUN / PLAY AGAIN use button_primary, BACK TO MENU button_normal (Batch 8).
- Card list for the icon commission: docs/v085b-card-list.md.

## v0.8.5c card icons (0.8.5-alpha.3, approved 2026-11-28)

- Owner approved Batch 14 (`Dungeon10_Batch14_CardIcons_FINAL.zip`, ignored by Git), extracted to `assets/ui/skin/cards/` (26 icons, 96x96).
- `UiIcons` looks in `assets/ui/skin/cards/` first and falls back to the old icon: passives keep `assets/ui/icons/passive_*.png`, the charm falls back to `reward_gold`, the flask to `reward_heal`.
- Passive icons change everywhere they show (level-up cards, shop, Shrine). Each weapon upgrade card shows `card_<weapon>_<level>` on the upgrade picks (also after Rest and the Boss Rush upgrade pick) and in the shop; the weapon icon is the fallback. The Fortune Charm shows `charm`; the shop flask and the Boss Rush heal pick show `flask`. The Rest heal button also shows `flask` (owner, on approval); the HUD flask button keeps `reward_heal`.
- Tests: `tests/v085c_card_icons_test.gd`. Review image: `tools/v085c_review.gd`.
