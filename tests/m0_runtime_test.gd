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


func _run() -> void:
	var packed_scene := load("res://scenes/main/main.tscn") as PackedScene
	_check(packed_scene != null, "main scene loads")
	if packed_scene == null:
		quit(1)
		return

	var scene := packed_scene.instantiate()
	scene.character_select_enabled = false
	root.add_child(scene)
	await _wait_physics(2)

	# v0.8.4: new layouts changed the seeded room 1; movement checks need the open room.
	scene.arena.apply_room("open", "stone_ruins", 0)
	await _wait_physics(1)
	var player := scene.get_node("Player") as CharacterBody2D
	var joystick := scene.get_node("UI/Overlay/MovementJoystick") as Control
	_check(player != null, "player node is available")
	_check(joystick != null, "movement joystick is available")

	player.position = Vector2(480.0, 270.0)
	Input.action_press("move_right")
	await _wait_physics(30)
	Input.action_release("move_right")
	await _wait_physics(1)
	var cardinal_distance := player.position.distance_to(Vector2(480.0, 270.0))
	_check(cardinal_distance > 50.0, "keyboard action moves the player")

	player.position = Vector2(480.0, 270.0)
	Input.action_press("move_right")
	Input.action_press("move_down")
	await _wait_physics(30)
	Input.action_release("move_right")
	Input.action_release("move_down")
	await _wait_physics(1)
	var diagonal_distance := player.position.distance_to(Vector2(480.0, 270.0))
	_check(absf(diagonal_distance - cardinal_distance) < 4.0, "diagonal speed matches cardinal speed")

	player.position = Vector2(850.0, 270.0)
	Input.action_press("move_right")
	await _wait_physics(60)
	Input.action_release("move_right")
	await _wait_physics(1)
	var wall_position := player.position.x
	_check(wall_position <= 868.1, "right wall prevents leaving the arena")
	Input.action_press("move_left")
	await _wait_physics(10)
	Input.action_release("move_left")
	await _wait_physics(1)
	_check(player.position.x < wall_position - 10.0, "player can move away after wall contact")

	var center := joystick.get_global_rect().get_center()
	var first_touch := InputEventScreenTouch.new()
	first_touch.index = 7
	first_touch.position = center + Vector2(60.0, 0.0)
	first_touch.pressed = true
	joystick._unhandled_input(first_touch)
	_check(joystick._pointer_id == 7, "joystick captures the first touch pointer")
	_check(player._touch_vector.x > 0.5, "joystick emits movement for the captured touch")

	var captured_value: Vector2 = joystick._value
	var unrelated_touch := InputEventScreenTouch.new()
	unrelated_touch.index = 8
	unrelated_touch.position = center + Vector2(-60.0, 0.0)
	unrelated_touch.pressed = true
	joystick._unhandled_input(unrelated_touch)
	_check(joystick._pointer_id == 7 and joystick._value.is_equal_approx(captured_value), "joystick ignores an unrelated second touch")

	var drag := InputEventScreenDrag.new()
	drag.index = 7
	drag.position = center + Vector2(0.0, -60.0)
	joystick._unhandled_input(drag)
	_check(player._touch_vector.y < -0.5, "captured touch drag updates direction")

	var release := InputEventScreenTouch.new()
	release.index = 7
	release.position = drag.position
	release.pressed = false
	joystick._unhandled_input(release)
	_check(joystick._pointer_id == -1, "joystick releases pointer ownership")
	_check(player._touch_vector.is_zero_approx(), "joystick release returns movement to neutral")

	scene.queue_free()
	await process_frame
	print("RESULT: ", _check_count - _failures.size(), " passed, ", _failures.size(), " failed")
	quit(0 if _failures.is_empty() else 1)
