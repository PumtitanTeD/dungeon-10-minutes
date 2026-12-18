# Android Debug Export — M0 Setup Notes

## Current status

**BUILT AND LAUNCHED / OWNER TOUCH TEST PENDING.** The user-local Android toolchain and official Godot 4.7.2 export templates are installed. The `Android Debug` preset uses package ID `com.ntkkland.dungeon10`, and Godot exported `builds/android/Dungeon10-M0-debug.apk` successfully. Independent `apksigner` and `aapt` validation passed. The APK installed and cold-launched successfully on the authorized Xiaomi `23129RAA4G`; real-touch behavior still requires the owner's physical observation.

Use the version-matched official instructions: <https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html>.

For Godot 4.7 on Windows, the official requirements are OpenJDK 17 and an Android SDK containing Platform-Tools 35.0.0 or later, Build-Tools 35.0.1, Platform 35, Command-line Tools latest, CMake 3.10.2.4988404, and NDK 28.1.13356709. The approved user-local installation satisfies these requirements; no Global PATH was changed.

## Installed local paths

- Java SDK: `<path-to-jdk17>`
- Android SDK: `<path-to-android-sdk>`
- Godot templates: current-user Godot application data, version `4.7.2.stable`
- APK output: `builds/android/Dungeon10-M0-debug.apk` (ignored by Git)

The validated CLI export uses process-local environment variables only:

```powershell
$env:JAVA_HOME = '<path-to-jdk17>'
$env:ANDROID_HOME = '<path-to-android-sdk>'
& '<path-to-godot-console-exe>' --headless --path . --export-debug 'Android Debug' '.\builds\android\Dungeon10-M0-debug.apk'
$LASTEXITCODE
```

The final export exited 0. The APK is 29,214,394 bytes with SHA-256 `96EC30DA897DF3BD098A1E2427F174D8537404F9113AC397BE03DDD4561823D6`. The prebuilt Godot 4.7.2 template reports target SDK 36 and emits a nonfatal fallback notice while using installed Build-Tools 35.0.1.

## Device install and smoke test

1. Enable Developer options and USB debugging on the owner's phone.
2. Connect by USB, unlock the phone, and approve the computer fingerprint prompt.
3. Run `adb devices -l`; the device must say `device`, not `unauthorized` or `offline`.
4. Install the debug APK with `adb install -r .\builds\android\Dungeon10-M0-debug.apk`.
5. Open the app on the phone and confirm landscape orientation, no crash, readable `M0 TEST`, keyboard-independent startup, and a visible left joystick.
6. Drag/release with one finger and test a second unrelated touch on the right half. Verify release stops the player and no touch remains stuck.
7. Record device model, Android version, resolution, RAM, commands, exit codes, and observations in `M0-handoff.md`.

An editor mouse test is useful preliminary evidence but never substitutes for the real Android touch test.
