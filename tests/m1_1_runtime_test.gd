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


func _drag(pointer_id: int, position: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = pointer_id
	event.position = position
	return event


func _run() -> void:
	var packed_scene := load("res://scenes/main/main.tscn") as PackedScene
	_check(packed_scene != null, "M1.1 main scene loads")
	if packed_scene == null:
		quit(1)
		return

	var scene := packed_scene.instantiate()
	scene.character_select_enabled = false
	root.add_child(scene)
	await _wait_physics(2)

	var player := scene.get_node("Player") as CharacterBody2D
	var left_joystick := scene.get_node("UI/Overlay/MovementJoystick") as Control
	var right_joystick := scene.get_node("UI/Overlay/AimJoystick") as Control
	_check(player != null, "player node is available")
	_check(left_joystick != null, "left movement joystick is available")
	_check(right_joystick != null, "right aim joystick is available")
	_check(not left_joystick.get_global_rect().intersects(right_joystick.get_global_rect()), "joystick touch areas do not overlap")
	_check(player.get_aim_direction().is_equal_approx(Vector2.DOWN), "starting aim uses the initial facing direction")

	var left_center := left_joystick.get_global_rect().get_center()
	var right_center := right_joystick.get_global_rect().get_center()

	# The right pointer may arrive first and must not block the later left pointer.
	right_joystick._unhandled_input(_touch(22, right_center + Vector2(60.0, 0.0), true))
	_check(right_joystick._pointer_id == 22, "right joystick captures the first arriving right pointer")
	_check(player.get_aim_direction().x > 0.9, "right joystick updates aim direction")
	_check(is_equal_approx(player.get_aim_direction().length(), 1.0), "touch aim direction is normalized")

	left_joystick._unhandled_input(_touch(21, left_center + Vector2(0.0, -60.0), true))
	_check(left_joystick._pointer_id == 21, "left joystick captures its independent pointer")
	_check(right_joystick._pointer_id == 22, "right pointer ownership survives the left press")
	_check(player._touch_vector.y < -0.5, "left joystick emits upward movement")

	# v0.8.5b: the feet collider sits below the origin; use the open room so no inset block is above them.
	scene.arena.apply_room("open", "stone_ruins", 0)
	player.position = Vector2(480.0, 270.0)
	await _wait_physics(12)
	_check(player.position.y < 250.0, "left touch moves the player while right touch aims")
	_check(player.get_aim_direction().x > 0.9, "movement does not overwrite independent aim")

	var unrelated := _touch(23, Vector2(480.0, 500.0), true)
	left_joystick._unhandled_input(unrelated)
	right_joystick._unhandled_input(unrelated)
	_check(left_joystick._pointer_id == 21 and right_joystick._pointer_id == 22, "third unrelated touch cannot steal either joystick")

	left_joystick._unhandled_input(_touch(21, Vector2(480.0, 500.0), false))
	_check(left_joystick._pointer_id == -1, "left pointer releases outside its initial area")
	_check(player._touch_vector.is_zero_approx(), "releasing only left stops touch movement")
	_check(right_joystick._pointer_id == 22, "releasing left preserves right pointer ownership")
	_check(player.get_aim_direction().x > 0.9, "releasing left preserves aim")

	var stopped_position := player.position
	await _wait_physics(4)
	_check(player.position.distance_to(stopped_position) < 1.0, "left release does not leave stuck movement")

	right_joystick._unhandled_input(_drag(22, Vector2(-400.0, right_center.y)))
	_check(right_joystick._pointer_id == 22, "right drag remains owned outside the joystick area")
	_check(right_joystick._value.length() <= 1.0001, "right joystick value is capped at magnitude one")
	_check(player.get_aim_direction().x < -0.9, "outside drag updates the stored aim")
	var persisted_touch_aim: Vector2 = player.get_aim_direction()
	right_joystick._unhandled_input(_touch(22, Vector2(-400.0, right_center.y), false))
	_check(right_joystick._pointer_id == -1 and right_joystick._value.is_zero_approx(), "right release returns joystick visuals to neutral")
	_check(player.get_aim_direction().is_equal_approx(persisted_touch_aim), "right release preserves the last valid aim")

	# Releasing right must not stop movement that is still owned by the left pointer.
	left_joystick._unhandled_input(_touch(31, left_center + Vector2(60.0, 0.0), true))
	right_joystick._unhandled_input(_touch(32, right_center + Vector2(0.0, -60.0), true))
	var moving_position := player.position
	right_joystick._unhandled_input(_touch(32, right_center, false))
	await _wait_physics(8)
	_check(player.position.x > moving_position.x + 10.0, "releasing right does not stop left-owned movement")
	_check(player.get_aim_direction().y < -0.9, "right release retains the latest upward aim")
	left_joystick._unhandled_input(_touch(31, left_center, false))
	_check(player._touch_vector.is_zero_approx(), "second left release also returns movement to neutral")

	# Drag/release edge behavior for the left joystick mirrors the right joystick.
	left_joystick._unhandled_input(_touch(41, left_center, true))
	left_joystick._unhandled_input(_drag(41, Vector2(1500.0, left_center.y)))
	_check(left_joystick._value.length() <= 1.0001 and player._touch_vector.x > 0.9, "left outside drag stays normalized and responsive")
	left_joystick._unhandled_input(_touch(41, Vector2(1500.0, left_center.y), false))
	_check(left_joystick._pointer_id == -1 and player._touch_vector.is_zero_approx(), "left outside release clears pointer and movement")

	# IJKL uses the same persistent aiming state.
	Input.action_press("aim_right")
	Input.action_press("aim_up")
	await _wait_physics(2)
	Input.action_release("aim_right")
	Input.action_release("aim_up")
	await _wait_physics(1)
	var keyboard_aim: Vector2 = player.get_aim_direction()
	_check(keyboard_aim.x > 0.6 and keyboard_aim.y < -0.6, "IJKL keyboard fallback updates diagonal aim")
	_check(is_equal_approx(keyboard_aim.length(), 1.0), "keyboard diagonal aim is normalized")
	await _wait_physics(2)
	_check(player.get_aim_direction().is_equal_approx(keyboard_aim), "keyboard aim persists after key release")

	# Existing collision movement remains active with the new aiming state.
	player.position = Vector2(850.0, 270.0)
	Input.action_press("move_right")
	await _wait_physics(60)
	Input.action_release("move_right")
	await _wait_physics(1)
	_check(player.position.x <= 868.1, "M0 right wall collision still blocks the player")
	_check(player.get_aim_direction().is_equal_approx(keyboard_aim), "wall collision does not reset aim")

	scene.queue_free()
	await process_frame
	print("RESULT: ", _check_count - _failures.size(), " passed, ", _failures.size(), " failed")
	quit(0 if _failures.is_empty() else 1)
