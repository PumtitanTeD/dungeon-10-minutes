# M3 Handoff — Roguelike & RPG Systems

Updated: 2026-10-26

## Implemented

- Enemy kills award EXP and run-only Gold exactly once. Level thresholds rise by 12 EXP, three distinct passive choices pause combat, and multiple queued levels resolve before resuming.
- Six equipped slots, independent auto attack cooldowns, main-slot stored aim, and secondary automatic targeting. Sword uses a physics hit shape, Bow a collision ray, and Staff an area blast.
- Common through Divine rarity changes damage by 18% per tier. Two weapons of the same type, rarity and Fusion Level combine into one of the next Fusion Level, capped at 4. Rarity never changes through fusion.
- Room clear grants Gold and exposes a one-time treasure weapon plus Gold and a between-room Shop. Shop offers two weapons, a passive, healing and a Fortune Charm (+10 Gold on subsequent treasure); purchases and slot replacement validate before deduction.
- Enemy healing pickup has a configurable drop rate. Sword marks for 3 seconds when Bow is equipped; Bow gains 50% Mark damage. Staff enables a nonrecursive Bow chain hit at a configurable chance.
- New Run resets EXP, Gold, passives, slots, treasure and shop state. Dungeon remains 5–7 main rooms, with M2 Victory/Defeat and controls preserved.

## Verification

- Godot 4.7.2 import/parse, 120-frame bounded runtime and 960×540 Compatibility render: PASS.
- Full M0–M3 regression: 288 passed, 0 failed (13 + 35 + 47 + 27 + 54 runtime; 112 structural).
- Ten complete seeded M3 simulations (501–510): PASS without softlocks or invalid inventory/Gold state.
- Android Debug APK `builds/android/Dungeon10-M3-debug.apk`: 29,316,947 bytes, SHA-256 `0E161E187F1FDB6984D30289BFD6FE5A4008AD05A7E1A4EC0C18D1388450FD1E`; package `com.ntkkland.dungeon10`, version code 5 / `0.3.0-m3`, arm64-v8a, min SDK 24 / target 36, v2/v3 signature verified.
- Device install/launch/Logcat: PENDING because `adb devices -l` is empty even after a local daemon restart and no Android USB device is present. Physical gameplay and UI review require the owner.

Stop at M3; no final art, Block or M4 systems.
