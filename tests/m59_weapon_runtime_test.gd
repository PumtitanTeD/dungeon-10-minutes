extends SceneTree

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL ", name)


func _run() -> void:
	for kind in ["slash", "bow_shot", "sword_impact", "arrow_impact"]:
		var frames: SpriteFrames = M59WeaponVFX.FRAMES[kind]
		for facing in ["down", "left", "right", "up"]:
			var valid := frames != null and frames.has_animation(facing) and frames.get_frame_count(facing) == 4 and not frames.get_animation_loop(facing)
			if valid:
				var first := frames.get_frame_texture(facing, 0)
				var last := frames.get_frame_texture(facing, 3)
				valid = first.get_size() == last.get_size() and first.get_image().get_pixel(0, 0).a == 0.0 and first.get_image().get_data() != last.get_image().get_data()
			_check(valid, kind + " " + facing)
	var arrow_frames := load("res://assets/pixel/m59/archer_arrow/archer_arrow_frames.tres") as SpriteFrames
	for facing in ["down", "left", "right", "up"]:
		_check(arrow_frames != null and arrow_frames.has_animation(facing) and arrow_frames.get_frame_count(facing) == 4 and arrow_frames.get_animation_loop(facing), "arrow " + facing)
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await process_frame
	scene.selected_character = "warrior"
	scene.start_new_run(5900)
	scene.clear_enemies()
	scene.player.basic_sword.enabled = false
	scene.player.basic_sword.attack(Vector2.LEFT)
	var effects := get_nodes_in_group("room_effects").filter(func(node: Node) -> bool: return node is M59WeaponVFX)
	_check(effects.any(func(node: Node) -> bool: return node.kind == "slash" and node.sprite.animation == "left"), "sword spawns directional slash")
	await create_timer(0.25).timeout
	_check(not is_instance_valid(effects[0]), "slash frees after active swing")
	scene.clear_effects()
	scene.selected_character = "archer"
	scene.start_new_run(5901)
	scene.clear_enemies()
	var bow: BowWeapon
	for child in scene.player.get_children():
		if child is BowWeapon:
			bow = child
			break
	_check(bow != null, "starting bow present")
	if bow != null:
		bow.enabled = false
		bow.attack(Vector2.UP)
		var arrows := get_nodes_in_group("room_effects").filter(func(node: Node) -> bool: return node is ArrowProjectile)
		_check(arrows.size() == 1 and arrows[0]._visual.animation == "up" and arrows[0]._visual.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "real arrow uses directional nearest frames")
		_check(get_nodes_in_group("room_effects").any(func(node: Node) -> bool: return node is M59WeaponVFX and node.kind == "bow_shot" and node.sprite.animation == "up"), "bow muzzle effect synchronizes with projectile spawn")
		scene.clear_effects()
	var impact := M59WeaponVFX.spawn(scene, "arrow_impact", Vector2(400, 250), Vector2.RIGHT)
	_check(impact != null and impact.sprite.animation == "right", "arrow impact directions")
	await create_timer(0.26).timeout
	# v0.8.2: impacts go back to the effect pool after playback (out of the tree).
	_check(not is_instance_valid(impact) or not impact.is_inside_tree(), "impact frees after playback")
	var previous_effects: bool = PixelVFX.effects_enabled
	PixelVFX.effects_enabled = false
	_check(M59WeaponVFX.spawn(scene, "slash", Vector2(400, 250)) == null, "Combat Effects setting also disables new effects")
	PixelVFX.effects_enabled = previous_effects
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
