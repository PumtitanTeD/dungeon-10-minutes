class_name UiAnim
extends RefCounted
## v0.8.1 shared UI animation helper, so every screen moves the same way.
## Animations are visual only: game logic never waits for them (results are identical with
## animations on or off; see tests/v081_feel_test.gd).
## Reduce motion (Settings): no slides, scale bounces, slow motion, screen shake or flying
## icons. Only short fades remain. Timings live in RunConfig (config/tuning.csv fx.*).

const FADE_ONLY_TIME := 0.12
const GLOW := Color(1.45, 1.38, 1.05, 1.0)
const META_PRESS := "ui_anim_press"

## Saved as visuals/reduce_motion in user://menu_settings.cfg (M55UiKit).
static var reduce_motion := false


static func config() -> RunConfig:
	return GameData.run_config()


## Tween that keeps running while the tree is paused and ignores slow motion.
static func tween(node: Node) -> Tween:
	var result := node.create_tween()
	result.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	result.set_ignore_time_scale(true)
	return result


## Runs `action` two frames later. A screen that was just built can make the next frame long;
## a tween started in that frame would jump to its end, so animations start after it.
static func after_build(node: Node, action: Callable, count := 2) -> void:
	if node == null or not node.is_inside_tree():
		action.call()
		return
	if count <= 0:
		if is_instance_valid(node):
			action.call()
		return
	# Capture the id, not the node: a lambda whose captured node was freed errors when called.
	var node_id := node.get_instance_id()
	node.get_tree().process_frame.connect(func() -> void:
		var target := instance_from_id(node_id) as Node
		if target != null and is_instance_valid(target):
			after_build(target, action, count - 1), CONNECT_ONE_SHOT)


## One-shot timer that runs while paused and ignores slow motion.
static func timer(node: Node, seconds: float) -> SceneTreeTimer:
	return node.get_tree().create_timer(maxf(0.0, seconds), true, false, true)


# --- buttons ----------------------------------------------------------------------------

## Press scales to 0.95; release returns with a small overshoot. Safe to call twice.
static func add_press_feedback(button: BaseButton) -> void:
	if button == null or button.has_meta(META_PRESS):
		return
	button.set_meta(META_PRESS, true)
	button.button_down.connect(_on_press.bind(button))
	button.button_up.connect(_on_release.bind(button))


static func _on_press(button: BaseButton) -> void:
	if reduce_motion or not is_instance_valid(button) or not button.is_inside_tree():
		return
	button.pivot_offset = button.size * 0.5
	var motion := tween(button)
	motion.tween_property(button, "scale", Vector2.ONE * 0.95, 0.06)


static func _on_release(button: BaseButton) -> void:
	if not is_instance_valid(button) or not button.is_inside_tree():
		return
	if reduce_motion:
		button.scale = Vector2.ONE
		return
	var motion := tween(button)
	motion.tween_property(button, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- panels -------------------------------------------------------------------------------

## Open: scale 0.92 -> 1 and fade in. pivot: centre of the control in its own space.
## The start state is set at once; the motion starts after the build frame.
static func panel_open(control: Control, pivot: Vector2) -> void:
	if control == null:
		return
	if control.has_meta("ui_anim_open"):
		var previous := control.get_meta("ui_anim_open") as Tween
		if previous != null and previous.is_valid():
			previous.kill()
	control.pivot_offset = pivot
	control.modulate.a = 0.0
	control.scale = Vector2.ONE if reduce_motion else Vector2.ONE * 0.92
	var token := Time.get_ticks_usec()
	control.set_meta("ui_anim_open_token", token)
	after_build(control, func() -> void:
		if int(control.get_meta("ui_anim_open_token", 0)) != token:
			return
		var motion := tween(control).set_parallel(true)
		control.set_meta("ui_anim_open", motion)
		if reduce_motion:
			motion.tween_property(control, "modulate:a", 1.0, FADE_ONLY_TIME)
			return
		var time := config().panel_open_time
		motion.tween_property(control, "modulate:a", 1.0, time)
		motion.tween_property(control, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))


## Visual copy of `control` (no scripts or signals, ignores touches) placed over it in `layer`.
static func ghost(control: Control, layer: Control) -> Control:
	if control == null or layer == null or not control.is_inside_tree():
		return null
	var copy := control.duplicate(0) as Control
	copy.name = "Ghost" + String(control.name)
	_ignore_mouse(copy)
	layer.add_child(copy)
	copy.set_anchors_preset(Control.PRESET_TOP_LEFT)
	copy.global_position = control.global_position
	copy.size = control.size
	copy.pivot_offset = control.size * 0.5
	copy.scale = control.scale
	copy.modulate = control.modulate
	return copy


static func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if node is BaseButton:
		(node as BaseButton).disabled = false
	for child in node.get_children():
		_ignore_mouse(child)


## Close: the reverse of panel_open, played on a ghost (the real panel is already hidden).
static func panel_close(copy: Control) -> Tween:
	if copy == null:
		return null
	var motion := tween(copy).set_parallel(true)
	if reduce_motion:
		motion.tween_property(copy, "modulate:a", 0.0, FADE_ONLY_TIME)
	else:
		var time := config().panel_close_time
		motion.tween_property(copy, "modulate:a", 0.0, time)
		motion.tween_property(copy, "scale", Vector2.ONE * 0.92, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	motion.chain().tween_callback(copy.queue_free)
	return motion


# --- cards --------------------------------------------------------------------------------

## Cards slide up and fade in one after another. delay: wait before the first card.
static func stagger_in(cards: Array, delay := 0.0) -> void:
	var settings := config()
	for index in range(cards.size()):
		var card := cards[index] as Control
		if card == null:
			continue
		card.modulate.a = 0.0
		var start := delay + (0.0 if reduce_motion else settings.card_stagger * index)
		after_build(card, func() -> void:
			var motion := tween(card)
			if start > 0.0:
				motion.tween_interval(start)
			if reduce_motion:
				motion.tween_property(card, "modulate:a", 1.0, FADE_ONLY_TIME)
				return
			var base := {"y": 0.0}
			# Containers place the card first; the slide starts from that place.
			motion.tween_callback(func() -> void: base.y = card.position.y)
			motion.set_parallel(true)
			motion.tween_property(card, "modulate:a", 1.0, settings.choice_reveal_time)
			motion.tween_method(func(offset: float) -> void: card.position.y = base.y + offset, 18.0, 0.0, settings.choice_reveal_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))


## Pick: the chosen card scales to 1.1 and glows; the others fade and drop. Plays on a ghost
## panel; frees `holder` afterwards. Returns the total time.
static func pick(holder: Control, chosen: Control, others: Array) -> float:
	var settings := config()
	var time := FADE_ONLY_TIME if reduce_motion else settings.card_pick_time
	var motion := tween(holder).set_parallel(true)
	if not reduce_motion:
		if chosen != null:
			chosen.pivot_offset = chosen.size * 0.5
			motion.tween_property(chosen, "scale", Vector2.ONE * 1.1, time * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			motion.tween_property(chosen, "modulate", GLOW, time * 0.5)
		for other in others:
			if other is Control:
				motion.tween_property(other, "modulate:a", 0.0, time * 0.6)
				motion.tween_property(other, "position:y", 24.0, time * 0.6).as_relative()
	motion.tween_property(holder, "modulate:a", 0.0, time * 0.45).set_delay(time * 0.55)
	motion.chain().tween_callback(holder.queue_free)
	return time


# --- small effects ------------------------------------------------------------------------

## Scale 0 -> 1.15 -> 1 (LEVEL UP text). Reduce motion: fade.
static func pop_in(control: Control, time := 0.32) -> Tween:
	control.pivot_offset = control.size * 0.5
	var motion := tween(control)
	if reduce_motion:
		control.scale = Vector2.ONE
		control.modulate.a = 0.0
		motion.tween_property(control, "modulate:a", 1.0, FADE_ONLY_TIME)
		return motion
	control.modulate.a = 1.0
	control.scale = Vector2.ZERO
	motion.tween_property(control, "scale", Vector2.ONE * 1.15, time * 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(control, "scale", Vector2.ONE, time * 0.4).set_trans(Tween.TRANS_SINE)
	return motion


## NEW RECORD! stamps in (big -> normal). Reduce motion: fade.
static func stamp(control: Control) -> Tween:
	control.pivot_offset = control.size * 0.5
	var motion := tween(control).set_parallel(true)
	control.modulate.a = 0.0
	if reduce_motion:
		motion.tween_property(control, "modulate:a", 1.0, FADE_ONLY_TIME)
		return motion
	control.scale = Vector2.ONE * 2.2
	motion.tween_property(control, "modulate:a", 1.0, 0.12)
	motion.tween_property(control, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return motion


## Quick scale pulse (WEAPONS button after a pickup). Nothing with Reduce motion.
static func pulse(control: Control) -> void:
	if control == null or reduce_motion or not control.is_inside_tree():
		return
	control.pivot_offset = control.size * 0.5
	var motion := tween(control)
	motion.tween_property(control, "scale", Vector2.ONE * 1.15, 0.12).set_trans(Tween.TRANS_SINE)
	motion.tween_property(control, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Content slides sideways (hall tabs, mode select). direction: -1 left, +1 right.
static func slide_content(control: Control, direction: int) -> void:
	if control == null:
		return
	# A slide still running on this control (fast tab or setup switches) is stopped and its
	# offset removed, so the next slide starts from the real layout place.
	_stop_slide(control)
	control.modulate.a = 0.0
	after_build(control, _slide_now.bind(control, direction))


static func _stop_slide(control: Control) -> void:
	if control.has_meta("ui_anim_slide"):
		var previous := control.get_meta("ui_anim_slide") as Tween
		if previous != null and previous.is_valid():
			previous.kill()
		control.remove_meta("ui_anim_slide")
	control.position.x -= float(control.get_meta("ui_anim_slide_offset", 0.0))
	control.set_meta("ui_anim_slide_offset", 0.0)


static func _settle_slide(control: Control, holder: Control, clipped: bool) -> void:
	if not is_instance_valid(control):
		return
	control.position.x -= float(control.get_meta("ui_anim_slide_offset", 0.0))
	control.set_meta("ui_anim_slide_offset", 0.0)
	if control.has_meta("ui_anim_slide"):
		control.remove_meta("ui_anim_slide")
	if is_instance_valid(holder):
		if clipped:
			holder.clip_contents = false
			if holder.has_meta("ui_anim_clip"):
				holder.remove_meta("ui_anim_clip")
		# A container re-places its child, so the content always ends in its layout place.
		if holder is Container:
			(holder as Container).queue_sort()


static func _slide_now(control: Control, direction: int) -> void:
	_stop_slide(control)
	var motion := tween(control)
	if reduce_motion or direction == 0:
		motion.tween_property(control, "modulate:a", 1.0, FADE_ONLY_TIME)
		return
	control.set_meta("ui_anim_slide", motion)
	var settings := config()
	# The parent clips while the content slides, so nothing draws past the panel edge.
	# The meta marks a clip this helper turned on, so a slide that interrupts another still
	# turns it off at the end.
	var holder := control.get_parent() as Control
	var clipped := holder != null and (not holder.clip_contents or holder.has_meta("ui_anim_clip"))
	if clipped:
		holder.clip_contents = true
		holder.set_meta("ui_anim_clip", true)
	motion.set_parallel(true)
	motion.tween_property(control, "modulate:a", 1.0, settings.tab_slide_time)
	# Each step moves by the change in offset, so a container re-layout mid-slide is kept.
	motion.tween_method(func(offset: float) -> void:
		if not is_instance_valid(control):
			return
		var applied := float(control.get_meta("ui_anim_slide_offset", 0.0))
		control.position.x += offset - applied
		control.set_meta("ui_anim_slide_offset", offset), settings.tab_slide_pixels * direction, 0.0, settings.tab_slide_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.chain().tween_callback(_settle_slide.bind(control, holder, clipped))


## Slides a control in from above its place (boss intro). Reduce motion: fade.
static func slide_from_top(control: Control, distance := 120.0, time := 0.3) -> Tween:
	var motion := tween(control).set_parallel(true)
	control.modulate.a = 0.0
	motion.tween_property(control, "modulate:a", 1.0, FADE_ONLY_TIME if reduce_motion else time * 0.6)
	if not reduce_motion:
		var top := control.offset_top
		var bottom := control.offset_bottom
		control.offset_top = top - distance
		control.offset_bottom = bottom - distance
		motion.tween_property(control, "offset_top", top, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		motion.tween_property(control, "offset_bottom", bottom, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return motion


## "+N" rises and fades from a screen position. Nothing with Reduce motion (it is motion).
static func float_text(layer: Control, screen_position: Vector2, text: String, color: Color) -> Label:
	if layer == null or reduce_motion:
		return null
	var label := M55UiKit.label(text, 16, color)
	label.name = "FloatText"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 4)
	layer.add_child(label)
	label.position = screen_position - Vector2(16, 10)
	var motion := tween(label).set_parallel(true)
	motion.tween_property(label, "position:y", -28.0, 0.7).as_relative().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.35)
	motion.chain().tween_callback(label.queue_free)
	return label


## Icon flies from `from` to `to` (screen positions), then `arrived` runs. Reduce motion: no
## flight, `arrived` runs at once.
static func fly_icon(layer: Control, texture: Texture2D, from: Vector2, to: Vector2, arrived: Callable) -> TextureRect:
	if layer == null or texture == null or reduce_motion:
		if arrived.is_valid():
			arrived.call()
		return null
	var icon := TextureRect.new()
	icon.name = "FlyingIcon"
	icon.texture = texture
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(56, 56)
	icon.pivot_offset = icon.size * 0.5
	layer.add_child(icon)
	icon.position = from - icon.size * 0.5
	var time := config().fly_icon_time
	var motion := tween(icon).set_parallel(true)
	motion.tween_property(icon, "position", to - icon.size * 0.5, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	motion.tween_property(icon, "scale", Vector2.ONE * 0.5, time)
	motion.chain().tween_callback(func() -> void:
		if arrived.is_valid():
			arrived.call()
		icon.queue_free())
	return icon


## Counts a number shown by `apply` from `from` to `to`.
static func count_up(node: Node, from: int, to: int, apply: Callable) -> Tween:
	if from == to:
		apply.call(to)
		return null
	var motion := tween(node)
	motion.tween_method(func(value: float) -> void: apply.call(roundi(value)), float(from), float(to), config().count_up_time)
	return motion
