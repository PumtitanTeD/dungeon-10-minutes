extends Control
## Intro story slideshow (v0.7 intro spec A). Plays automatically on first launch and from
## the STORY button. Tap: finish the line, then go to the next panel. SKIP: straight to menu.

signal intro_finished

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
## Tuning.
const CHARS_PER_SECOND := 40.0
const PAN_AMOUNT := 0.035
const PAN_TIME := 9.0
const CROSSFADE := 0.5
const END_FADE := 0.6
const LETTER_COLOR := Color("f2d9a6")
const PLACEHOLDER_COLORS := [Color("17202c"), Color("1d1a2a"), Color("141c22"), Color("221c17"), Color("161f1a")]

var story: StoryText
var panel_index := -1
var typing := false
var finished := false
var _shown_chars := 0.0
var _stage: Control
var _current_panel: Control
var _text: RichTextLabel
var _place: Label
var _skip: Button
var _fade: ColorRect


func _ready() -> void:
	story = GameData.story()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_stage = Control.new()
	_stage.name = "Panels"
	_stage.clip_contents = true
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_build_text_box()
	_skip = M55UiKit.button("", 44, Color("8a97a5"))
	_skip.name = "SkipButton"
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.offset_left = -150.0
	_skip.offset_right = -18.0
	_skip.offset_top = 16.0
	_skip.offset_bottom = 62.0
	_skip.pressed.connect(skip)
	add_child(_skip)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_apply_static_text()
	show_panel(0)


func _build_text_box() -> void:
	var box := PanelContainer.new()
	box.name = "TextBox"
	box.anchor_left = 0.05
	box.anchor_right = 0.95
	box.anchor_top = 0.66
	box.anchor_bottom = 0.95
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("b88c5b"), Color(0.05, 0.07, 0.1, 0.86)))
	add_child(box)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	box.add_child(column)
	_place = M55UiKit.label("", 15, M55UiKit.MUTED)
	_place.name = "PlaceLine"
	var italic := FontVariation.new()
	italic.base_font = ThemeDB.fallback_font if get_theme_default_font() == null else get_theme_default_font()
	italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	_place.add_theme_font_override("font", italic)
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_place)
	_text = M55UiKit.rich_label("", 19, M55UiKit.CREAM)
	_text.name = "StoryText"
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	column.add_child(_text)


func _apply_static_text() -> void:
	_skip.text = Loc.t("intro.skip")


func panel_count() -> int:
	return story.intro_panels.size()


func show_panel(index: int) -> void:
	panel_index = index
	var old := _current_panel
	_current_panel = _make_panel(index)
	_stage.add_child(_current_panel)
	_current_panel.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(_current_panel, "modulate:a", 1.0, CROSSFADE)
	if old != null:
		var fade_out := create_tween()
		fade_out.tween_property(old, "modulate:a", 0.0, CROSSFADE)
		fade_out.tween_callback(old.queue_free)
	_set_panel_text()
	_shown_chars = 0.0
	_text.visible_characters = 0
	typing = true


func _set_panel_text() -> void:
	var place_key := String(story.intro_place_lines.get(str(panel_index), ""))
	_place.visible = place_key != ""
	_place.text = Loc.t(place_key) if place_key != "" else ""
	var letter := panel_index in story.intro_letter_panels
	_text.add_theme_color_override("default_color", LETTER_COLOR if letter else M55UiKit.CREAM)
	_text.text = Loc.t(story.intro_panels[panel_index])


## Art panel covering the screen (keep aspect, crop overflow) with a slow pan and zoom.
func _make_panel(index: int) -> Control:
	var path := story.intro_art[index] if index < story.intro_art.size() else ""
	var panel: Control
	if path != "" and ResourceLoader.exists(path):
		var art := TextureRect.new()
		art.texture = load(path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		panel = art
	else:
		var placeholder := ColorRect.new()
		placeholder.color = PLACEHOLDER_COLORS[index % PLACEHOLDER_COLORS.size()]
		panel = placeholder
	panel.name = "Panel_%d" % (index + 1)
	panel.set_meta("placeholder", not (panel is TextureRect))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.pivot_offset = get_viewport_rect().size * 0.5
	var pan := create_tween()
	pan.tween_property(panel, "scale", Vector2.ONE * (1.0 + PAN_AMOUNT), PAN_TIME)
	return panel


func _process(delta: float) -> void:
	if not typing:
		return
	_shown_chars += CHARS_PER_SECOND * delta
	_text.visible_characters = int(_shown_chars)
	if _shown_chars >= _text.get_total_character_count():
		finish_line()


func finish_line() -> void:
	typing = false
	_text.visible_characters = -1


## Tap: finish the current line, or go to the next panel; after the last panel, end.
func advance() -> void:
	if finished:
		return
	if typing:
		finish_line()
	elif panel_index + 1 < panel_count():
		show_panel(panel_index + 1)
	else:
		_end()


func skip() -> void:
	_end()


func _end() -> void:
	if finished:
		return
	finished = true
	MetaProgress.mark_intro_seen()
	intro_finished.emit()
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, END_FADE)
	tween.tween_callback(_go_to_menu)


func _go_to_menu() -> void:
	# Tests add the intro under the root; only the real launch scene changes scenes.
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(MENU_SCENE)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		advance()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		skip()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and panel_index >= 0:
		_apply_static_text()
		_set_panel_text()
