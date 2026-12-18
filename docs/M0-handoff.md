# M0 Handoff

Updated: 2026-10-26

## Implemented

- Godot 4/GDScript project foundation at the approved project root.
- 960×540 landscape configuration, Compatibility renderer, responsive canvas stretch, and nearest texture sampling.
- One visually distinct bounded room with four physics walls.
- One noncombat 32×32 engine-drawn `CharacterBody2D` placeholder.
- WASD + arrow input paths, diagonal normalization, velocity-based movement, and collision movement.
- Left virtual joystick with one-pointer ownership, drag handling, neutral release, and mouse fallback for editor checks.
- Minimal `M0 TEST` and control labels; right side kept clear.
- M0 documentation, structural test, ignore rules, and AI art-proof evidence.

## Explicitly deferred

Everything from M1 onward, including right-stick aim, attacks, weapons, Dash, fixed Active Skill, enemies, damage/HP, EXP, rooms/dungeon flow, loot, persistence, bosses, monetization, and online features.

## Current gate status

| Gate item | Status | Reason |
|---|---:|---|
| Project parses/runs on Windows notebook | PASS (automated) | Godot 4.7.2 import and 120-frame headless run exited 0; 960×540 movie frames rendered |
| Keyboard movement and wall collision | PASS | Automated movement/collision checks passed; owner confirmed the real-device wall/corner test |
| Real-phone left joystick | PASS | Owner confirmed drag directions, neutral release, and unrelated second-touch behavior on the phone |
| Debug APK exported | PASS | Godot export exit 0; APK signature, package ID, ABI, SDK metadata, and nonzero size verified |
| Debug APK installed/opened on owner phone | PASS (ADB) | Device authorized; `adb install -r --no-streaming` succeeded and cold launch returned `Status: ok` |
| AI sprite sheet exact grid/import/playback | FAIL / DEFERRED | Generated source dimensions are 1263×1246; correction and animation validation belong to M4 |
| Git/docs without secrets | PASS | Final M0 source/docs/UID files are staged, secret scan and cached diff checks passed, and the owner supplied repository-local author identity |
| Owner says `ผ่าน M0` | PASS | Owner reported all four manual checks passed and requested M0 closure on 2026-10-26 |

## Environment observed

- OS API string: `Microsoft Windows NT 10.0.26300.0` (PowerShell product label reported Windows 10 Home Single Language; WMI details were access denied).
- Godot executable: portable `<path-to-godot-console-exe>`, version `4.7.2.stable.official.ed1daf0bf`; not in PATH/registry.
- Godot export templates: official `4.7.2.stable` templates installed under the current user's Godot application-data directory.
- Java: Temurin OpenJDK `17.0.20.1+1`, user-local at `<path-to-jdk17>`; no Global PATH change.
- Android SDK: user-local at `<path-to-android-sdk>`; Command-line Tools 23.0, Platform-Tools 37.0.1, Build-Tools 35.0.1, Platform 35, CMake 3.10.2, and NDK 28.1.13356709 installed with accepted licenses.
- `adb`: official SDK Platform-Tools `37.0.1-15733141`; device serial `561e64b7`, Xiaomi model `23129RAA4G` (`sapphire`), Android 15 / API 35 authorized as `device`.
- Git: repository-local owner-confirmed author identity configured; global author name/email remain unset.

## Automated evidence

- Structural suite: 45 checks passed, 0 failed; verifies project files, Android preset/package ID/arm64 path, M0 configuration, Gameplay structure, and absence of M1 source tokens.
- Godot import/parse: exit 0 after fixing `Control` coordinate conversion.
- Bounded headless main-scene run: 120 frames, exit 0.
- Runtime suite: main scene/node loading, keyboard action movement, equal diagonal/cardinal distance, wall stop/recovery, one-pointer joystick ownership, unrelated-touch rejection, drag direction, and neutral release all passed.
- Movie Maker render: two 960×540 PNG frames produced with the normal OpenGL Compatibility renderer and visually inspected; arena, player, labels, and left joystick render without clipping. Right side remains free.
- Headless Movie Maker limitation: `--headless --write-movie` crashed the Godot 4.7.2 Dummy Renderer with `Parameter "t" is null` at `texture_2d_get`; normal-renderer verification exited 0.
- Android APK: `builds/android/Dungeon10-M0-debug.apk`, 29,214,394 bytes, SHA-256 `96EC30DA897DF3BD098A1E2427F174D8537404F9113AC397BE03DDD4561823D6`; `apksigner` verified v2/v3 signatures, and `aapt` verified package `com.ntkkland.dungeon10`, arm64-v8a, landscape, min SDK 24, and target SDK 36.
- Real-device deployment: push/install exit 0 (`Success`); cold launch resolved to `com.godot.game.GodotAppLauncher`, returned `Status: ok`, and reached `OnGodotMainLoopStarted`. The process remained alive as PID 31027 and was still the top resumed activity after the follow-up check.
- Real-device display: physical panel 1080×2400; Android override while the app is foreground is 2400×1080 with rotation 1 (landscape).
- Startup log review: no `FATAL EXCEPTION`, AndroidRuntime fatal, Godot `SCRIPT ERROR`, or crash marker. MIUI/Qualcomm vendor-property, frame-prediction, and surface-sync warnings were present but did not terminate the app.
- Consolidated automated result: 58 passed, 0 failed (13 runtime checks plus 45 structural checks).
- Owner manual result: 4 passed, 0 failed on the Android device—landscape/UI, joystick movement and release, unrelated second touch, and four-wall/corner collision behavior.

## Git handoff

The repository is initialized on branch `main`. All legitimate M0 source, documents, assets, runtime tests, and Godot UID sidecars are included in the closure set. `git diff --cached --check` and the secret scan pass. Generated caches, APKs, and build output remain ignored. The owner-confirmed identity is configured only in this repository; global Git identity remains unchanged.

The M0 closure commit uses:

```powershell
git diff --cached --check
git commit -m "chore: complete M0 foundation"
```

## Owner evidence to append

- Godot version/path: `4.7.2.stable.official.ed1daf0bf`; `<path-to-godot-console-exe>`
- Godot import/parse command and exit code: headless editor import at project root; exit 0
- Windows run result: PASS (automated bounded runtime and render)
- Keyboard/collision result: PASS; automated keyboard/collision suite and owner real-device wall/corner check
- APK path/hash: `builds/android/Dungeon10-M0-debug.apk`; `96EC30DA897DF3BD098A1E2427F174D8537404F9113AC397BE03DDD4561823D6`
- Phone model, Android version, and RAM: Xiaomi `23129RAA4G`; Android 15 / API 35; RAM not queried
- `adb devices` authorization result: `561e64b7 device product:sapphire_global model:23129RAA4G device:sapphire`
- Install/open result: PASS via ADB; install `Success`, cold start `Status: ok`, process alive and foreground
- Real-touch joystick result: PASS; drag/release and unrelated second touch confirmed by owner
- Owner art verdict: Feasibility handoff PASS; generated proof remains non-final and deferred for exact-grid correction in M4
- Owner M0 verdict: Manual tests 4/4 PASS; owner requested M0 closure on 2026-10-26

M0 functional acceptance and repository pre-commit validation are complete. This handoff is part of the initial M0 closure commit; M1 has not started.
