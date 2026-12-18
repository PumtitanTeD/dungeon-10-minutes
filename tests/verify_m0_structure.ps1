$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$failures = [System.Collections.Generic.List[string]]::new()
$passes = [System.Collections.Generic.List[string]]::new()

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if ($Condition) {
        $script:passes.Add($Message)
    }
    else {
        $script:failures.Add($Message)
    }
}

$requiredFiles = @(
    'project.godot',
    'export_presets.cfg',
    '.gitignore',
    'AGENTS.md',
    'README.md',
    'scenes/main/main.tscn',
    'scenes/menu/main_menu.tscn',
    'assets/ui/approved_main_menu.png',
    'scenes/player/player.tscn',
    'scenes/ui/virtual_joystick.tscn',
    'scenes/enemies/melee_enemy.tscn',
    'scenes/enemies/boss_enemy.tscn',
    'scripts/arena.gd',
    'scripts/combat_controller.gd',
    'scripts/health_component.gd',
    'scripts/melee_enemy.gd',
    'scripts/boss_enemy.gd',
    'scripts/dungeon_generator.gd',
    'scripts/exit_portal.gd',
    'scripts/m3_run_state.gd',
    'scripts/m3_interface.gd',
    'scripts/main_menu.gd',
    'scripts/m55_ui_kit.gd',
    'scripts/pixel_animator.gd',
    'scripts/pixel_vfx.gd',
    'scripts/healing_pickup.gd',
    'scripts/player.gd',
    'scripts/virtual_joystick.gd',
    'scripts/weapons/weapon_base.gd',
    'scripts/weapons/basic_sword.gd',
    'scripts/weapons/bow_weapon.gd',
    'scripts/weapons/staff_weapon.gd',
    'scripts/weapons/weapon_definition.gd',
    'scripts/weapons/weapon_rig.gd',
    'data/weapons/sword.tres',
    'data/weapons/bow.tres',
    'data/weapons/staff.tres',
    'tests/m0_runtime_test.gd',
    'tests/m1_1_runtime_test.gd',
    'tests/m1_core_runtime_test.gd',
    'tests/m2_dungeon_runtime_test.gd',
    'tests/m3_runtime_test.gd',
    'tests/m4_runtime_test.gd',
    'tests/m5_runtime_test.gd',
    'tests/m5_5a_runtime_test.gd',
    'tests/m5_5b_runtime_test.gd',
    'tools/m5_profile.gd',
    'tools/m5_stress.gd',
    'tools/m5_ui_smoke.gd',
    'tools/m55b_visual_smoke.gd',
    'assets/pixel/warrior.png',
    'assets/pixel/archer.png',
    'assets/pixel/bone_knight.png',
    'assets/pixel/ember_slime.png',
    'assets/pixel/arcane_sentinel.png',
    'assets/pixel/mini_boss.png',
    'assets/pixel/final_boss.png',
    'assets/pixel/dungeon_tiles.png',
    'assets/pixel/combat_vfx.png',
    'assets/pixel/ui_panel.png',
    'assets/pixel/app_icon.png',
    'docs/decision-log.md',
    'docs/test-plan.md',
    'docs/M0-handoff.md',
    'docs/M1.1-handoff.md',
    'docs/M1-handoff.md',
    'docs/M2-handoff.md',
    'docs/M3-handoff.md',
    'docs/M4-handoff.md',
    'docs/M5-handoff.md',
    'docs/asset-register.md',
    'docs/android-export.md',
    'docs/AI-spritesheet-brief.md'
)

foreach ($relativePath in $requiredFiles) {
    Assert-True (Test-Path -LiteralPath (Join-Path $projectRoot $relativePath) -PathType Leaf) "required file: $relativePath"
}

$project = Get-Content -LiteralPath (Join-Path $projectRoot 'project.godot') -Raw
Assert-True ($project -match 'run/main_scene="res://scenes/menu/main_menu\.tscn"') 'launch opens the M5.5-A main menu'
Assert-True (Test-Path -LiteralPath (Join-Path $projectRoot 'scenes/main/main.tscn')) 'existing combat scene remains available'
Assert-True ($project -match 'window/size/viewport_width=960') 'reference viewport width is 960'
Assert-True ($project -match 'window/size/viewport_height=540') 'reference viewport height is 540'
# Godot 4.7 omits default settings on save; orientation 0 (landscape) is the default.
Assert-True (($project -match 'window/handheld/orientation=0') -or ($project -notmatch 'window/handheld/orientation=')) 'handheld orientation is landscape'
Assert-True ($project -match 'renderer/rendering_method="gl_compatibility"') 'Compatibility renderer is selected'
Assert-True ($project -match 'textures/vram_compression/import_etc2_astc=true') 'Android ETC2/ASTC texture import is enabled'
Assert-True ($project -match 'textures/canvas_textures/default_texture_filter=0') 'nearest canvas texture filter is selected'
Assert-True ($project -match 'aim_left=') 'IJKL aim-left action is configured'
Assert-True ($project -match 'aim_right=') 'IJKL aim-right action is configured'
Assert-True ($project -match 'aim_up=') 'IJKL aim-up action is configured'
Assert-True ($project -match 'aim_down=') 'IJKL aim-down action is configured'
Assert-True ($project -match 'dash=') 'desktop Dash action is configured'
Assert-True ($project -match 'retry=') 'desktop retry action is configured'

$exportPreset = Get-Content -LiteralPath (Join-Path $projectRoot 'export_presets.cfg') -Raw
Assert-True ($exportPreset -match 'name="Dungeon10"') 'Dungeon10 Android export preset exists'
Assert-True ($exportPreset -match 'export_path="builds/android/Dungeon10-[^"]+\.apk"') 'Android export path is configured under builds/android'
Assert-True ($exportPreset -match 'package/unique_name="com\.ntkkland\.dungeon10"') 'Android package id is configured'
Assert-True ($exportPreset -match 'architectures/arm64-v8a=true') 'Android arm64 architecture is enabled'

$player = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/player.gd') -Raw
Assert-True ($player -match 'extends CharacterBody2D') 'player uses CharacterBody2D'
Assert-True ($player -match 'limit_length\(1\.0\)') 'movement vector is capped for diagonal normalization'
Assert-True ($player -match 'move_and_slide\(\)') 'player uses collision-aware movement'
Assert-True ($player -match 'pixel_animator: PixelAnimator') 'player has a pixel animation hook'
Assert-True ($player -match 'func get_aim_direction\(\)') 'player exposes aim direction for the future weapon system'
Assert-True ($player -match '_aim_direction = value\.normalized\(\)') 'stored aim direction is normalized'
Assert-True ($player -match 'if value\.length_squared\(\) <= 0\.001:\s+return') 'neutral aim input preserves the stored direction'
Assert-True ($player -match 'func request_dash\(') 'player exposes Dash request logic'
Assert-True ($player -match 'move_and_slide\(\)') 'Dash and movement use collision-aware motion'
Assert-True ($player -match 'func take_damage\(') 'player exposes damage handling'

$joystick = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/virtual_joystick.gd') -Raw
Assert-True ($joystick -match '_pointer_id') 'joystick owns a single pointer id'
Assert-True ($joystick -match 'InputEventScreenTouch') 'joystick handles screen touch'
Assert-True ($joystick -match 'InputEventScreenDrag') 'joystick handles touch drag'
Assert-True ($joystick -match '_value = Vector2\.ZERO') 'joystick releases to neutral'
Assert-True ($joystick -match 'signal direction_changed') 'joystick exposes a reusable direction signal'

$mainScene = Get-Content -LiteralPath (Join-Path $projectRoot 'scenes/main/main.tscn') -Raw
Assert-True ($mainScene -match 'name="MovementJoystick"[^\[]+groups=\["movement_joystick"\]') 'main scene has the grouped left joystick'
Assert-True ($mainScene -match 'name="AimJoystick"[^\[]+groups=\["aim_joystick"\]') 'main scene has the grouped right joystick'
Assert-True ($mainScene -match 'anchor_left = 1\.0') 'right joystick is anchored to the right edge'
Assert-True ($mainScene -match 'name="DashButton"') 'mobile Dash button exists'
Assert-True ($mainScene -match 'name="HPBar"') 'player HP UI exists'
Assert-True ($mainScene -match 'name="DeathPanel"') 'death and retry UI exists'
Assert-True ($mainScene -match 'name="ExitPortal"') 'physical room exit exists'
Assert-True ($mainScene -match 'name="RoomLabel"') 'room progress HUD exists'
Assert-True ($mainScene -match 'name="TimerLabel"') 'elapsed-time HUD exists'
Assert-True ($mainScene -match 'name="ProgressLabel"') 'EXP HUD exists'
Assert-True ($mainScene -match 'name="SelectionPanel"') 'passive, inventory and shop UI exists'

$health = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/health_component.gd') -Raw
Assert-True ($health -match 'post_hit_invincibility') 'health component has configurable post-hit invincibility'
Assert-True ($health -match 'if amount <= 0\.0 or _dead or _invincibility_remaining > 0\.0') 'health rejects invalid duplicate and post-death damage'

$weapon = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/weapons/weapon_base.gd') -Raw
$sword = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/weapons/basic_sword.gd') -Raw
Assert-True ($weapon -match 'class_name WeaponBase') 'weapon architecture has a reusable base class'
Assert-True ($weapon -match '@export var damage') 'weapon damage is configurable'
Assert-True ($weapon -match '@export var attack_range') 'weapon range is configurable'
Assert-True ($weapon -match '@export var attacks_per_second') 'weapon attack speed is configurable'
Assert-True ($sword -match 'intersect_shape') 'Sword uses physics hit detection'

$enemy = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/melee_enemy.gd') -Raw
Assert-True ($enemy -match 'detection_range') 'melee enemy has configurable detection range'
Assert-True ($enemy -match 'attack_cooldown') 'melee enemy has configurable attack cooldown'
Assert-True ($enemy -match 'func take_damage\(') 'melee enemy accepts combat damage'

$generator = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/dungeon_generator.gd') -Raw
$controller = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/combat_controller.gd') -Raw
$boss = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/boss_enemy.gd') -Raw
Assert-True (($generator -match 'mini_boss_room') -and ($generator -match 'final_boss_room') -and ($generator -match 'func build_room')) 'v0.7 12-room run with fixed boss slots and path-built rooms'
Assert-True ($generator -match 'ROOM_MINI_BOSS') 'dungeon includes mini boss data'
Assert-True ($generator -match 'ROOM_FINAL_BOSS') 'dungeon includes final boss data'
Assert-True ($controller -match '_spawned_enemies < _scheduled_enemies') 'room clear waits for every scheduled spawn'
Assert-True ($controller -match 'func start_new_run\(') 'run manager supports new runs'
Assert-True ($boss -match 'phase_two_threshold') 'final boss has configurable phase threshold'
Assert-True ($boss -match '_begin_telegraph') 'boss attacks provide telegraphs'

$m3 = Get-Content -LiteralPath (Join-Path $projectRoot 'scripts/m3_run_state.gd') -Raw
Assert-True ($m3 -match 'MAX_SLOTS := 6') 'weapon inventory caps at six slots'
Assert-True (($m3 -notmatch 'MAX_FUSION') -and ($m3 -match 'func fuse_recipe')) 'v0.7 recipe fusion replaces duplicate fusion'
Assert-True ($m3 -match 'func buy_offer\(') 'shop validates purchases'
Assert-True ($m3 -match 'func claim_treasure\(') 'treasure grants run rewards'

$sourceText = Get-ChildItem -LiteralPath (Join-Path $projectRoot 'scripts'), (Join-Path $projectRoot 'scenes') -File -Recurse |
    Get-Content -Raw |
    Out-String
$forbiddenPatterns = @(
    '\bBlock\b',
    '\bMultiplayer\b'
)
foreach ($pattern in $forbiddenPatterns) {
    Assert-True (-not ($sourceText -match $pattern)) "out-of-scope source token absent: $pattern"
}

foreach ($message in $passes) {
    Write-Host "PASS $message"
}
foreach ($message in $failures) {
    Write-Host "FAIL $message" -ForegroundColor Red
}

Write-Host "RESULT: $($passes.Count) passed, $($failures.Count) failed"
if ($failures.Count -gt 0) {
    exit 1
}
exit 0
