# M4 Handoff — Characters, Enemies & Pixel Art

Updated: 2026-10-26

## Delivered

- Warrior (Sword) and Archer (Bow) selectable before each run; either can equip later weapons. New Run returns to character selection.
- Seven 128×768 actor sheets: six states × four directions × four exact 32×32 frames. Animated player, three normal enemy silhouettes, Mini Boss and Final Boss use a common replaceable `PixelAnimator`.
- Tiled floor, walls, door and props retain M2 collision geometry. Pixel slash, arrow, staff, hit, crit and dash effects do not add collision or damage. Boss telegraphs remain clear engine-drawn warnings.
- Nine-slice pixel panels and buttons unify selection, HUD controls, level choice, inventory, shop and result overlays.
- `tools/generate_m4_art.gd` reproducibly generates exact-grid production sheets. The older malformed AI proof stays reference-only. `assets/sprites/m4_art_direction.png` is also reference-only.

## Art direction provenance

- Tool/mode: built-in ImageGen, image generation.
- Prompt: “Create a compact pixel-art direction board for a top-down mobile roguelike, Medieval Fantasy with slight Sci-Fi accents. Show a blue-steel Warrior, green Archer, bone knight, ember slime, arcane sentinel, Mini Boss and Final Boss; slate dungeon floors/walls, bronze doors, cyan magic, sword/arrow/staff effects and dark blue pixel UI. Readable 32×32 sprite silhouettes, crisp pixels, cohesive restrained palette, no lettering.”
- The generated board supplied palette and silhouette direction; exact 32×32 runtime cells were drawn by the local deterministic generator and tested separately.

## Verification

- Godot 4.7.2 editor import and 120-frame bounded headless main-scene run: PASS, no script errors.
- M0–M4 regression: 338/338 PASS (runtime 13 + 35 + 47 + 27 + 54 + 35; structural 127). Ten complete M4 runs alternating heroes and 10 additional route seeds: PASS without softlocks.
- 960×540 Compatibility render: PASS; character select and Archer gameplay frames inspected. Exact actor frame grids and margins validated by M4 runtime suite.
- Android APK: `builds/android/Dungeon10-M4-debug.apk`, 30,696,586 bytes, SHA-256 `D75393B3D7ABC1001C2C944BBC96788C784B23D894322DCEA4EF8BAC6753F75D`. Package `com.ntkkland.dungeon10`, version 6 / `0.4.0-m4`, arm64-v8a, min SDK 24, target SDK 36, v2/v3 signature verified. Godot used locally installed build-tools 35.0.1 for export.
- Device install/launch/Logcat: BLOCKED. `adb devices -l` listed no device after starting its local daemon, and Windows listed no present Android/ADB/Xiaomi device. No phone result is inferred. Physical visuals and gameplay require owner review.

Stop at M4. No M5 work or push.
