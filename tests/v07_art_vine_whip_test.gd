extends SceneTree
## v0.7 art import: Vine Warden production frames and Vine Whip strike / impact / icon.

const TEST_SAVE := "user://v07_art_vine_whip_test_progress.cfg"
const VINE_PATH := "res://assets/pixel/m58/vine_warden/vine_warden_sprite_frames.tres"
## v0.8.3b: the game plays the cropped, downscaled runtime copy of the approved art.
const VINE_RUNTIME := "res://assets/pixel/runtime/vine_warden/frames.tres"
const WARRIOR_PATH := "res://assets/pixel/m58/warrior/warrior_sprite_frames.tres"
const DIRECTIONS := ["down", "left", "right", "up"]

var failures: Array[String] = []
var checks := 0
var scene: Node2D


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func physics_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.set_coins_for_test(500)
	MetaProgress.buy("hero_vine_warden")
	_test_vine_frames()
	_test_vine_hero_data()
	_test_whip_resources()
	await _test_in_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_vine_frames() -> void:
	var vine := load(VINE_PATH) as SpriteFrames
	var warrior := load(WARRIOR_PATH) as SpriteFrames
	check(vine != null and vine.get_animation_names().size() == 24, "Vine Warden SpriteFrames has 24 animations")
	if vine == null:
		return
	var total := 0
	var same_layout := true
	var all_sized := true
	var own_paths := true
	for animation in warrior.get_animation_names():
		if not vine.has_animation(animation):
			same_layout = false
			continue
		var count := vine.get_frame_count(animation)
		total += count
		same_layout = same_layout and count == warrior.get_frame_count(animation)
		same_layout = same_layout and is_equal_approx(vine.get_animation_speed(animation), warrior.get_animation_speed(animation))
		same_layout = same_layout and vine.get_animation_loop(animation) == warrior.get_animation_loop(animation)
		for index in range(count):
			var texture := vine.get_frame_texture(animation, index)
			all_sized = all_sized and texture != null and texture.get_size() == Vector2(512, 288)
			own_paths = own_paths and texture != null and texture.resource_path.begins_with("res://assets/pixel/m58/vine_warden/frames/")
	check(total == 144, "Vine Warden has 144 frames")
	check(same_layout, "Vine Warden frame counts, speeds and loops match the Warrior")
	check(all_sized, "every Vine Warden frame is 512x288")
	check(own_paths, "Vine Warden frames come from assets/pixel/m58/vine_warden")
	check(PixelAnimator.SOURCE_FRAMES["vine_warden"] == VINE_PATH and PixelAnimator.PRODUCTION_FRAMES["vine_warden"] == VINE_RUNTIME, "PixelAnimator points at the m58 Vine Warden art")


func _test_vine_hero_data() -> void:
	var hero := GameData.hero("vine_warden")
	check(hero.art_path == VINE_RUNTIME and hero.uses_dedicated_art(), "Vine Warden uses dedicated art")
	check(hero.visual_actor() == "vine_warden", "Vine Warden no longer borrows the Warrior sprite")
	check(hero.visual_tint() == Color.WHITE, "green placeholder tint is gone")


func _test_whip_resources() -> void:
	var strike := load("res://assets/pixel/whip/whip_strike/whip_strike_frames.tres") as SpriteFrames
	var impact := load("res://assets/pixel/whip/whip_impact/whip_impact_frames.tres") as SpriteFrames
	for pair in [[strike, 256, "strike"], [impact, 128, "impact"]]:
		var frames: SpriteFrames = pair[0]
		var ok := frames != null and frames.get_animation_names().size() == 4
		if ok:
			for direction in DIRECTIONS:
				ok = ok and frames.has_animation(direction) and frames.get_frame_count(direction) == 4 and not frames.get_animation_loop(direction)
				for index in range(frames.get_frame_count(direction)):
					ok = ok and frames.get_frame_texture(direction, index).get_size() == Vector2(pair[1], pair[1])
		check(ok, "whip %s has 4 directions x 4 frames at %dx%d" % [pair[2], pair[1], pair[1]])
	var icon := load("res://assets/pixel/whip/icon_whip.png") as Texture2D
	check(icon != null and icon.get_size() == Vector2(32, 32), "whip icon is 32x32 at the reserved path")
	check(M59WeaponVFX.FRAMES.has("whip_impact"), "whip impact is registered in M59WeaponVFX")
	var source := FileAccess.get_file_as_string("res://scripts/weapons/whip_weapon.gd")
	check(not source.contains("draw_line("), "drawn green whip line is removed")


func _test_in_game() -> void:
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	await physics_frames(2)
	PixelVFX.effects_enabled = true

	# Player and UI use the Vine Warden art with the Warrior's scale.
	var warrior_scale: Vector2 = scene.player.pixel_animator.art_scale
	scene.run_state = "select"
	check(scene.select_character("vine_warden"), "Vine Warden can start a run")
	scene.clear_enemies()
	# Phase B rooms can place pillars on the strike line; use the open room.
	scene.arena.apply_room("open", "stone_ruins", 0)
	var animator: PixelAnimator = scene.player.pixel_animator
	check(animator.sprite_frames == load(VINE_RUNTIME) and animator.actor_id == "vine_warden", "player plays Vine Warden frames")
	check(animator.self_modulate == Color.WHITE and animator.art_scale == warrior_scale, "player sprite is untinted at the Warrior scale")
	check(scene.m3_interface._hero_frames("vine_warden") == load(VINE_RUNTIME), "character art in the UI is the Vine Warden")
	check(scene.m3_interface._icon_for("whip").resource_path == "res://assets/pixel/whip/icon_whip.png", "UI uses the whip icon")

	scene.player.global_position = Vector2(480, 270)
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false
	var whip: WhipWeapon
	for weapon in scene.player.weapon_rig.equipped_weapons():
		if weapon is WhipWeapon:
			whip = weapon
	check(whip != null, "Vine Warden holds a whip")
	if whip == null:
		return

	# Strike art: one sprite at the handle, tip at attack_range.
	whip.attack(Vector2.RIGHT)
	var strikes := whip.active_strikes()
	check(strikes.size() == 1 and strikes[0].animation == &"right" and strikes[0].position == Vector2.ZERO, "whip strike plays the right frames at the handle")
	check(strikes.size() == 1 and is_equal_approx(strikes[0].scale.x * WhipWeapon.ART_REACH, whip.attack_range), "strike tip reaches attack_range")
	check(strikes.size() == 1 and is_zero_approx(strikes[0].rotation), "cardinal strike is not rotated")

	# Diagonal aim picks a cardinal set and rotates it onto the hit line.
	var diagonal := Vector2(1.0, 0.6).normalized()
	whip.reset_weapon()
	whip.attack(diagonal)
	strikes = whip.active_strikes()
	var cardinal: Vector2 = WhipWeapon.CARDINALS[String(strikes[0].animation)] if strikes.size() == 1 else Vector2.ZERO
	check(strikes.size() == 1 and cardinal.rotated(strikes[0].rotation).is_equal_approx(diagonal), "diagonal strike is rotated onto the aim line")
	check(strikes.size() == 1 and absf(strikes[0].rotation) <= PI / 4.0 + 0.001, "rotation stays within 45 degrees of the drawn direction")

	# Strike clears after flash_time.
	await create_timer(whip.flash_time + 0.15).timeout
	check(whip.active_strikes().is_empty(), "strike sprite frees after its animation")

	# Hit spawns whip impact.
	var origin := Vector2(480, 270)
	var enemies: Array[Node2D] = []
	for offset in [50, 80, 110]:
		var enemy: Node2D = scene.enemy_scene.instantiate()
		enemy.visual_type = "stone_golem"
		enemy.move_speed = 0.0
		enemy.attack_damage = 0.0
		enemy.position = origin + Vector2(offset, 0)
		scene.add_child(enemy)
		enemy.health.max_health = 5000.0
		enemy.health.reset_health()
		enemies.append(enemy)
	await physics_frames(3)
	scene.clear_effects()
	whip.reset_weapon()
	whip.attack(Vector2.RIGHT)
	var impacts := 0
	for node in get_nodes_in_group("room_effects"):
		if node is M59WeaponVFX and node.kind == "whip_impact":
			impacts += 1
	check(impacts >= 1, "whip hits play whip impact")

	# Lv5 front + back plays two strikes.
	var state: M3RunState = scene.progression
	for _i in range(4):
		state.apply_upgrade("whip")
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false
		if weapon is WhipWeapon:
			whip = weapon
	whip.reset_weapon()
	whip.attack(Vector2.LEFT)
	strikes = whip.active_strikes()
	var names := []
	for sprite in strikes:
		names.append(String(sprite.animation))
	names.sort()
	check(whip.front_back and names == ["left", "right"], "Lv5 front and back plays two strikes")
	scene.clear_enemies()
