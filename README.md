# Dungeon 10 Minutes

A Godot 4 / GDScript, offline, Android-first dungeon survival game (English and Thai). Pick a hero, clear rooms, take upgrade cards and weapons, fuse weapons, and beat the bosses.

**Current version:** 0.8.5-alpha.3 (`versionCode` 36). This is an alpha.

## About this repository

This repository contains the **source code only**: GDScript, scenes, data resources, the tuning config, localization strings, tests, balance tools and documentation.

- **Art and audio are not included.** All game art and audio (sprites, UI skin, backgrounds, sound) were generated with AI tools by the author and are withheld from this repository. The UI font is a third-party open-font (see `docs/asset-register.md`) and is not included either. The scenes and scripts expect them under `assets/`, so the project will not render correctly, and the tests that load art will fail, until you supply your own assets with the same paths (see `docs/asset-register.md` and `assets/` layout below).
- No signing keys, export credentials or build output are included in the source tree. The signed alpha APK (which contains the AI-generated art and audio, not covered by the MIT License) is published separately on the [Releases](../../releases) page.
- Version history of every release is in [docs/version-history.md](docs/version-history.md).


## Open and run

1. Install a stable regular (non-.NET) Godot 4 build.
2. Open Godot Project Manager and import this folder's `project.godot`.
3. Run the project with **F5**. The launch scene is `scenes/menu/main_menu.tscn`; `scenes/main/main.tscn` remains the combat scene.

The validated portable engine is Godot `4.7.2.stable.official.ed1daf0bf`.

## Controls

- PC movement: `WASD` or arrow keys.
- PC aim: `IJKL`; releasing the keys preserves the last valid aim direction.
- PC Dash: `Space`; start a new run: `R`.
- Touch movement: left virtual joystick; release stops movement.
- Touch aim: right virtual joystick; release centers the stick but preserves aim.
- Touch Dash: separate `DASH` button between the center and right joystick.
- Press **PLAY**, select Warrior (Sword) or Archer (Bow), then press **START RUN**. The main weapon attacks automatically toward stored aim; either hero can obtain other weapons.
- Tap **WEAPONS** to inspect slots, set the main aimed weapon or fuse matching duplicates. Shop and Treasure appear after clearing a room; both keep the main room count unchanged.

## Phone test path

The Android export preset `Dungeon10` targets package `com.ntkkland.dungeon10`, version `0.8.5-alpha.3`, `versionCode` 36, arm64-v8a only. The signed alpha APK is a generated output (`builds/android/`, ignored by Git); it is attached to the GitHub Release [v0.8.5-alpha.3](../../releases/tag/v0.8.5-alpha.3), not stored in the source tree. Progress between runs is saved to `user://progress.cfg` (version 2: coins, unlocks, stash, per-mode stats and run results; version 1 saves are migrated on first load); settings stay in `user://menu_settings.cfg`. The release keystore and its credentials stay outside the repository and must never be committed or printed. Install and tester notes are in [docs/M6-beta.md](docs/M6-beta.md). Desktop checks do not replace owner phone review.

## Languages

The game is in English and Thai. All player-visible text lives in `localization/strings.csv` (columns `keys,en,th`); data resources and code store keys such as `weapon.whip.name`, never display text. Text with numbers uses placeholders like `{gold}`. Godot generates `localization/strings.*.translation` on import (ignored by Git). The first launch shows a language picker, then the intro story; the choice is saved as `general/language` in `user://menu_settings.cfg` and can be changed in Settings at any time. The UI font is Noto Sans Thai Looped (OFL, see `docs/asset-register.md`). Story text keys are listed in `data/story/story_text.tres`; intro panel art is `assets/story/intro_01.png` … `intro_05.png` (a missing file shows a dark placeholder).

## Repository layout

```text
assets/
  placeholders/       Reserved for reviewed M0 placeholders
  sprites/ai_proof/   Original AI art-proof evidence only
  pixel/              Exact-grid 32×32 production sprites, tiles, VFX and UI panel
docs/                  Decisions, test plan, export notes, and handoff
data/weapons/          Configurable Sword, Bow and Staff definitions
scenes/main/           Dungeon arena, HUD and choice/shop/character panels
scenes/enemies/        Animated melee enemies and bosses
scenes/player/         Animated CharacterBody2D
scenes/ui/             Reusable virtual joystick
scripts/               Run, combat, weapon, progression and UI components
tests/                 M0–M6 runtime and structural verification
tools/                 Pixel art generator, render smoke, profiler and stress runner
```

## Local structural check

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\verify_m0_structure.ps1
```

With the detected portable Godot build, the runtime suite can be run as follows:

```powershell
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m0_runtime_test.gd
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m1_1_runtime_test.gd
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m1_core_runtime_test.gd
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m2_dungeon_runtime_test.gd
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m3_runtime_test.gd
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m4_runtime_test.gd
& '<path-to-godot-console-exe>' --headless --path . --script .\tests\m5_runtime_test.gd
```

Run every `tests/*_runtime_test.gd` suite the same way, including the M5.5, M5.6–M5.9, Final QA and `m6_release_runtime_test.gd` suites (the release suite checks version 0.6.0-beta.1 / code 14). These checks validate state and regressions. They are not substitutes for real-phone gameplay testing.

## Project references

- `Dungeon10_GDD_v0.2.md`
- `Dungeon10_Milestone_Plan_v0.3.md`
- `Dungeon10_Codex_M0_Prompt_v1.1.md`

Begin each remaining v0.7 phase only after the owner approves it. New phase suites: `tests/v07_phase2_test.gd`, `tests/v07_phase3_test.gd`, `tests/v07_phaseB_test.gd`, `tests/v07_art_vine_whip_test.gd`, `tests/v07_art_fusion_test.gd`, `tests/v07_art_pits_test.gd`, `tests/v07_art_ui_test.gd`, `tests/v07_intro_test.gd`, `tests/v07_localization_test.gd`, `tests/v07_layout_test.gd`, `tests/v07_pacing_test.gd`; v0.8: `tests/v08_modes_test.gd`, `tests/v08_progress_test.gd`, `tests/v08_ui_test.gd`; v0.8.1: `tests/v081_feel_test.gd`, `tests/v081_tuning_test.gd`, `tests/v081_ui_anim_test.gd`. v0.8 review images (run without `--headless`): `--script res://tools/v08_review.gd`; v0.8.1 review frames (level-up freeze, room clear, card stagger): `--script res://tools/v081_review.gd`. UI skin: suite `tests/v082_ui_skin_test.gd` (its pixel-exact 9-slice checks run only without `--headless`); review images in EN and TH plus a 9-slice stress sheet: `--script res://tools/v082_skin_review.gd`. v0.8.2 difficulty suites: `tests/v082_clock_test.gd`, `tests/v082_spawns_test.gd`, `tests/v082_ai_test.gd`, `tests/v082_heal_loot_grade_test.gd`, `tests/v082_hud_test.gd`; review images (run without `--headless`): `--script res://tools/v082_review.gd`; 40-enemy fps log (without `--headless`): `--script res://tools/v082_perf_log.gd`; balance bot (headless, report only): `--script res://tools/v082_balance_bot.gd`. v0.8.2b feedback pass suites: `tests/v082b_feel_test.gd` (reward fallbacks, low HP, dash, stick, level-up freeze, combat numbers, spawn safety, Divine, HUD row) and `tests/v082b_path_test.gd` (enemy counts, Hardcore ramp, shop, Event cooldown, Room Twists, skulls); review images in EN and TH (run without `--headless`): `--script res://tools/v082b_review.gd` (output `builds/v082b-review/`). Tests use `user://test_progress.cfg` automatically and never touch the real save. Balance audit (model estimate, 200 seeded runs): `--script res://tools/m6_balance_audit.gd`.

## License

The source code is released under the [MIT License](LICENSE). The AI-generated game art and audio are not part of this repository and are not covered by that license.
