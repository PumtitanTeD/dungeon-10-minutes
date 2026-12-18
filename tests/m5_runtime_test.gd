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


func _frames(count: int) -> void:
	for index in range(count):
		await process_frame


func _run() -> void:
	var scene := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(2)
	check(scene.run_state == "select" and not scene.player.is_combat_active(), "selection disables combat")
	check(scene.select_character("archer") and scene.player.is_combat_active(), "Archer selection restores combat")
	var sprite_a := PixelAnimator.new()
	var sprite_b := PixelAnimator.new()
	root.add_child(sprite_a)
	root.add_child(sprite_b)
	sprite_a.configure("ember_slime")
	sprite_b.configure("ember_slime")
	check(sprite_a.sprite_frames == sprite_b.sprite_frames, "same actor reuses one immutable animation resource")
	sprite_a.queue_free()
	sprite_b.queue_free()
	var left := scene.get_node("UI/Overlay/MovementJoystick")
	var right := scene.get_node("UI/Overlay/AimJoystick")
	left._pointer_id = 3
	left._value = Vector2.RIGHT
	right._pointer_id = 4
	right._value = Vector2.UP
	scene.player._touch_vector = Vector2.RIGHT
	scene.player._dash_remaining = 30.0
	scene._notification(scene.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(paused and left._pointer_id == -1 and right._pointer_id == -1, "focus loss pauses and releases both touch pointers")
	check(scene.player._touch_vector == Vector2.ZERO and scene.player._dash_remaining == 0.0, "focus loss clears movement and interrupted Dash")
	scene._notification(scene.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not paused and scene.run_state in ["spawning", "combat"], "focus return resumes active gameplay")
	scene.m3_interface.show_inventory()
	check(not scene.dash_button.visible and scene.m3_interface.close_button.visible, "modal hides Dash and keeps Close reachable")
	scene._notification(scene.NOTIFICATION_APPLICATION_PAUSED)
	scene._notification(scene.NOTIFICATION_APPLICATION_RESUMED)
	check(paused and scene.m3_interface.mode == "inventory", "app resume preserves an open modal pause")
	scene.m3_interface.force_close()
	var effect_count_before := get_nodes_in_group("room_effects").size()
	PixelVFX.spawn(scene, "dash", scene.player.position)
	check(get_nodes_in_group("room_effects").size() == effect_count_before + 1, "combat effect is tracked as room local")
	var old_effect: Node = get_nodes_in_group("room_effects").back()
	scene._enter_current_room()
	await process_frame
	check(not is_instance_valid(old_effect), "room transition removes its preexisting combat effect")
	scene.debug_defeat_room_enemies()
	scene.debug_enter_exit()
	var old_token: int = scene._transition_token
	scene.start_new_run(99110)
	scene._finish_room_transition(old_token)
	await process_frame
	check(scene.run_seed == 99110 and scene.current_room_index == 0 and scene.run_state == "spawning", "deferred old transition cannot alter a fresh run")
	scene._finish_run(true)
	check(scene.run_state == "victory" and not scene.player.is_combat_active(), "Victory stops player and weapon combat")
	check(not scene.player.request_dash(Vector2.RIGHT) and not scene.player.take_damage(10.0), "Victory rejects Dash and late damage")
	scene.reset_combat()
	check(scene.run_state == "select" and not scene.player.is_combat_active() and not scene.result_panel.visible, "New Run hides the old result over character selection")
	check(scene.select_character("warrior") and scene.player.is_combat_active(), "retry after Victory restores Warrior gameplay")
	var retries := 0
	for index in range(5):
		scene.player.health.post_hit_invincibility = 0.0
		scene.player.take_damage(1000.0)
		if scene.run_state == "defeat" and not scene.player.is_combat_active():
			retries += 1
		scene.reset_combat()
		check(not scene.result_panel.visible, "retry %d clears Defeat overlay" % index)
		scene.select_character("archer" if index % 2 == 0 else "warrior")
	check(retries == 5 and scene.player.health.current_health == scene.player.health.max_health, "five deaths and retries reset state")
	var purchased := 0
	for index in range(4):
		scene.progression.gold = 500
		scene.progression.open_shop()
		var offer: Dictionary = scene.progression.shop_offers[0]
		if scene.progression.buy_offer(offer.id, scene.player):
			purchased += 1
		scene.progression.reset_run(9000 + index, "sword")
		scene.player.configure_run_state(scene.progression)
	check(purchased == 4 and scene.progression.slots.size() == 1 and scene.progression.gold == 0, "repeated purchases and run resets remain atomic")
	var level_resolves := 0
	for index in range(4):
		scene.progression.award_exp(scene.progression.exp_threshold())
		# v0.7: level-ups wait for the level-up screen (opened after a room clear).
		if scene.progression.pending_levels > 0:
			if not paused:
				scene.m3_interface.show_level_choices()
			var choice: String = scene.progression.choices[0]
			scene.m3_interface._select_passive(choice)
			level_resolves += 1
	check(level_resolves == 4 and not paused and scene.progression.pending_levels == 0, "stacked Level Up choices resolve and unpause")
	var completed := 0
	for seed_value in range(20):
		var hero := "archer" if seed_value % 2 == 0 else "warrior"
		scene.selected_character = hero
		scene.player.configure_character(hero)
		scene.start_new_run(80000 + seed_value)
		var rooms: int = scene.dungeon.size()
		for room_index in range(rooms):
			scene.debug_defeat_room_enemies()
			if room_index < rooms - 1:
				scene.debug_enter_exit()
				await process_frame
		if scene.run_state == "victory" and scene.current_room_index == rooms - 1 and scene.player.pixel_animator.actor_id == hero:
			completed += 1
	check(completed == 20, "20 complete seeded runs with alternating heroes reach Victory")
	scene.m3_interface.force_close()
	scene.queue_free()
	await _frames(2)
	check(get_nodes_in_group("room_effects").is_empty(), "no lingering room effects after scene teardown")
	print("RESULT: %d passed, %d failed" % [checks - failures.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
