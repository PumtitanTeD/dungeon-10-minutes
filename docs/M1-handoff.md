# M1 Handoff — Core Combat

Updated: 2026-10-26

## Implemented

- Configurable automatic Basic Sword that follows persistent right-stick/IJKL aim, uses physics hit detection, applies damage, shows a temporary swing, and does not stop movement.
- Reusable weapon base prepared for later weapon types without adding M2/M3 content.
- Reusable health with maximum HP, damage, death, post-hit invincibility, duplicate/post-death rejection, hit feedback, player HP bar, death panel, and retry/reset.
- Directional Dash using current movement or last movement facing, with configurable distance/speed/cooldown, Space fallback, mobile button, and wall collision.
- One placeholder melee enemy with detection, chase, close-range cooldown attack, health bar, hit feedback, and death.
- Three-enemy test wave with safe fixed spawns, automatic repeat after clear, and manual `R` reset.
- Death/retry clears joystick ownership and touch movement; Dash button does not overlap either joystick.

## Scope guard

No Block, M2 rooms, dungeon generation, EXP, leveling, passive choices, loot, inventory, bosses, final character art, monetization, save progression, or online features were added.

## Automated evidence

- Godot `4.7.2.stable.official.ed1daf0bf` import/parse and bounded combat run: exit 0.
- Complete automated regression: 176 passed, 0 failed (13 M0 runtime + 35 M1.1 pointer/aim + 47 M1 Core integration + 81 structural).
- M1 Core integration covers auto attack/cooldown/aim/hit query, configurable health and invincibility, death/retry, enemy chase/attack/death, Dash direction/distance/cooldown/wall, simultaneous joystick ownership with Dash, reset input cleanup, and safe arena spawning.
- Compatibility render at 960x540 visually shows three enemies, HP UI, aim/swing indicator, non-overlapping dual joysticks, and separate Dash button.

## Android APK

- Path: `builds/android/Dungeon10-M1-debug.apk`
- Size: 29,248,561 bytes
- SHA-256: `E6FB8A6B0216B39C0870F7CBCC6172599897375791152F8E1ED12C47060AAF1A`
- Package: `com.ntkkland.dungeon10`, version code 3, version `0.1.2-m1`, arm64-v8a, min SDK 24, target SDK 36, landscape.
- Godot export exit 0; independent v2/v3 signature and manifest checks passed.
- Install/launch/Logcat: pending because the previously authorized phone disappeared from `adb devices -l` after the ADB daemon restarted. No physical M1 gameplay PASS is claimed.

## Owner phone checklist

1. Move and aim in different directions while the Sword attacks automatically.
2. Confirm enemies chase, damage HP with a brief safe interval, take Sword hits, and die.
3. Dash while moving and while stationary; confirm cooldown and that walls stop the Dash.
4. Lose all HP, confirm movement stops, then retry and confirm inputs/HP/enemies reset.
5. Use both sticks plus Dash and an unrelated third touch; confirm no pointer sticks or controls overlap.

Stop after M1 and wait for owner review. Do not begin M2.
