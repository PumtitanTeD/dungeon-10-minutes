extends SceneTree

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		passed += 1
		print("PASS ", description)
	else:
		failed += 1
		printerr("FAIL ", description)


func _run() -> void:
	var icon_path := String(ProjectSettings.get_setting("application/config/icon", ""))
	var icon := load(icon_path) as Texture2D
	_check(icon_path == "res://assets/pixel/app_icon.png" and icon != null and icon.get_size() == Vector2(192, 192), "original 192px Beta launcher icon loads")
	var foreground := load("res://assets/pixel/app_icon_foreground.png") as Texture2D
	var background := load("res://assets/pixel/app_icon_background.png") as Texture2D
	_check(foreground != null and background != null and foreground.get_size() == Vector2(432, 432) and background.get_size() == Vector2(432, 432), "both adaptive launcher icon layers load at 432px")
	_check(String(ProjectSettings.get_setting("application/run/main_scene", "")) == "res://scenes/menu/main_menu.tscn", "release starts in approved Main Menu")
	_check(int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) == 0, "landscape orientation retained")
	var config := ConfigFile.new()
	_check(config.load("res://export_presets.cfg") == OK, "Android export preset parses")
	_check(int(config.get_value("preset.0.options", "version/code", 0)) == 36, "v0.8.5 alpha.3 versionCode increments to 36")
	_check(String(config.get_value("preset.0.options", "version/name", "")) == "0.8.5-alpha.3", "v0.8.5 alpha.3 versionName is exact")
	_check(String(config.get_value("preset.0.options", "package/unique_name", "")) == "com.ntkkland.dungeon10", "approved package ID retained")
	_check(String(config.get_value("preset.0.options", "launcher_icons/adaptive_foreground_432x432", "")) == "res://assets/pixel/app_icon_foreground.png" and String(config.get_value("preset.0.options", "launcher_icons/adaptive_background_432x432", "")) == "res://assets/pixel/app_icon_background.png", "Android adaptive icon uses original Beta layers")
	_check(not bool(config.get_value("preset.0.options", "permissions/internet", true)) and (config.get_value("preset.0.options", "permissions/custom_permissions", PackedStringArray()) as PackedStringArray).is_empty(), "no extra Android network or custom permissions")
	var excluded := String(config.get_value("preset.0", "exclude_filter", ""))
	_check(excluded.contains("tests/*") and excluded.contains("tools/*") and excluded.contains("assets/source/*"), "QA scripts and prototype sources excluded from Beta APK")
	var menu := (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	var version_visible := false
	# v0.8.2d: the version label sits in the bottom-right side box.
	var version_label := menu.find_child("VersionLabel", true, false) as Label
	version_visible = version_label != null and version_label.text == "v0.8.5 alpha 3"
	_check(version_visible, "Main Menu shows the version (v0.8.5 alpha 3)")
	menu.queue_free()
	await process_frame
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
