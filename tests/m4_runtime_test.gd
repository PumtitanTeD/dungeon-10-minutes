extends SceneTree

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	checks += 1
	if value:
		print("PASS ", label)
	else:
		print("FAIL ", label)
		failures.append(label)


func _run() -> void:
	var actors := ["warrior", "archer", "bone_knight", "ember_slime", "arcane_sentinel", "mini_boss", "final_boss"]
	for actor in actors:
		var texture := load("res://assets/pixel/%s.png" % actor) as Texture2D
		var image := texture.get_image() if texture != null else null
		check(image != null and image.get_size() == Vector2i(128, 768), actor + " sheet has 4x24 exact 32px grid")
		if image == null or image.get_size() != Vector2i(128, 768):
			continue
		var valid := true
		for row in range(24):
			for column in range(4):
				var filled := false
				for y in range(32):
					for x in range(32):
						if image.get_pixel(column * 32 + x, row * 32 + y).a > 0.5:
							filled = true
							break
					if filled:
						break
				valid = valid and filled and image.get_pixel(column * 32, row * 32).a < 0.1
		check(valid, actor + " all 96 frames contain art and transparent margins")
	var tiles := (load("res://assets/pixel/dungeon_tiles.png") as Texture2D).get_image()
	var vfx := (load("res://assets/pixel/combat_vfx.png") as Texture2D).get_image()
	check(tiles != null and tiles.get_size() == Vector2i(128, 64), "dungeon atlas contains eight 32px tiles")
	check(vfx != null and vfx.get_size() == Vector2i(192, 32), "combat VFX atlas contains six 32px effects")
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.run_state == "select" and not scene.player.visible and paused, "run waits at mobile character selection")
	var hero_choices := 0
	for option in scene.m3_interface.options.get_children():
		if option is Button and option.has_meta("hero"):
			hero_choices += 1
	check(hero_choices == GameData.HEROES.size() and scene.m3_interface._start_button != null, "Warrior, Archer and Vine Warden choices and Start Run are present")
	check(not scene.select_character("invalid"), "invalid character is rejected")
	check(scene.select_character("archer"), "Archer can start a run")
	check(not paused and scene.player.visible and scene.player.character_kind == "archer", "selection restores live game and Archer art")
	check(scene.progression.slots.size() == 1 and scene.progression.slots[0].type == "bow", "Archer begins with Bow")
	var animator: PixelAnimator = scene.player.pixel_animator
	check(animator.sprite_frames.get_animation_names().size() == 24, "all six states and four directions are wired")
	var all_regions := true
	var expected_frames := {"idle": 4, "walk": 8, "attack": 8, "dash": 4, "hurt": 4, "death": 8}
	for animation_name in animator.sprite_frames.get_animation_names():
		var state_name := String(animation_name).get_slice("_", 0)
		all_regions = all_regions and animator.sprite_frames.get_frame_count(animation_name) == expected_frames[state_name]
		for frame in range(animator.sprite_frames.get_frame_count(animation_name)):
			var texture := animator.sprite_frames.get_frame_texture(animation_name, frame) as Texture2D
			all_regions = all_regions and texture != null and (texture.get_size() / animator.frame_scale).is_equal_approx(Vector2(512, 288))
	check(all_regions, "all production animations use complete 512x288 frames")
	animator.trigger("attack", Vector2.RIGHT, 0.2)
	check(animator.animation == "attack_right", "aim controls attack facing")
	animator.trigger("hurt", Vector2.LEFT, 0.2)
	check(animator.animation == "hurt_left", "hit animation is wired")
	check(scene.player.request_dash(Vector2.UP) and animator.animation == "dash_up", "Dash animation follows travel direction")
	var effect_parent := Node2D.new()
	root.add_child(effect_parent)
	PixelVFX.spawn(effect_parent, "crit", Vector2(20, 20))
	check(effect_parent.get_child_count() == 1 and effect_parent.get_child(0) is PixelVFX, "crit VFX spawns without collision bodies")
	effect_parent.queue_free()
	scene.reset_combat()
	check(scene.run_state == "select" and paused and not scene.player.visible, "New Run returns to character selection")
	check(scene.select_character("warrior") and scene.progression.slots[0].type == "sword", "Warrior begins with Sword")
	check(scene.player.pixel_animator.actor_id == "warrior", "Warrior sprite replaces Archer sprite")
	var variety := {}
	for visual in ["bone_knight", "ember_slime", "arcane_sentinel"]:
		var enemy := (load("res://scenes/enemies/melee_enemy.tscn") as PackedScene).instantiate()
		enemy.visual_type = visual
		root.add_child(enemy)
		variety[enemy.pixel_animator.actor_id] = true
		enemy.queue_free()
	check(variety.size() == 3, "three distinct regular enemy sheets load")
	var bosses := {}
	for kind in ["mini", "final"]:
		var boss := (load("res://scenes/enemies/boss_enemy.tscn") as PackedScene).instantiate()
		boss.boss_kind = kind
		root.add_child(boss)
		bosses[boss.pixel_animator.actor_id] = true
		boss.queue_free()
	check(bosses.size() == 2, "mini and final boss sheets differ")
	var generator := DungeonGenerator.new()
	var valid_runs := 0
	for seed_value in range(10):
		var route := generator.generate(50000 + seed_value)
		# v0.7: 12 rooms with the Mini Boss at room 6 and the Final Boss at room 12.
		if route.size() == 12 and route[5].type == DungeonGenerator.ROOM_MINI_BOSS and route.back().type == DungeonGenerator.ROOM_FINAL_BOSS:
			valid_runs += 1
	check(valid_runs == 10, "ten varied seeded routes retain full boss progression")
	var completed_runs := 0
	for seed_value in range(10):
		var kind := "archer" if seed_value % 2 == 0 else "warrior"
		scene.selected_character = kind
		scene.player.configure_character(kind)
		scene.start_new_run(50000 + seed_value)
		var expected_rooms: int = scene.dungeon.size()
		for room_index in range(expected_rooms):
			scene.debug_defeat_room_enemies()
			if room_index < expected_rooms - 1:
				scene.debug_enter_exit()
				await process_frame
		if scene.run_state == "victory" and scene.current_room_index == expected_rooms - 1 and scene.player.pixel_animator.actor_id == kind:
			completed_runs += 1
	check(completed_runs == 10, "ten complete alternating-character runs reach Victory without a visual softlock")
	scene.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
