# Dungeon 10 Minutes — v0.6.0-beta.1 Beta

- Version: `0.6.0-beta.1` (`versionCode` 14), Android package `com.ntkkland.dungeon10`, arm64-v8a only.
- Installable APK: `builds/android/Dungeon10-Beta-v0.6.0-beta.1.apk` (about 199 MB; generated output, excluded from Git). Export preset: `Dungeon10`.
- Signing: **release-signed** with the owner-managed release key (not the Godot debug keystore). The keystore and its credentials are kept outside the repository and must never be committed, logged or printed.
- Install: transfer the APK to an Android device, permit installation from that source when Android asks, then open Dungeon 10 Minutes. Earlier test builds (M0–M5.x debug APKs, M5.7–M5.12 test APKs and the Final QA APKs) were signed with the Godot debug key. Android will not update those installs to this APK, so uninstall the old build first. Its local settings will be lost. The older `builds/android/Dungeon10-M6-beta.apk` is unsigned, fails `apksigner verify`, and must not be distributed.
- Test: choose Warrior and Archer in separate runs; try both joysticks and Dash, weapons, leveling, Shop/Treasure, bosses, Pause/Resume and New Run. Note the room and character when a problem occurs.

## Known limits

- Character Hurt/Dash/Death and themed enemy/boss art still need owner visual review against the approved concepts.
- The ten-minute typical run target and real-player win/loss rate cannot be inferred from scripted dungeon simulations; collect tester play times before changing balance.
- External Beta feedback is pending. Release signing is done, but no public release is approved.
- APK size is about 199 MB, against about 31 MB for M5.6. Almost all of the growth comes from M5.7/M5.8 animation frames stored as lossless per-frame PNGs. Size reduction is proposed but not yet applied.
- Asset origins and usage notes: [asset register](asset-register.md). No paid samples, plugins or network permission are used by this candidate.

## Tester feedback (copy for 3–5 testers)

- Device / Android version: ____
- Character / run length / result: ____
- Fun `/10`: ____
- Controls `/10`: ____
- Difficulty `/10`: ____
- Visual clarity `/10`: ____
- Bugs (room, steps, expected vs actual): ____
- Suggestions: ____
