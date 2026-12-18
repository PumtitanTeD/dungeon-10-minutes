# M5 Handoff — Optimization & QA

Updated: 2026-10-26

## Changes

- Shared immutable SpriteFrames per actor instead of rebuilding 96 atlas cells for each enemy.
- Clear touch pointers, movement and Dash on focus loss; preserve modal pause on return. Guard deferred room transitions against New Run races. Disable combat after Victory and remove room-local VFX across transitions.
- Hide gameplay controls while modal UI is open so Dash cannot cover Close; restore them on exit.
- Clear the Defeat/Victory overlay when New Run returns to character selection; this bug was observed on the owner's Redmi Note 13 and is covered by retry regression checks.

## Measured desktop profile

Windows, Godot 4.7.2 Compatibility renderer, NVIDIA GTX 1050, 960×540, capped 60 FPS. Each steady scenario ran three seconds under the same profiler; memory is Godot `Performance.MEMORY_STATIC`. FPS is capped and small differences are measurement noise.

| Scenario | Before FPS / frame ms / memory MB | After cache FPS / frame ms / memory MB |
|---|---:|---:|
| Normal combat (3 enemies) | 60.52 / 16.52 / 34.82 | 60.56 / 16.51 / 34.69 |
| Dense combat (20 enemies) | 60.21 / 16.61 / 36.24 | 60.04 / 16.66 / 35.04 |
| Final Boss | 60.07 / 16.65 / 34.74 | 59.50 / 16.81 / 34.88 |
| Inventory / Shop | 60.0 / 16.67 / 34.79–34.93 | 60.0 / 16.67 / 34.93–35.06 |

Dense enemy spawn fell from 10.0 to 1.54 ms and its measured allocation from 1.58 to 0.32 MB. Total frame time remained capped around 16.6 ms; the process monitor varied between repeated short samples, so no sustained CPU improvement is claimed. Both profiles completed 36 seeded run transitions in three seconds. These are desktop measurements, not Android FPS.

## Verification

- M0–M5 regression: 368/368 PASS (runtime 13 + 35 + 47 + 27 + 54 + 35 + 25; structural 132). Twenty complete seeded runs alternating heroes, five defeat/retry cycles, four purchase/reset cycles and four Level Up resolutions: PASS. Godot import, 120-frame bounded runtime and 960×540 UI render: PASS.
- At the owner's direction, the continuous desktop stress was stopped after 600.143 seconds (10 minutes). Ten one-minute samples: 60.00–60.03 FPS; Godot static memory 35.23–35.36 MB (first 35.23, last 35.35); node count 70–97 as rooms changed; 25 complete runs, 149 room cycles and 1,997 transient effects. Output scan found 0 crash/script/error lines. This supports stability over 10 minutes; 30-minute endurance was not performed because the owner shortened that requirement.
- M5 APK `builds/android/Dungeon10-M5-debug.apk`: 30,713,584 bytes, SHA-256 `E3A7D0DE40EFF5DD43EF6370CF2A246B345F44E364DA0ACA3EDDD696400E9A94`. It was built and installed on the authorized Redmi Note 13 (`23129RAA4G`). Package `com.ntkkland.dungeon10`, version 7 / `0.5.0-m5`, arm64-v8a, min SDK 24 / target 36; manifest and v2/v3 signature verified. Launch reached character select and combat in 2400×1080 landscape with art/HUD visible. App Logcat had 0 critical/script errors and crash buffer had 0 game hits. A real phone screenshot exposed Defeat overlapping character selection after New Run; the final fix was built, installed, regression-tested and owner-confirmed working. Device FPS under repeatable combat load remains unmeasured.
- Owner additionally confirmed simultaneous movement/aim/Dash, touch release, and Weapons Close return all pass on the Redmi Note 13. This is physical interaction evidence, separate from automated touch tests.
- Owner confirmed Home/background then return while holding the joystick leaves no stuck movement or Dash and gameplay resumes.

Stop at M5. No push or M6 work.
