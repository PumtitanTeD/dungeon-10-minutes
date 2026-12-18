class_name M55UiKit
extends RefCounted

const SETTINGS_PATH := "user://menu_settings.cfg"
## Test runs (--script) use their own settings file so they never change the player's.
const TEST_SETTINGS_PATH := "user://test_menu_settings.cfg"
const INK := Color("101925")
const GOLD := Color("d4a55d")
const CREAM := Color("f1e6ce")
const MUTED := Color("aab8c5")
## Smallest UI text size (px at 960x540). Thai looped glyphs are unreadable below this.
const MIN_TEXT := 15
## v0.8.2: idle joystick opacity (touched = 1.0). Default 0.6.
static var joystick_opacity := 0.6
## v0.8.2b: "Analog movement" (off = full speed past the dead zone). Combat numbers live in
## CombatNumbers.enabled (default on).
static var analog_movement := false
static var _test_settings_reset := false


static func panel_style(accent: Color = GOLD, fill: Color = INK) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = accent
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(12)
	return style


static func style_button(button: BaseButton, accent: Color = GOLD, primary := false) -> void:
	var fill := Color("b47b31") if primary else Color("1b2939")
	button.add_theme_stylebox_override("normal", panel_style(accent, fill))
	button.add_theme_stylebox_override("hover", panel_style(accent.lightened(0.25), fill.lightened(0.14)))
	button.add_theme_stylebox_override("pressed", panel_style(accent, fill.darkened(0.20)))
	button.add_theme_stylebox_override("focus", panel_style(Color("fff2af"), fill))
	button.add_theme_stylebox_override("disabled", panel_style(Color("53616b"), Color("17202b")))
	button.add_theme_color_override("font_color", Color("171b20") if primary else CREAM)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("7c8790"))
	UiAnim.add_press_feedback(button)


static func label(text_value: String, font_size := 17, color: Color = CREAM) -> Label:
	var value := Label.new()
	value.text = text_value
	value.add_theme_font_size_override("font_size", font_size)
	value.add_theme_color_override("font_color", color)
	return value


## Label that can show inline icons (UiIcons.bb). Icons use nearest filtering.
static func rich_label(text_value: String, font_size := 17, color: Color = CREAM, centered := false) -> RichTextLabel:
	var value := RichTextLabel.new()
	value.bbcode_enabled = true
	value.fit_content = true
	value.scroll_active = false
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if centered:
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("normal_font_size", font_size)
	value.add_theme_color_override("default_color", color)
	value.text = text_value
	return value


static func button(text_value: String, height := 44, accent: Color = GOLD, primary := false) -> Button:
	var value := Button.new()
	value.text = text_value
	value.custom_minimum_size.y = height
	style_button(value, accent, primary)
	value.pressed.connect(GameAudio.play_sfx.bind("button"))
	return value


## Settings file in use. A test process starts from a fresh test file.
static func settings_file() -> String:
	if not MetaProgress.is_test_run():
		return SETTINGS_PATH
	if not _test_settings_reset:
		_test_settings_reset = true
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
	return TEST_SETTINGS_PATH


static func read_settings() -> void:
	Loc.apply_saved()
	var config := ConfigFile.new()
	if config.load(settings_file()) == OK:
		PixelVFX.effects_enabled = bool(config.get_value("visuals", "combat_effects", true))
		UiAnim.reduce_motion = bool(config.get_value("visuals", "reduce_motion", false))
		MapLighting.lighting_enabled = bool(config.get_value("visuals", "lighting", true))
		joystick_opacity = clampf(float(config.get_value("visuals", "joystick_opacity", 0.6)), 0.4, 1.0)
		analog_movement = bool(config.get_value("controls", "analog_movement", false))
		CombatNumbers.enabled = bool(config.get_value("visuals", "combat_numbers", true))
		GameAudio.set_volume(float(config.get_value("audio", "sound_volume", 0.65)))


static func _save_setting(key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(settings_file())
	config.set_value("visuals", key, value)
	config.save(settings_file())


static func set_effects(enabled: bool) -> void:
	PixelVFX.effects_enabled = enabled
	_save_setting("combat_effects", enabled)


static func set_reduce_motion(enabled: bool) -> void:
	UiAnim.reduce_motion = enabled
	_save_setting("reduce_motion", enabled)


## v0.8.4 Settings -> Lighting (room darkening and lights; off for weak phones).
static func set_lighting(enabled: bool) -> void:
	MapLighting.lighting_enabled = enabled
	_save_setting("lighting", enabled)
	var tree := Engine.get_main_loop() as SceneTree
	var arena := tree.get_first_node_in_group("arena") if tree != null else null
	if arena != null and arena.has_method("refresh_lighting"):
		arena.refresh_lighting()


static func set_analog_movement(enabled: bool) -> void:
	analog_movement = enabled
	var config := ConfigFile.new()
	config.load(settings_file())
	config.set_value("controls", "analog_movement", enabled)
	config.save(settings_file())


static func set_combat_numbers(enabled: bool) -> void:
	CombatNumbers.enabled = enabled
	_save_setting("combat_numbers", enabled)


static func set_sound_volume(value: float) -> void:
	GameAudio.set_volume(value)
	var config := ConfigFile.new()
	config.load(settings_file())
	config.set_value("audio", "sound_volume", GameAudio.volume)
	config.save(settings_file())


static func set_joystick_opacity(value: float, joysticks: Array[Control] = []) -> void:
	joystick_opacity = clampf(value, 0.4, 1.0)
	_save_setting("joystick_opacity", joystick_opacity)
	apply_joystick_opacity(joysticks)


static func apply_joystick_opacity(joysticks: Array[Control]) -> void:
	for joystick in joysticks:
		if is_instance_valid(joystick):
			if joystick.has_method("set_idle_opacity"):
				joystick.set_idle_opacity(joystick_opacity)
			else:
				joystick.modulate.a = joystick_opacity


static func build_settings(parent: VBoxContainer, joysticks: Array[Control] = []) -> CheckButton:
	var language_row := HBoxContainer.new()
	language_row.name = "LanguageRow"
	language_row.add_theme_constant_override("separation", 10)
	parent.add_child(language_row)
	var language_label := label(Loc.t("settings.language"), 17)
	language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_row.add_child(language_label)
	for code in Loc.LANGUAGES:
		# Each language name is shown in its own language.
		var choice := button(Loc.LANGUAGE_NAMES[code], 42, GOLD, Loc.current() == code)
		choice.name = "Language_" + code
		choice.custom_minimum_size.x = 130
		choice.pressed.connect(Loc.set_language.bind(code))
		language_row.add_child(choice)
	parent.add_child(label(Loc.t("settings.visuals"), 18, GOLD))
	# v0.8.1: Combat effects and Reduce motion share one row.
	var toggles := HBoxContainer.new()
	toggles.name = "VisualToggles"
	toggles.add_theme_constant_override("separation", 10)
	parent.add_child(toggles)
	var effects := CheckButton.new()
	effects.name = "EffectsToggle"
	effects.text = Loc.t("settings.effects")
	effects.custom_minimum_size.y = 48
	effects.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effects.button_pressed = PixelVFX.effects_enabled
	effects.toggled.connect(set_effects)
	toggles.add_child(effects)
	var motion := CheckButton.new()
	motion.name = "ReduceMotionToggle"
	motion.text = Loc.t("settings.reduce_motion")
	motion.custom_minimum_size.y = 48
	motion.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	motion.button_pressed = UiAnim.reduce_motion
	motion.toggled.connect(set_reduce_motion)
	toggles.add_child(motion)
	var lighting := CheckButton.new()
	lighting.name = "LightingToggle"
	lighting.text = Loc.t("settings.lighting")
	lighting.custom_minimum_size.y = 48
	lighting.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lighting.button_pressed = MapLighting.lighting_enabled
	lighting.toggled.connect(set_lighting)
	toggles.add_child(lighting)
	# v0.8.2b: Combat numbers and Analog movement share the next row.
	var toggles_b := HBoxContainer.new()
	toggles_b.name = "FeelToggles"
	toggles_b.add_theme_constant_override("separation", 10)
	parent.add_child(toggles_b)
	var numbers := CheckButton.new()
	numbers.name = "CombatNumbersToggle"
	numbers.text = Loc.t("settings.combat_numbers")
	numbers.custom_minimum_size.y = 48
	numbers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numbers.button_pressed = CombatNumbers.enabled
	numbers.toggled.connect(set_combat_numbers)
	toggles_b.add_child(numbers)
	var analog := CheckButton.new()
	analog.name = "AnalogMovementToggle"
	analog.text = Loc.t("settings.analog_movement")
	analog.custom_minimum_size.y = 48
	analog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	analog.button_pressed = analog_movement
	analog.toggled.connect(set_analog_movement)
	toggles_b.add_child(analog)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	row.add_child(label(Loc.t("settings.joystick_opacity"), 17))
	var slider := HSlider.new()
	slider.name = "JoystickOpacity"
	slider.min_value = 0.4
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = joystick_opacity
	slider.custom_minimum_size = Vector2(165, 48)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	slider.value_changed.connect(set_joystick_opacity.bind(joysticks))
	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 12)
	parent.add_child(audio_row)
	audio_row.add_child(label(Loc.t("settings.sound_volume"), 17))
	var volume_slider := HSlider.new()
	volume_slider.name = "SoundVolume"
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value = GameAudio.volume
	volume_slider.custom_minimum_size = Vector2(165, 48)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.value_changed.connect(set_sound_volume)
	audio_row.add_child(volume_slider)
	# v0.8.5b: the autosave note shares its line with Copy boss log (alpha builds only:
	# boss.rules.fight_log = 1).
	var last_row := HBoxContainer.new()
	last_row.name = "AutosaveRow"
	last_row.add_theme_constant_override("separation", 10)
	parent.add_child(last_row)
	var autosave := label(Loc.t("settings.autosave"), MIN_TEXT, MUTED)
	autosave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	autosave.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last_row.add_child(autosave)
	if BossFightLog.enabled():
		var copy := button(Loc.t("settings.copy_boss_log"), 40)
		copy.name = "CopyBossLog"
		copy.custom_minimum_size.x = 190
		copy.add_theme_font_size_override("font_size", MIN_TEXT)
		copy.pressed.connect(func() -> void: copy.text = Loc.t("settings.copied_boss_log", {"n": BossFightLog.copy_to_clipboard()}))
		last_row.add_child(copy)
	return effects


static func build_help(parent: VBoxContainer) -> void:
	var layout := HBoxContainer.new()
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 10)
	parent.add_child(layout)
	var tabs := VBoxContainer.new()
	tabs.custom_minimum_size.x = 132
	tabs.add_theme_constant_override("separation", 4)
	layout.add_child(tabs)
	var detail := PanelContainer.new()
	detail.name = "HelpDetail"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", panel_style(Color("405b83"), Color("101e30")))
	layout.add_child(detail)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	detail.add_child(content)
	var heading := label("", 22, GOLD)
	heading.name = "HelpHeading"
	content.add_child(heading)
	var body := label("", 17)
	body.name = "HelpBody"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	# Tab label key, heading key, body key.
	var pages := [
		["help.basics.tab", "help.basics.title", "help.basics.body"],
		["help.controls.tab", "help.controls.title", "help.controls.body"],
		["help.enemies.tab", "help.enemies.title", "help.enemies.body"],
		["help.items.tab", "help.items.title", "help.items.body"],
		["help.level_up.tab", "help.level_up.title", "help.level_up.body"],
	]
	for page in pages:
		var tab := button(Loc.t(page[0]), 42, Color("4b75aa"))
		tabs.add_child(tab)
		tab.pressed.connect(_set_help_page.bind(page[1], page[2], heading, body))
	_set_help_page(pages[0][1], pages[0][2], heading, body)


static func _set_help_page(heading_key: String, body_key: String, heading: Label, body: Label) -> void:
	heading.text = Loc.t(heading_key)
	body.text = Loc.t(body_key)
