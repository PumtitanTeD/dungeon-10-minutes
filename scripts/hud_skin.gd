class_name HudSkin
extends Node
## v0.8.2 in-run HUD: skins the HUD through the UI skin map (Batch 9 art, roles "hud_*") and
## builds the new parts: Heart Clock icon (+ Frenzy vignette and heartbeat), flask button,
## grade stamp, boss bar, dash cooldown and level badge. Every part has a code-drawn fallback
## when its art file is missing (UiSkin.has_role / texture return nothing).

## v0.8.2b HUD top row: gold | heart | timer, room | kills; wider room plate (no overlap).
const HEART_RECT := Rect2(457, 17, 28, 28)
const GOLD_PLATE := Rect2(270, 17, 184, 28)
const TIMER_PLATE := Rect2(487, 17, 100, 28)
const ROOM_PLATE := Rect2(270, 46, 214, 28)
const KILLS_PLATE := Rect2(487, 46, 100, 28)
const FLASK_RECT := Rect2(566, 446, 64, 64)
const BOSS_BAR_RECT := Rect2(270, 76, 340, 32)
const GRADE_SIZE := 76.0
const GRADE_COLORS := {"S": Color("ffd75e"), "A": Color("8fe39c"), "B": Color("8cc6ff"), "C": Color("d6d0c4"), "D": Color("ff8c7a")}

var ui: M3Interface
var skinned := false
var heart: Control
var heart_art: TextureRect
var frenzy_vignette: ColorRect
var flask_button: Button
var flask_count: Label
var grade_stamp: Control
var grade_letter: Label
var boss_bar: ProgressBar
var boss_frame: Panel
var dash_cooldown: TextureProgressBar
var level_badge: Control
var level_badge_label: Label
## v0.8.2c Astral Charge star (code-drawn) beside the level badge while charged.
var charge_icon: Control
var stage := -1
var frenzy := false
var _heart_clock := 0.0
var _heart_mood := "calm"
var _boss: Node


func setup(owner_ui: M3Interface) -> void:
	ui = owner_ui
	name = "HudSkin"
	_build_heart()
	_build_frenzy_vignette()
	_build_flask()
	_build_grade_stamp()
	_build_boss_bar()
	_build_level_badge()
	_build_charge_icon()
	apply_skin()


func _ready() -> void:
	# Runs while paused so the heartbeat stops with the pause menu and card screens.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var controller: Node = ui.controller if ui != null else null
	if controller == null:
		return
	var running: bool = not get_tree().paused and controller.run_state in ["spawning", "combat", "cleared"]
	update_clock(controller.clock_time(), delta, running)
	update_hud(controller)


static func has_art() -> bool:
	return UiSkin.has_role("hud_hp_frame")


# --- skin for the existing HUD ----------------------------------------------------------------

## Batch 9 art on the HP/EXP bars, plates, HUD buttons, DASH, pause, joysticks and badges.
## Each role is applied only when its file exists (the code-drawn style stays otherwise).
func apply_skin() -> void:
	skinned = has_art()
	var hp := ui.get_node("HPBar") as ProgressBar
	if UiSkin.has_role("hud_hp_frame") and UiSkin.has_role("hud_hp_fill"):
		_frame_behind(hp, "hud_hp_frame", "HPFrame", Rect2(80, 40, 175, 22))
		ui._place(hp, 86, 46, 249, 56)
		ui._place(ui._hp_trail, 86, 46, 249, 56)
		for bar in [hp, ui._hp_trail]:
			bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
			bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hp.add_theme_stylebox_override("fill", UiSkin.style_box("hud_hp_fill"))
		ui.set_trail_role("hud_hp_trail")
	if UiSkin.has_role("hud_exp_frame") and UiSkin.has_role("hud_exp_fill"):
		_frame_behind(ui._exp_bar, "hud_exp_frame", "ExpFrame", Rect2(80, 87, 175, 12))
		ui._place(ui._exp_bar, 84, 90, 251, 96)
		ui._exp_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
		ui._exp_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ui._exp_bar.add_theme_stylebox_override("fill", UiSkin.style_box("hud_exp_fill"))
		ui._place(ui._tier_label, 64, 99, 255, 123)
	if UiSkin.has_role("hud_counter_plate"):
		_plate("hud_counter_plate", "GoldPlate", GOLD_PLATE)
		_plate("hud_counter_plate", "TimerPlate", TIMER_PLATE)
		_plate("hud_counter_plate", "KillsPlate", KILLS_PLATE)
	if UiSkin.has_role("hud_room_plate"):
		_plate("hud_room_plate", "RoomPlate", ROOM_PLATE)
	if UiSkin.has_role("hud_counter_plate") or UiSkin.has_role("hud_room_plate"):
		clear_old_label_boxes()
	if UiSkin.has_role("hud_button_normal"):
		for button in [ui.inventory_button, ui.shop_button, ui.treasure_button]:
			_skin_hud_button(button)
	if UiSkin.has_role("hud_notice_plate"):
		ui._level_badge.add_theme_stylebox_override("panel", UiSkin.style_box("hud_notice_plate"))
	_skin_icon_button(ui.get_node("DashButton") as Button, "hud_dash_button_normal", "hud_dash_button_pressed")
	if UiSkin.has_role("hud_dash_button_normal"):
		var dash := ui.get_node("DashButton") as Button
		ui._place(dash, 646, 430, 734, 518)
		dash.text = ""
		_build_dash_cooldown(dash)
	if _skin_icon_button(ui._pause_button, "hud_pause_button_normal", "hud_pause_button_pressed"):
		ui._pause_button.text = ""
		ui._pause_button.offset_left = -64.0
		ui._pause_button.offset_bottom = 62.0
	for pair in [["MovementJoystick", "hud_knob_move"], ["AimJoystick", "hud_knob_attack"]]:
		var stick := ui.get_node(pair[0])
		if UiSkin.has_role("hud_joystick_base") and UiSkin.has_role(pair[1]):
			stick.base_texture = UiSkin.texture("hud_joystick_base")
			stick.knob_texture = UiSkin.texture(pair[1])
			stick.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			stick.queue_redraw()
	refresh_flask()


func _frame_behind(control: Control, role_name: String, node_name: String, rect: Rect2) -> Panel:
	var frame := Panel.new()
	frame.name = node_name
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", UiSkin.style_box(role_name))
	ui.add_child(frame)
	ui.move_child(frame, control.get_index())
	ui._place(frame, rect.position.x, rect.position.y, rect.end.x, rect.end.y)
	frame.set_meta("ui_skin_role", role_name)
	return frame


## v0.8.5b (owner phone test): the labels on the Batch 9 plates still had the old code-drawn
## dark box (main.tscn StyleBoxFlat_hud), drawn over the plate art. Every plate label is now
## transparent and the gold text starts GOLD_TEXT_GAP px after the gold icon.
const PLATE_LABELS := ["GoldLabel", "ProgressLabel", "RoomLabel", "TimerLabel", "KillsLabel"]
const GOLD_TEXT_GAP := 8.0


func clear_old_label_boxes() -> void:
	for label_name in PLATE_LABELS:
		var label := ui.get_node_or_null(label_name) as Control
		if label != null:
			label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var icon_end: float = ui._gold_icon.offset_right
	ui._place(ui.gold_label, icon_end + GOLD_TEXT_GAP, GOLD_PLATE.position.y + 2.0, GOLD_PLATE.end.x - 6.0, GOLD_PLATE.end.y - 1.0)
	ui.gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Plates sit behind every HUD label (before the HP bar in draw order).
func _plate(role_name: String, node_name: String, rect: Rect2) -> void:
	var plate := _frame_behind(ui.gold_label, role_name, node_name, rect)
	ui.move_child(plate, ui.get_node("HPBar").get_index())


func _skin_hud_button(button: Button) -> void:
	var normal := UiSkin.style_box("hud_button_normal")
	var pressed := UiSkin.style_box("hud_button_pressed") if UiSkin.has_role("hud_button_pressed") else normal
	for state_name in ["normal", "hover", "focus"]:
		button.add_theme_stylebox_override(state_name, normal if state_name != "focus" else StyleBoxEmpty.new())
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_color_override("font_color", UiSkin.font_color("hud_button_normal", M55UiKit.CREAM))
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("ui_skin_role", "hud_button_normal")


## Whole-image button art (DASH, pause, flask) scaled to the button. True when applied.
func _skin_icon_button(button: Button, normal_role: String, pressed_role: String, disabled_role := "") -> bool:
	if button == null or not UiSkin.has_role(normal_role):
		return false
	var normal := _texture_box(normal_role)
	var pressed := _texture_box(pressed_role) if UiSkin.has_role(pressed_role) else normal
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	if disabled_role != "" and UiSkin.has_role(disabled_role):
		button.add_theme_stylebox_override("disabled", _texture_box(disabled_role))
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("ui_skin_role", normal_role)
	return true


static func _texture_box(role_name: String) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = UiSkin.texture(role_name)
	return box


func _build_dash_cooldown(dash: Button) -> void:
	if not UiSkin.has_role("hud_dash_cooldown_mask") or dash.has_node("DashCooldown"):
		return
	dash_cooldown = TextureProgressBar.new()
	dash_cooldown.name = "DashCooldown"
	dash_cooldown.texture_progress = UiSkin.texture("hud_dash_cooldown_mask")
	dash_cooldown.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
	dash_cooldown.nine_patch_stretch = true
	dash_cooldown.tint_progress = Color(0.02, 0.03, 0.06, 0.62)
	dash_cooldown.max_value = 1.0
	dash_cooldown.step = 0.0
	dash_cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_cooldown.anchor_right = 1.0
	dash_cooldown.anchor_bottom = 1.0
	dash.add_child(dash_cooldown)


# --- Heart Clock ------------------------------------------------------------------------------

func _build_heart() -> void:
	heart = HeartIcon.new()
	heart.name = "HeartClock"
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(heart)
	ui._place(heart, HEART_RECT.position.x, HEART_RECT.position.y, HEART_RECT.end.x, HEART_RECT.end.y)
	heart.pivot_offset = HEART_RECT.size * 0.5
	heart_art = TextureRect.new()
	heart_art.name = "HeartArt"
	heart_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	heart_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart_art.anchor_right = 1.0
	heart_art.anchor_bottom = 1.0
	heart.add_child(heart_art)


## v0.8.2b: red only on the outer clock.frenzy_edge of the screen, soft falloff, peak
## clock.frenzy_vignette (lower than before).
func _build_frenzy_vignette() -> void:
	frenzy_vignette = CombatFeel.edge_tint("FrenzyVignette", Color(0.9, 0.08, 0.06), GameData.feedback().frenzy_edge)
	ui.add_child(frenzy_vignette)
	ui.move_child(frenzy_vignette, 0)


## Called every frame with the run time: stage, mood, pulse speed, Frenzy edge and heartbeat.
func update_clock(run_time: float, delta: float, running: bool) -> void:
	var difficulty := GameData.difficulty()
	var new_stage := difficulty.heart_stage(run_time)
	var in_frenzy := difficulty.in_frenzy(run_time)
	if new_stage != stage:
		if stage >= 0 and new_stage > stage:
			_pulse_stage_change()
		stage = new_stage
	_heart_mood = "frenzy" if in_frenzy else ("fast" if stage >= 3 else "calm")
	if in_frenzy != frenzy:
		frenzy = in_frenzy
		frenzy_vignette.visible = frenzy
	GameAudio.set_heartbeat(frenzy and running, difficulty.clock_heartbeat_db)
	var fps := difficulty.clock_pulse_fps + difficulty.clock_pulse_fps_per_stage * stage
	if running and not UiAnim.reduce_motion:
		_heart_clock += delta * fps
	var frame := posmod(floori(_heart_clock), 4) if not UiAnim.reduce_motion else 0
	var texture := UiSkin.texture("hud_heart_%s_%02d" % [_heart_mood, frame])
	heart_art.texture = texture
	heart_art.visible = texture != null
	(heart as HeartIcon).set_state(_heart_mood, 0.0 if UiAnim.reduce_motion else fmod(_heart_clock, 4.0) / 4.0, texture == null)
	if frenzy:
		# Faint red edge; it breathes with the heart (steady with Reduce motion).
		var beat := 0.0 if UiAnim.reduce_motion else 0.25 * sin(_heart_clock * TAU / 4.0)
		frenzy_vignette.modulate.a = difficulty.clock_frenzy_vignette * (1.0 + beat)
		(frenzy_vignette.material as ShaderMaterial).set_shader_parameter("edge", GameData.feedback().frenzy_edge)


func _pulse_stage_change() -> void:
	if UiAnim.reduce_motion:
		return
	var motion := UiAnim.tween(heart)
	motion.tween_property(heart, "scale", Vector2.ONE * 1.4, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_property(heart, "scale", Vector2.ONE, 0.2)


# --- flask -------------------------------------------------------------------------------------

func _build_flask() -> void:
	flask_button = M55UiKit.button("", int(FLASK_RECT.size.y), Color("c64f55"))
	flask_button.name = "FlaskButton"
	flask_button.icon = UiIcons.texture(UiIcons.HEAL)
	flask_button.expand_icon = true
	flask_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flask_button.add_theme_constant_override("icon_max_width", 34)
	ui.add_child(flask_button)
	ui._place(flask_button, FLASK_RECT.position.x, FLASK_RECT.position.y, FLASK_RECT.end.x, FLASK_RECT.end.y)
	flask_count = M55UiKit.label("", M55UiKit.MIN_TEXT, Color.WHITE)
	flask_count.name = "FlaskCount"
	flask_count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	flask_count.add_theme_constant_override("outline_size", 5)
	flask_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	flask_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flask_count.anchor_left = 1.0
	flask_count.anchor_right = 1.0
	flask_count.anchor_top = 1.0
	flask_count.anchor_bottom = 1.0
	flask_count.offset_left = -30.0
	flask_count.offset_right = -4.0
	flask_count.offset_top = -24.0
	flask_count.offset_bottom = 0.0
	flask_button.add_child(flask_count)
	if _skin_icon_button(flask_button, "hud_flask_button_normal", "hud_flask_button_pressed", "hud_flask_button_empty"):
		flask_button.icon = null


func refresh_flask() -> void:
	if flask_button == null or ui.state == null:
		return
	var count: int = ui.state.flasks
	flask_count.text = "×%d" % count
	# v0.8.2b Cursed twist: no flasks in this room (the button greys out).
	flask_button.disabled = count <= 0 or ui.state.flasks_blocked
	flask_button.modulate = Color(0.75, 0.55, 0.95) if ui.state.flasks_blocked else Color.WHITE
	if UiSkin.has_role("hud_flask_button_empty") and flask_button.has_meta("ui_skin_role"):
		var normal_role := "hud_flask_button_normal" if count > 0 else "hud_flask_button_empty"
		var box := _texture_box(normal_role)
		flask_button.add_theme_stylebox_override("normal", box)
		flask_button.add_theme_stylebox_override("hover", box)


# --- grade stamp ----------------------------------------------------------------------------

func _build_grade_stamp() -> void:
	grade_stamp = Control.new()
	grade_stamp.name = "GradeStamp"
	grade_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_stamp.visible = false
	ui.add_child(grade_stamp)
	var center := Vector2(M3Interface.CLEAR_BANNER_RECT.get_center().x, M3Interface.CLEAR_BANNER_RECT.end.y + GRADE_SIZE * 0.5 + 6.0)
	ui._place(grade_stamp, center.x - GRADE_SIZE * 0.5, center.y - GRADE_SIZE * 0.5, center.x + GRADE_SIZE * 0.5, center.y + GRADE_SIZE * 0.5)
	grade_stamp.pivot_offset = Vector2.ONE * GRADE_SIZE * 0.5
	if UiSkin.has_role("hud_grade_badge_glow"):
		var glow := _art("hud_grade_badge_glow", "GradeGlow")
		glow.offset_left = -14.0
		glow.offset_top = -14.0
		glow.offset_right = 14.0
		glow.offset_bottom = 14.0
		grade_stamp.add_child(glow)
	if UiSkin.has_role("hud_grade_badge"):
		grade_stamp.add_child(_art("hud_grade_badge", "GradeBadge"))
	else:
		var plate := Panel.new()
		plate.name = "GradeBadge"
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := M55UiKit.panel_style(M55UiKit.GOLD, Color("141c28"))
		style.set_corner_radius_all(int(GRADE_SIZE * 0.5))
		plate.add_theme_stylebox_override("panel", style)
		plate.anchor_right = 1.0
		plate.anchor_bottom = 1.0
		grade_stamp.add_child(plate)
	grade_letter = M55UiKit.label("", 40, M55UiKit.GOLD)
	grade_letter.name = "GradeLetter"
	grade_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grade_letter.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.95))
	grade_letter.add_theme_constant_override("outline_size", 6)
	grade_letter.anchor_right = 1.0
	grade_letter.anchor_bottom = 1.0
	grade_stamp.add_child(grade_letter)


func _art(role_name: String, node_name: String) -> TextureRect:
	var art := TextureRect.new()
	art.name = node_name
	art.texture = UiSkin.texture(role_name)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.anchor_right = 1.0
	art.anchor_bottom = 1.0
	return art


## The letter (drawn by the font) stamps in on the badge.
func show_grade(entry: Dictionary) -> void:
	var letter := String(entry.get("grade", ""))
	if letter == "":
		return
	grade_letter.text = letter
	grade_letter.add_theme_color_override("font_color", GRADE_COLORS.get(letter, M55UiKit.GOLD))
	grade_stamp.visible = true
	grade_stamp.scale = Vector2.ONE
	UiAnim.stamp(grade_stamp)


func hide_grade() -> void:
	grade_stamp.visible = false


# --- boss bar and level badge -------------------------------------------------------------------

func _build_boss_bar() -> void:
	boss_frame = Panel.new()
	boss_frame.name = "BossBarFrame"
	boss_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boss_frame.visible = false
	ui.add_child(boss_frame)
	ui._place(boss_frame, BOSS_BAR_RECT.position.x, BOSS_BAR_RECT.position.y, BOSS_BAR_RECT.end.x, BOSS_BAR_RECT.end.y)
	boss_bar = ProgressBar.new()
	boss_bar.name = "BossBar"
	boss_bar.show_percentage = false
	boss_bar.max_value = 1.0
	boss_bar.step = 0.0
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boss_bar.visible = false
	ui.add_child(boss_bar)
	if UiSkin.has_role("hud_boss_frame") and UiSkin.has_role("hud_boss_fill"):
		boss_frame.add_theme_stylebox_override("panel", UiSkin.style_box("hud_boss_frame"))
		boss_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
		boss_bar.add_theme_stylebox_override("fill", UiSkin.style_box("hud_boss_fill"))
		ui._place(boss_bar, BOSS_BAR_RECT.position.x + 30, BOSS_BAR_RECT.position.y + 9, BOSS_BAR_RECT.end.x - 30, BOSS_BAR_RECT.end.y - 9)
	else:
		boss_frame.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("b88c5b"), Color("141c28")))
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("c64f55")
		boss_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
		boss_bar.add_theme_stylebox_override("fill", fill)
		ui._place(boss_bar, BOSS_BAR_RECT.position.x + 6, BOSS_BAR_RECT.position.y + 8, BOSS_BAR_RECT.end.x - 6, BOSS_BAR_RECT.end.y - 8)


func _build_level_badge() -> void:
	level_badge = Control.new()
	level_badge.name = "LevelBadge"
	level_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(level_badge)
	ui._place(level_badge, 50, 54, 76, 80)
	if UiSkin.has_role("hud_level_badge"):
		level_badge.add_child(_art("hud_level_badge", "LevelBadgeArt"))
	else:
		var plate := Panel.new()
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override("panel", M55UiKit.panel_style(M55UiKit.GOLD, Color("141c28")))
		plate.anchor_right = 1.0
		plate.anchor_bottom = 1.0
		level_badge.add_child(plate)
	level_badge_label = M55UiKit.label("", M55UiKit.MIN_TEXT, Color("fff1c2"))
	level_badge_label.name = "LevelBadgeText"
	level_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_badge_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	level_badge_label.add_theme_constant_override("outline_size", 4)
	level_badge_label.anchor_right = 1.0
	level_badge_label.anchor_bottom = 1.0
	level_badge_label.offset_top = -2.0
	level_badge.add_child(level_badge_label)


## Under the level badge, left of the EXP bar (clear of the portrait and the EXP text).
func _build_charge_icon() -> void:
	charge_icon = ChargeStar.new()
	charge_icon.name = "AstralChargeIcon"
	charge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	charge_icon.visible = false
	ui.add_child(charge_icon)
	ui._place(charge_icon, 59, 81, 77, 99)


## Per frame: boss bar, dash cooldown, level badge and flask count.
func update_hud(controller: Node) -> void:
	if ui.state != null:
		level_badge_label.text = str(ui.state.level)
	if charge_icon != null:
		charge_icon.visible = ui.player != null and ui.player.has_method("has_astral_charge") and ui.player.has_astral_charge() and ui.get_node("HPBar").visible
	if not is_instance_valid(_boss) or _boss.is_queued_for_deletion() or (_boss.has_method("is_dead") and _boss.is_dead()):
		_boss = ui.get_tree().get_first_node_in_group("bosses")
		if _boss != null and _boss.has_method("is_dead") and _boss.is_dead():
			_boss = null
	var show_boss: bool = _boss != null and controller.run_state in ["spawning", "combat"] and ui.get_node("HPBar").visible
	boss_frame.visible = show_boss
	boss_bar.visible = show_boss
	if show_boss:
		var health: HealthComponent = _boss.get_node_or_null("Health")
		if health != null:
			boss_bar.value = health.current_health / maxf(1.0, health.max_health)
	if dash_cooldown != null and ui.player != null:
		var cooldown: float = ui.player.dash_cooldown if "dash_cooldown" in ui.player else 1.0
		dash_cooldown.value = clampf(ui.player._dash_cooldown_remaining / maxf(0.01, cooldown), 0.0, 1.0)


## v0.8.2c Astral Charge: a small four-point star that twinkles while the charge is up.
class ChargeStar extends Control:
	var _time := 0.0

	func _process(delta: float) -> void:
		if visible:
			_time += delta
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 * (0.9 + 0.1 * sin(_time * 8.0))
		var inner := r * 0.32
		var points := PackedVector2Array()
		for index in range(8):
			var angle := -PI * 0.5 + PI * 0.25 * index
			points.append(c + Vector2.RIGHT.rotated(angle) * (r if index % 2 == 0 else inner))
		draw_colored_polygon(points, Color("1b3550"))
		var core := PackedVector2Array()
		for point in points:
			core.append(c + (point - c) * 0.72)
		draw_colored_polygon(core, Color("9fe7ff"))
		draw_circle(c, inner * 0.6, Color("fffbe0"))


## Code-drawn heart (fallback when the heart art is missing): colour by mood, beat by phase.
class HeartIcon extends Control:
	var mood := "calm"
	var phase := 0.0
	var draw_heart := true

	func set_state(new_mood: String, new_phase: float, fallback: bool) -> void:
		mood = new_mood
		phase = new_phase
		draw_heart = fallback
		queue_redraw()

	func _draw() -> void:
		if not draw_heart:
			return
		var color: Color = {"calm": Color("a8343f"), "fast": Color("d8414c"), "frenzy": Color("ff3b3b")}.get(mood, Color("a8343f"))
		var beat := 1.0 + 0.12 * maxf(0.0, sin(phase * TAU))
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.25 * beat
		draw_circle(c + Vector2(-r * 0.55, -r * 0.3), r * 0.62, color)
		draw_circle(c + Vector2(r * 0.55, -r * 0.3), r * 0.62, color)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.15, -r * 0.1), c + Vector2(r * 1.15, -r * 0.1), c + Vector2(0, r * 1.25)]), color)
