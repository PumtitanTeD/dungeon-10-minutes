extends Control

signal movement_changed(value: Vector2)
signal direction_changed(value: Vector2)

@export var base_radius := 72.0
@export var knob_radius := 30.0
@export var base_color := Color(0.08, 0.13, 0.22, 0.72)
@export var accent_color := Color(0.40, 0.85, 1.0, 0.9)

## v0.8.2 HUD skin: base and knob art (null = code-drawn circles). Drawn at their 0.5 scale.
var base_texture: Texture2D
var knob_texture: Texture2D
## v0.8.2: opacity while idle (Settings slider, default 0.6); 1.0 while touched.
var idle_opacity := 0.6

var _pointer_id := -1
var _value := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_unhandled_input(true)
	resized.connect(queue_redraw)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag and event.index == _pointer_id:
		_update_value(_viewport_to_local(event.position))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion and _pointer_id == -2 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_update_value(_viewport_to_local(event.position))
		get_viewport().set_input_as_handled()


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _pointer_id == -1 and get_global_rect().has_point(event.position):
			_pointer_id = event.index
			_update_value(_viewport_to_local(event.position))
			get_viewport().set_input_as_handled()
	elif event.index == _pointer_id:
		_release_pointer()
		get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.pressed:
		if _pointer_id == -1 and get_global_rect().has_point(event.position):
			_pointer_id = -2
			_update_value(_viewport_to_local(event.position))
			get_viewport().set_input_as_handled()
	elif _pointer_id == -2:
		_release_pointer()
		get_viewport().set_input_as_handled()


func is_touched() -> bool:
	return _pointer_id != -1


func set_idle_opacity(value: float) -> void:
	idle_opacity = value
	_apply_opacity()


func _apply_opacity() -> void:
	modulate.a = 1.0 if is_touched() else idle_opacity


func _update_value(local_position: Vector2) -> void:
	_apply_opacity()
	var displacement := local_position - size * 0.5
	_value = (displacement / base_radius).limit_length(1.0)
	_emit_value()
	queue_redraw()


func _viewport_to_local(viewport_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_position


func _release_pointer() -> void:
	_pointer_id = -1
	_apply_opacity()
	_value = Vector2.ZERO
	_emit_value()
	queue_redraw()


func reset_input() -> void:
	_pointer_id = -1
	_apply_opacity()
	_value = Vector2.ZERO
	_emit_value()
	queue_redraw()


func _emit_value() -> void:
	# Keep the M0 signal for regression compatibility while exposing a reusable name.
	movement_changed.emit(_value)
	direction_changed.emit(_value)


func _draw() -> void:
	var center := size * 0.5
	if base_texture != null and knob_texture != null:
		var base_size := Vector2.ONE * base_radius * 2.0 * 1.12
		draw_texture_rect(base_texture, Rect2(center - base_size * 0.5, base_size), false)
		var knob_size := Vector2.ONE * knob_radius * 2.0 * 1.25
		draw_texture_rect(knob_texture, Rect2(center + _value * base_radius - knob_size * 0.5, knob_size), false)
		return
	draw_circle(center, base_radius, base_color)
	draw_arc(center, base_radius, 0.0, TAU, 64, Color(0.62, 0.78, 0.92, 0.8), 3.0, true)
	draw_circle(center + _value * base_radius, knob_radius, accent_color)
	draw_arc(center + _value * base_radius, knob_radius, 0.0, TAU, 40, Color(0.88, 0.97, 1.0, 1.0), 2.0, true)
