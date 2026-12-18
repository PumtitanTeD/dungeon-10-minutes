extends SceneTree
## v0.7 art import Batch 2: fusion icons, fusion effects, burn and heal status art.

const TEST_SAVE := "user://v07_art_fusion_test_progress.cfg"
const RECIPE_IDS := ["vinelash_bow", "runeblade", "storm_edge", "chain_blade", "arcane_barrage", "thunder_lash"]
const DIRECTIONS := ["down", "left", "right", "up"]
## kind: [size, frame count, loop, directional]
const SPECS := {
	"vine_arrow": [128, 4, true, true], "rune_wave": [128, 4, true, true], "energy_blade": [128, 4, true, true],
	"rune_burst": [128, 6, false, false], "arcane_burst": [128, 6, false, false],
	"sweep": [256, 6, false, false], "lightning": [Vector2(128, 32), 4, true, false],
	"burn": [64, 4, true, false], "heal": [64, 6, false, false],
}

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var origin := Vector2(480, 270)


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
	_test_resources()
	_test_sources()
	await _test_in_game()
	PixelVFX.effects_enabled = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_resources() -> void:
	for kind in SPECS:
		var spec: Array = SPECS[kind]
		var frames: SpriteFrames = FusionVFX.FRAMES[kind]
		var size: Vector2 = spec[0] if spec[0] is Vector2 else Vector2(spec[0], spec[0])
		var animations: Array = DIRECTIONS if spec[3] else ["default"]
		var ok := frames != null and frames.get_animation_names().size() == animations.size()
		for animation in animations:
			ok = ok and frames.has_animation(animation) and frames.get_frame_count(animation) == spec[1] and frames.get_animation_loop(animation) == spec[2]
			if ok:
				for index in range(spec[1]):
					ok = ok and frames.get_frame_texture(animation, index).get_size() == size
		check(ok, "%s: %d animation(s) x %d frames at %dx%d, loop %s" % [kind, animations.size(), spec[1], size.x, size.y, spec[2]])
	for id in RECIPE_IDS:
		var path := "res://assets/pixel/%s/icon_%s.png" % [id, id]
		var icon := load(path) as Texture2D
		check(icon != null and icon.get_size() == Vector2(32, 32), "%s icon is 32x32 at the reserved path" % id)


func _test_sources() -> void:
	var projectile := FileAccess.get_file_as_string("res://scripts/weapons/effect_projectile.gd")
	check(not projectile.contains("draw_arc(") and not projectile.contains("draw_line("), "effect projectile drawings are removed")
	var burn := FileAccess.get_file_as_string("res://scripts/weapons/burn_effect.gd")
	check(not burn.contains("draw_circle("), "drawn burn circles are removed")
	var fused := FileAccess.get_file_as_string("res://scripts/weapons/fused_weapon.gd")
	check(not fused.contains("TAU, 40") and not fused.contains("_chain_points[index - 1]"), "drawn Chain Blade rings and chain lines are removed")


func effects_of(kind: String) -> Array[AnimatedSprite2D]:
	var result: Array[AnimatedSprite2D] = []
	for node in get_nodes_in_group("room_effects"):
		if node is AnimatedSprite2D and not node.is_queued_for_deletion() and node.sprite_frames == FusionVFX.FRAMES[kind]:
			result.append(node)
	return result


func nodes_of(script_class: String) -> Array[Node]:
	var result: Array[Node] = []
	for node in get_nodes_in_group("room_effects"):
		if node.get_script() != null and node.get_script().get_global_name() == script_class and not node.is_queued_for_deletion():
			result.append(node)
	return result


## Waits until every arrow has hit or expired (frame timing varies in headless runs).
func arrows_landed() -> void:
	for _i in range(120):
		if nodes_of("ArrowProjectile").is_empty():
			return
		await physics_frame


func spawn_enemy(position: Vector2) -> Node2D:
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.visual_type = "stone_golem"
	enemy.move_speed = 0.0
	enemy.attack_damage = 0.0
	enemy.position = position
	scene.add_child(enemy)
	enemy.health.max_health = 5000.0
	enemy.health.reset_health()
	enemy.health.post_hit_invincibility = 0.0
	return enemy


func fused_scene(recipe_id: String) -> FusedWeapon:
	scene.clear_enemies()
	scene.clear_effects()
	scene.m3_interface.force_close()
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	# Phase B rooms can place pillars between the hero and the targets; use the open room.
	scene.arena.apply_room("open", "stone_ruins", 0)
	scene.player.global_position = origin
	var state: M3RunState = scene.progression
	state.slots.clear()
	state.slots.append({"id": 99, "type": recipe_id, "rarity": 0, "fused": true})
	state.loadout_changed.emit()
	var fused: FusedWeapon
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false
		if weapon is FusedWeapon:
			fused = weapon
	return fused


func _test_in_game() -> void:
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	await physics_frames(2)
	PixelVFX.effects_enabled = true

	for id in RECIPE_IDS:
		check(scene.m3_interface._icon_for(id).resource_path == "res://assets/pixel/%s/icon_%s.png" % [id, id], "UI uses the %s icon" % id)

	# Vinelash Bow: the arrow uses the vine art.
	var fused := fused_scene("vinelash_bow")
	fused.attack(Vector2.RIGHT)
	var arrows := nodes_of("ArrowProjectile")
	check(arrows.size() == 1 and arrows[0]._visual.sprite_frames == FusionVFX.FRAMES["vine_arrow"], "Vinelash Bow fires the vine arrow")

	# Arcane Barrage: normal arrow, arcane burst scaled to the blast radius on hit.
	fused = fused_scene("arcane_barrage")
	spawn_enemy(origin + Vector2(90, 0))
	await physics_frames(3)
	fused.attack(Vector2.RIGHT)
	arrows = nodes_of("ArrowProjectile")
	check(arrows.size() == 1 and arrows[0]._visual.sprite_frames != FusionVFX.FRAMES["vine_arrow"], "Arcane Barrage keeps the archer arrow")
	await arrows_landed()
	var bursts := effects_of("arcane_burst")
	var blast := float(fused.param("blast_radius", 50.0))
	check(bursts.size() == 1 and is_equal_approx(bursts[0].scale.x * FusionVFX.BURST_ART_RADIUS["arcane_burst"], blast), "arcane burst plays scaled to the blast radius")

	# Runeblade: rune wave projectile, rune burst on explode.
	fused = fused_scene("runeblade")
	spawn_enemy(origin + Vector2(150, 0))
	await physics_frames(3)
	fused.attack(Vector2.RIGHT)
	var waves := nodes_of("EffectProjectile")
	check(waves.size() == 1 and waves[0]._visual.sprite_frames == FusionVFX.FRAMES["rune_wave"] and waves[0]._visual.animation == &"right", "Runeblade launches the rune wave")
	for _i in range(120):
		if nodes_of("EffectProjectile").is_empty():
			break
		await physics_frame
	bursts = effects_of("rune_burst")
	blast = float(fused.param("blast_radius", 40.0))
	check(bursts.size() == 1 and is_equal_approx(bursts[0].scale.x * FusionVFX.BURST_ART_RADIUS["rune_burst"], blast), "rune burst plays scaled to the blast radius")

	# Storm Edge: three energy blades, each art rotated onto its own direction.
	fused = fused_scene("storm_edge")
	fused.attack(Vector2.RIGHT)
	var blades := nodes_of("EffectProjectile")
	var aligned := blades.size() == int(fused.param("blade_count", 3))
	for blade in blades:
		var art: AnimatedSprite2D = blade._visual
		var base := Vector2.RIGHT.rotated(float(FusionVFX.CARDINAL_ANGLE[String(art.animation)]))
		aligned = aligned and art.sprite_frames == FusionVFX.FRAMES["energy_blade"] and base.rotated(art.rotation).is_equal_approx(blade.direction)
	check(aligned, "Storm Edge blades use energy blade art on their own directions")

	# Chain Blade: sweep on the hero, ring radius = attack_range.
	fused = fused_scene("chain_blade")
	fused.attack(Vector2.RIGHT)
	var sweep: AnimatedSprite2D
	for child in fused.get_children():
		if child is AnimatedSprite2D and child.sprite_frames == FusionVFX.FRAMES["sweep"]:
			sweep = child
	check(sweep != null and sweep.position == Vector2.ZERO and is_equal_approx(sweep.scale.x * FusionVFX.SWEEP_ART_RADIUS, fused.attack_range), "Chain Blade sweep is centred on the hero at attack_range")
	await create_timer(FusedWeapon.FLASH_TIME + 0.15).timeout
	check(not is_instance_valid(sweep) or sweep.is_queued_for_deletion(), "sweep frees after its animation")

	# Thunder Lash: lightning stretched between chain points.
	fused = fused_scene("thunder_lash")
	spawn_enemy(origin + Vector2(80, 0))
	spawn_enemy(origin + Vector2(200, 0))
	spawn_enemy(origin + Vector2(200, 120))
	await physics_frames(3)
	fused.attack(Vector2.RIGHT)
	var bolts := effects_of("lightning")
	var points: Array[Vector2] = fused._chain_points
	var stretched := bolts.size() >= 1 and bolts.size() == points.size() - 1
	for index in range(points.size() - 1):
		var a := points[index]
		var b := points[index + 1]
		var matched := false
		for bolt in bolts:
			matched = matched or (is_equal_approx(bolt.scale.x * FusionVFX.LIGHTNING_ART_LENGTH, a.distance_to(b)) and bolt.global_position.is_equal_approx((a + b) * 0.5))
		stretched = stretched and matched
	if not stretched:
		print("  chain points ", points, " bolts ", bolts.map(func(bolt: AnimatedSprite2D) -> String: return "%s x%.2f" % [bolt.global_position, bolt.scale.x]))
	check(stretched, "lightning is stretched between each pair of chain points")

	# Combat effects off: reach effects stay, bursts and status effects hide.
	PixelVFX.effects_enabled = false
	fused = fused_scene("chain_blade")
	fused.attack(Vector2.RIGHT)
	var sweeps := fused.get_children().filter(func(node: Node) -> bool: return node is AnimatedSprite2D)
	check(sweeps.size() == 1, "sweep stays visible with combat effects off")
	fused = fused_scene("storm_edge")
	fused.attack(Vector2.RIGHT)
	check(nodes_of("EffectProjectile").size() == 3, "projectiles stay visible with combat effects off")
	fused = fused_scene("thunder_lash")
	spawn_enemy(origin + Vector2(80, 0))
	spawn_enemy(origin + Vector2(200, 0))
	await physics_frames(3)
	fused.attack(Vector2.RIGHT)
	check(effects_of("lightning").size() >= 1, "lightning stays visible with combat effects off")
	fused = fused_scene("arcane_barrage")
	spawn_enemy(origin + Vector2(90, 0))
	await physics_frames(3)
	fused.attack(Vector2.RIGHT)
	await arrows_landed()
	check(nodes_of("ArrowProjectile").is_empty() and effects_of("arcane_burst").is_empty(), "bursts hide with combat effects off")
	PixelVFX.effects_enabled = true

	# Burn: looping flame above the enemy; hidden with effects off.
	scene.clear_enemies()
	var burning := spawn_enemy(origin + Vector2(100, 0))
	var burn := BurnEffect.apply(burning, scene.player, 1.0, 2.0, 0.5)
	var flame: AnimatedSprite2D = burn._visual
	check(flame != null and flame.sprite_frames == FusionVFX.FRAMES["burn"] and flame.is_playing() and flame.position.y < 0.0, "burn plays above the enemy")
	PixelVFX.effects_enabled = false
	await physics_frames(2)
	check(not flame.visible, "burn hides with combat effects off")
	PixelVFX.effects_enabled = true
	await physics_frames(2)
	check(flame.visible, "burn shows again with combat effects on")

	# Heal: plays on lifesteal and on regen ticks, once at a time; follows the setting.
	var player: Node2D = scene.player
	player.health.take_damage(30.0)
	var target := spawn_enemy(origin + Vector2(60, 0))
	player.apply_weapon_damage(target, 10.0, "sword", 0.5)
	var heal := player.get_node_or_null(FusionVFX.HEAL_NODE) as AnimatedSprite2D
	check(heal != null and heal.sprite_frames == FusionVFX.FRAMES["heal"], "lifesteal plays the heal effect")
	player.apply_weapon_damage(target, 10.0, "sword", 0.5)
	var heals := player.get_children().filter(func(node: Node) -> bool: return node is AnimatedSprite2D and node.sprite_frames == FusionVFX.FRAMES["heal"])
	check(heals.size() == 1, "heal effect does not stack")
	await create_timer(0.7).timeout
	check(player.get_node_or_null(FusionVFX.HEAL_NODE) == null, "heal effect frees after 6 frames")
	PixelVFX.effects_enabled = false
	player.apply_weapon_damage(target, 10.0, "sword", 0.5)
	check(player.get_node_or_null(FusionVFX.HEAL_NODE) == null, "heal hides with combat effects off")
	PixelVFX.effects_enabled = true
	scene.clear_enemies()
	scene.run_state = "select"
	scene.select_character("vine_warden")
	scene.clear_enemies()
	scene.player.health.take_damage(30.0)
	scene.player._process_regen(3.1)
	check(scene.player.get_node_or_null(FusionVFX.HEAL_NODE) != null, "regen tick plays the heal effect")
	scene.clear_enemies()
