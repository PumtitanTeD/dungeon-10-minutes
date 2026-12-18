extends SceneTree
## v0.8.2 in-run HUD skin (Batch 9): every HUD role applied through the UI skin map, a code-
## drawn fallback for every role when its file is missing, joystick opacity (60% idle, 100%
## touched), the new parts (heart, flask, grade stamp, boss bar, level badge) placed inside the
## screen without covering each other, in EN and TH.

const TEST_SAVE := "user://v082_hud_test_progress.cfg"
const TEST_MAP := "user://v082_hud_test_map.tres"

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var ui: M3Interface
var state: M3RunState


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func frames(count := 2) -> void:
	for _i in range(count):
		await process_frame


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	M55UiKit.set_reduce_motion(false)
	Tuning.load_from(Tuning.CSV_PATH)
	UiSkin.load_map()
	_test_art()
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _new_scene()
		await _test_skinned(language)
	Loc.set_language("en")
	await _test_joysticks()
	await _test_fallback()
	UiSkin.load_map()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MAP))
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	ui = scene.m3_interface
	state = scene.progression
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	scene.run_state = "combat"
	await frames(3)


func _test_art() -> void:
	var hud_roles := []
	for role_name in (load(UiSkin.MAP_PATH) as UiSkinMap).roles.keys():
		if String(role_name).begins_with("hud_"):
			hud_roles.append(role_name)
	var missing := hud_roles.filter(func(role_name) -> bool: return not UiSkin.has_role(role_name))
	check(hud_roles.size() == 39 and missing.is_empty(), "all 39 Batch 9 HUD roles are in the map with their files (missing %s)" % str(missing))
	check(UiSkin.role("hud_hp_frame").margins == [24, 0, 24, 0] and UiSkin.role("hud_boss_frame").margins == [64, 0, 64, 0] and UiSkin.role("hud_exp_frame").margins == [16, 0, 16, 0], "HUD 9-slice margins from the Batch 9 notes")
	var import_ok := true
	var count := 0
	for file in DirAccess.get_files_at("res://assets/ui/skin/hud"):
		if file.ends_with(".png.import"):
			count += 1
			var config := ConfigFile.new()
			import_ok = import_ok and config.load("res://assets/ui/skin/hud/" + file) == OK and not bool(config.get_value("params", "mipmaps/generate", true))
	check(import_ok and count == 39, "39 HUD textures import without mipmaps")


func _test_skinned(language: String) -> void:
	var label := "[%s]" % language
	var screen := Rect2(Vector2.ZERO, Vector2(960, 540))
	var hp := ui.get_node("HPBar") as ProgressBar
	check(hp.get_theme_stylebox("fill") is SkinStyleBox and ui.get_node_or_null("HPFrame") != null, "%s HP bar: Batch 9 frame and tiled fill" % label)
	check(ui._exp_bar.get_theme_stylebox("fill") is SkinStyleBox and ui.get_node_or_null("ExpFrame") != null, "%s EXP bar: Batch 9 frame and fill" % label)
	for plate in ["GoldPlate", "TimerPlate", "KillsPlate", "RoomPlate"]:
		check(ui.get_node_or_null(plate) != null and (ui.get_node(plate) as Panel).get_theme_stylebox("panel") is SkinStyleBox, "%s %s uses the plate art" % [label, plate])
	check(String(ui.inventory_button.get_meta("ui_skin_role", "")) == "hud_button_normal", "%s WEAPONS uses the HUD button art" % label)
	var behind := true
	for pair in [["GoldPlate", ui.gold_label], ["RoomPlate", ui.get_node("RoomLabel")], ["TimerPlate", ui.get_node("TimerLabel")], ["KillsPlate", ui.get_node("KillsLabel")]]:
		behind = behind and ui.get_node(pair[0]).get_index() < (pair[1] as Node).get_index()
	check(behind, "%s plates draw behind their labels (text stays visible)" % label)
	var dash := ui.get_node("DashButton") as Button
	check(String(dash.get_meta("ui_skin_role", "")) == "hud_dash_button_normal" and dash.get_node_or_null("DashCooldown") != null, "%s DASH uses its art and the cooldown mask" % label)
	ui._apply_static_texts()
	check(dash.text == "", "%s the DASH art keeps no text on top after the language is applied" % label)
	check(String(ui._pause_button.get_meta("ui_skin_role", "")) == "hud_pause_button_normal", "%s pause uses its art" % label)
	check(ui.get_node("MovementJoystick").base_texture != null and ui.get_node("AimJoystick").knob_texture == UiSkin.texture("hud_knob_attack"), "%s joysticks use the base and knob art" % label)
	check(String(ui.hud_skin.flask_button.get_meta("ui_skin_role", "")) == "hud_flask_button_normal", "%s flask button uses its art" % label)
	check(ui._level_badge.get_theme_stylebox("panel") is SkinStyleBox, "%s LEVEL UP badge uses the notice plate" % label)
	var filters_ok := true
	for node in [hp, ui._exp_bar, ui.inventory_button, dash, ui._pause_button, ui.hud_skin.flask_button, ui.get_node("HPFrame")]:
		filters_ok = filters_ok and (node as CanvasItem).texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
	check(filters_ok, "%s skinned HUD parts use nearest filtering" % label)
	# Placement: inside the screen, new parts not covering each other or key HUD text.
	var parts := {"heart": ui.hud_skin.heart, "timer": ui.get_node("TimerLabel"), "flask": ui.hud_skin.flask_button, "dash": dash, "level": ui.hud_skin.level_badge, "hp": ui.get_node("HPFrame"), "gold": ui.gold_label, "weapons": ui.inventory_button}
	var inside := true
	for key in parts:
		inside = inside and screen.encloses((parts[key] as Control).get_global_rect())
	check(inside, "%s every HUD part is inside the 960x540 screen" % label)
	var pairs := [["heart", "timer"], ["flask", "dash"], ["level", "hp"], ["heart", "gold"]]
	var clear := true
	var hits := []
	for pair in pairs:
		var a := (parts[pair[0]] as Control).get_global_rect().grow(-1.0)
		var b := (parts[pair[1]] as Control).get_global_rect().grow(-1.0)
		if a.intersects(b):
			clear = false
			hits.append(pair)
	check(clear, "%s the heart, flask and level badge do not cover the timer, DASH, HP or gold %s" % [label, str(hits)])
	var timer := ui.get_node("TimerLabel") as Label
	check(timer.get_minimum_size().x <= timer.size.x + 0.5, "%s the run time fits next to the heart" % label)
	# Boss bar in boss rooms.
	var boss_room: Dictionary = scene.get_current_room().duplicate()
	boss_room["type"] = DungeonGenerator.ROOM_MINI_BOSS
	scene._spawned_enemies = 0
	scene._spawn_room_enemy(boss_room)
	await frames(3)
	check(ui.hud_skin.boss_bar.visible and ui.hud_skin.boss_frame.visible and is_equal_approx(ui.hud_skin.boss_bar.value, 1.0), "%s the boss bar shows a full boss" % label)
	check(not ui.hud_skin.boss_frame.get_global_rect().intersects(ui.inventory_button.get_global_rect()), "%s the boss bar does not cover WEAPONS" % label)
	scene.clear_enemies()
	await frames(3)
	check(not ui.hud_skin.boss_bar.visible, "%s the boss bar hides without a boss" % label)


func _test_joysticks() -> void:
	await _new_scene()
	var stick := ui.get_node("MovementJoystick")
	M55UiKit.read_settings()
	check(is_equal_approx(M55UiKit.joystick_opacity, 0.6), "idle joystick opacity defaults to 60% (no saved setting)")
	M55UiKit.set_joystick_opacity(0.6, [stick, ui.get_node("AimJoystick")])
	check(is_equal_approx(stick.modulate.a, 0.6), "joysticks are 60% opaque when idle")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = stick.get_global_rect().get_center()
	stick._unhandled_input(touch)
	check(is_equal_approx(stick.modulate.a, 1.0) and stick.is_touched(), "joysticks are 100% while touched")
	touch.pressed = false
	stick._unhandled_input(touch)
	check(is_equal_approx(stick.modulate.a, 0.6), "back to 60% on release")


func _test_fallback() -> void:
	var map := (load(UiSkin.MAP_PATH) as UiSkinMap).duplicate(true) as UiSkinMap
	for role_name in map.roles.keys():
		if String(role_name).begins_with("hud_"):
			map.roles[role_name]["file"] = "hud/missing_%s.png" % role_name
	ResourceSaver.save(map, TEST_MAP)
	UiSkin.load_map(TEST_MAP)
	await _new_scene()
	var hp := ui.get_node("HPBar") as ProgressBar
	check(hp.get_theme_stylebox("fill") is StyleBoxFlat and ui.get_node_or_null("HPFrame") == null, "fallback: HP bar keeps the code-drawn style")
	check(ui.get_node_or_null("GoldPlate") == null and not ui.inventory_button.has_meta("ui_skin_role"), "fallback: no plates, WEAPONS keeps its style")
	var dash := ui.get_node("DashButton") as Button
	check(dash.text != "" and dash.get_node_or_null("DashCooldown") == null, "fallback: DASH keeps its text button")
	check(ui._pause_button.text == "II", "fallback: pause keeps its II text")
	check(ui.get_node("MovementJoystick").base_texture == null, "fallback: joysticks are drawn in code")
	check(ui.hud_skin.flask_button.icon != null and not ui.hud_skin.flask_button.has_meta("ui_skin_role"), "fallback: the flask button uses the heal icon")
	scene.elapsed_time = 610.0
	await frames(3)
	check(not ui.hud_skin.heart_art.visible and ui.hud_skin.heart.draw_heart, "fallback: the heart is drawn in code (Frenzy colour)")
	state.record_grade(1, "combat", 99.0, 0, false)
	ui.hud_skin.show_grade(state.room_grades[0])
	check(ui.hud_skin.grade_stamp.visible and ui.hud_skin.grade_letter.text == "S" and ui.hud_skin.grade_stamp.get_node("GradeBadge") is Panel, "fallback: the grade stamp draws its own badge")
	scene.queue_free()
	await frames(2)
