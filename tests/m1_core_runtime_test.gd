extends SceneTree

var _failures: Array[String] = []
var _check_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_check_count += 1
	if condition:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		_failures.append(message)


func _wait_physics(frame_count: int) -> void:
	for _frame in range(frame_count):
		await physics_frame


func _touch(pointer_id: int, position: Vector2, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = pointer_id
	event.position = position
	event.pressed = pressed
	return event


func _spawn_enemy(scene: PackedScene, parent: Node, position: Vector2) -> CharacterBody2D:
	var enemy := scene.instantiate() as CharacterBody2D
	enemy.position = position
	parent.add_child(enemy)
	return enemy


func _run() -> void:
	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var enemy_scene := load("res://scenes/enemies/melee_enemy.tscn") as PackedScene
	_check(main_scene != null, "M1 main scene loads")
	_check(enemy_scene != null, "melee enemy scene loads")
	if main_scene == null or enemy_scene == null:
		quit(1)
		return

	var scene := main_scene.instantiate()
	scene.character_select_enabled = false
	root.add_child(scene)
	await _wait_physics(2)

	var player := scene.get_node("Player") as CharacterBody2D
	var controller := scene
	var sword := player.get_node("BasicSword")
	var health := player.get_node("Health") as HealthComponent
	var left_joystick := scene.get_node("UI/Overlay/MovementJoystick") as Control
	var right_joystick := scene.get_node("UI/Overlay/AimJoystick") as Control
	var dash_button := scene.get_node("UI/Overlay/DashButton") as Button
	var death_panel := scene.get_node("UI/Overlay/DeathPanel") as Control
	var hp_bar := scene.get_node("UI/Overlay/HPBar") as ProgressBar
	_check(player != null and health != null, "player health integration is available")
	_check(sword != null and sword is WeaponBase, "player has an extensible weapon component")
	_check(controller.has_method("reset_combat"), "combat controller exposes repeatable reset")
	_check(not dash_button.get_global_rect().intersects(left_joystick.get_global_rect()), "dash button does not overlap left joystick")
	_check(not dash_button.get_global_rect().intersects(right_joystick.get_global_rect()), "dash button does not overlap right joystick")

	controller.set_combat_enabled(false)
	await process_frame
	sword.enabled = false

	# Health rejects duplicate hits during invincibility and all hits after death.
	player.reset_player()
	health.post_hit_invincibility = 0.2
	_check(player.take_damage(10.0), "first player damage is accepted")
	_check(not player.take_damage(10.0), "duplicate damage is rejected during invincibility")
	# v0.7: hero traits can reduce damage taken (Warrior -10%).
	var after_one_hit: float = 100.0 - 10.0 * (1.0 - player.damage_reduction())
	_check(is_equal_approx(health.current_health, after_one_hit), "duplicate hit does not reduce health")
	_check(is_equal_approx(hp_bar.value, after_one_hit), "HP UI follows player health")
	await _wait_physics(15)
	_check(player.take_damage(10.0), "damage is accepted after invincibility expires")
	health.post_hit_invincibility = 0.0
	health._invincibility_remaining = 0.0
	_check(player.take_damage(500.0), "lethal damage is accepted")
	_check(health.is_dead() and not player.is_combat_active(), "lethal damage enters the player death state")
	_check(not player.take_damage(1.0), "damage after death is rejected")
	_check(death_panel.visible, "death UI becomes visible")
	controller.reset_combat()
	# Phase B rooms are random; pillars can block the dash and the enemies. Use the open room.
	controller.arena.apply_room("open", "stone_ruins", 0)
	await process_frame
	_check(player.is_combat_active() and is_equal_approx(health.current_health, health.max_health), "retry restores a living player at full health")
	_check(not death_panel.visible, "retry hides the death UI")

	# Dash is directional, cooldown-limited, has a stationary fallback, and respects walls.
	player.reset_player(Vector2(480.0, 270.0))
	var dash_start := player.position
	_check(player.request_dash(Vector2.RIGHT), "dash starts in the requested movement direction")
	_check(not player.request_dash(Vector2.LEFT), "dash cannot restart during cooldown")
	await _wait_physics(20)
	var dash_distance := player.position.x - dash_start.x
	_check(dash_distance > 100.0 and dash_distance <= player.dash_distance + 5.0, "dash travels its configured distance")
	_check(not player.can_dash(), "dash cooldown remains active after movement ends")
	player._dash_cooldown_remaining = 0.0
	player._facing = Vector2.UP
	var fallback_start := player.position
	_check(player.request_dash(), "stationary dash uses the last movement facing")
	await _wait_physics(6)
	_check(player.position.y < fallback_start.y - 20.0, "stationary fallback dash moves along facing")
	player._dash_cooldown_remaining = 0.0
	player._dash_remaining = 0.0
	player.position = Vector2(850.0, 270.0)
	_check(player.request_dash(Vector2.RIGHT), "wall-directed dash starts")
	await _wait_physics(20)
	_check(player.position.x <= 868.1, "dash respects the arena wall collision")
	_check(player._dash_remaining <= 0.0, "wall collision terminates the dash")

	# Dash button activation does not steal either joystick pointer.
	player.reset_player()
	var left_center := left_joystick.get_global_rect().get_center()
	var right_center := right_joystick.get_global_rect().get_center()
	left_joystick._unhandled_input(_touch(61, left_center + Vector2(60.0, 0.0), true))
	right_joystick._unhandled_input(_touch(62, right_center + Vector2(0.0, -60.0), true))
	dash_button.button_down.emit()
	_check(left_joystick._pointer_id == 61 and right_joystick._pointer_id == 62, "dash activation preserves both joystick owners")
	_check(player._touch_vector.x > 0.5 and player.get_aim_direction().y < -0.5, "movement and aim remain active during dash")
	left_joystick._unhandled_input(_touch(61, left_center, false))
	right_joystick._unhandled_input(_touch(62, right_center, false))
	player._dash_remaining = 0.0

	# Sword uses stored aim, physics hit detection, damage, feedback, and cooldown.
	player.reset_player()
	player._set_aim_direction(Vector2.RIGHT)
	sword.enabled = false
	sword.reset_weapon()
	var right_enemy := _spawn_enemy(enemy_scene, scene, player.position + Vector2(54.0, 0.0))
	var left_enemy := _spawn_enemy(enemy_scene, scene, player.position + Vector2(-54.0, 0.0))
	right_enemy.move_speed = 0.0
	right_enemy.detection_range = 0.0
	right_enemy.attack_damage = 0.0
	left_enemy.move_speed = 0.0
	left_enemy.detection_range = 0.0
	left_enemy.attack_damage = 0.0
	await _wait_physics(2)
	var right_health: HealthComponent = right_enemy.get_node("Health")
	var left_health: HealthComponent = left_enemy.get_node("Health")
	sword.attack(player.get_aim_direction())
	_check(right_health.current_health < right_health.max_health, "sword damages an enemy in the aimed direction")
	_check(is_equal_approx(left_health.current_health, left_health.max_health), "sword does not hit an enemy behind the aim")
	_check(sword._last_hit_count == 1, "one physics target produces one sword hit")
	_check(right_enemy._hit_flash_remaining > 0.0, "enemy displays temporary hit feedback")
	var attack_count: int = sword._attack_count
	sword.enabled = true
	await _wait_physics(10)
	_check(sword._attack_count == attack_count, "auto attack waits for its configured cooldown")
	await _wait_physics(18)
	_check(sword._attack_count > attack_count, "auto attack repeats after cooldown")

	# Movement remains responsive while the weapon auto-attacks.
	var moving_attack_count: int = sword._attack_count
	var moving_start := player.position
	Input.action_press("move_down")
	await _wait_physics(30)
	Input.action_release("move_down")
	await _wait_physics(1)
	_check(player.position.y > moving_start.y + 50.0, "player can move while auto-attacking")
	_check(sword._attack_count > moving_attack_count, "weapon cooldown continues while the player moves")

	# Enemy health/death, chase, and melee cooldown behavior.
	# v0.8.2b (H3): a fresh enemy away from the hero, so the auto-attacks above can never have
	# killed it or left it inside its post-hit window (that made this check flaky).
	sword.enabled = false
	if is_instance_valid(right_enemy):
		right_enemy.queue_free()
	var lethal_enemy := _spawn_enemy(enemy_scene, scene, Vector2(800.0, 120.0))
	lethal_enemy.move_speed = 0.0
	lethal_enemy.detection_range = 0.0
	lethal_enemy.attack_damage = 0.0
	await _wait_physics(2)
	var lethal_health: HealthComponent = lethal_enemy.get_node("Health")
	lethal_health.post_hit_invincibility = 0.0
	lethal_health._invincibility_remaining = 0.0
	_check(not lethal_enemy.is_dead() and lethal_enemy.take_damage(500.0), "enemy accepts lethal weapon damage")
	_check(lethal_enemy.is_dead(), "enemy enters death state")
	_check(not lethal_enemy.take_damage(1.0), "dead enemy rejects further damage")
	left_enemy.queue_free()
	await _wait_physics(10)

	player.reset_player(Vector2(480.0, 270.0))
	health.post_hit_invincibility = 0.05
	var chase_enemy := _spawn_enemy(enemy_scene, scene, Vector2(650.0, 270.0))
	chase_enemy.attack_damage = 0.0
	var distance_before := chase_enemy.position.distance_to(player.position)
	await _wait_physics(30)
	var distance_after := chase_enemy.position.distance_to(player.position)
	_check(distance_after < distance_before - 20.0, "melee enemy detects and chases the player")
	chase_enemy.queue_free()
	await process_frame

	var attack_enemy := _spawn_enemy(enemy_scene, scene, player.position + Vector2(34.0, 0.0))
	attack_enemy.move_speed = 0.0
	attack_enemy.attack_damage = 8.0
	attack_enemy.attack_cooldown = 0.2
	var hp_before_attack := health.current_health
	await _wait_physics(3)
	_check(health.current_health < hp_before_attack, "melee enemy damages the player at close range")
	var hp_after_first_attack := health.current_health
	await _wait_physics(5)
	_check(is_equal_approx(health.current_health, hp_after_first_attack), "enemy attack cooldown prevents per-frame damage")
	attack_enemy.queue_free()
	await process_frame

	# Death/retry clears active touch ownership and allows a fresh arena wave.
	left_joystick._unhandled_input(_touch(71, left_center + Vector2(50.0, 0.0), true))
	right_joystick._unhandled_input(_touch(72, right_center + Vector2(0.0, 50.0), true))
	health.post_hit_invincibility = 0.0
	player.take_damage(500.0)
	_check(left_joystick._pointer_id == -1 and right_joystick._pointer_id == -1, "death clears both joystick owners")
	_check(player._touch_vector.is_zero_approx(), "death clears touch movement")
	controller.auto_spawn = true
	controller.dungeon_enabled = false
	controller.reset_combat()
	controller.arena.apply_room("open", "stone_ruins", 0)
	await _wait_physics(3)
	var spawned_enemies := get_nodes_in_group("enemies")
	_check(spawned_enemies.size() == 3, "combat reset spawns the configured test wave")
	var valid_spawns := true
	for enemy in spawned_enemies:
		valid_spawns = valid_spawns and enemy.position.x >= 80.0 and enemy.position.x <= 880.0
		valid_spawns = valid_spawns and enemy.position.y >= 50.0 and enemy.position.y <= 490.0
		valid_spawns = valid_spawns and enemy.position.distance_to(player.position) >= 120.0
	_check(valid_spawns, "test enemies spawn inside the arena and away from the player")

	controller.set_combat_enabled(false)
	scene.queue_free()
	await process_frame
	print("RESULT: ", _check_count - _failures.size(), " passed, ", _failures.size(), " failed")
	quit(0 if _failures.is_empty() else 1)
