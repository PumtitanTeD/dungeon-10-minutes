class_name UiSkin
extends RefCounted
## v0.8.1 central UI skin (docs/v082-art-polish-plan.md, "Code first").
## data/ui_skin/ui_skin_map.tres maps UI roles to art; this builds ONE Theme from it (a type
## variation per role, made of SkinStyleBox 9-slices) and applies roles to controls.
## Fallback: a role whose file is missing is not in the Theme, and apply_* leaves the control
## with its code-drawn M55UiKit style. Replacing art is a file drop-in (same PNG name); 9-slice
## margins live in the map, never in code.
## Used only by the level-up, upgrade, path, reward, rest and event screens.

const MAP_PATH := "res://data/ui_skin/ui_skin_map.tres"
const RARITY_GEMS := ["gem_common", "gem_uncommon", "gem_rare", "gem_epic", "gem_legendary", "gem_mythic", "gem_divine"]
## Ribbon per screen kind: gold=level-up, blue=upgrade, bronze=path, green=rest/heal,
## red=boss/Hardcore, stone=neutral.
const RIBBONS := {"level": "ribbon_gold", "upgrade": "ribbon_blue", "path": "ribbon_bronze", "rest": "ribbon_green", "boss": "ribbon_red", "neutral": "ribbon_stone"}
## Ornaments: hidden when the free space beside the modal is below this (UI px).
const ORNAMENT_MIN_WIDTH := 56.0
const BUTTON_STATES := ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]
const DISABLED_TINT := Color(0.62, 0.62, 0.66, 1.0)

static var _map: UiSkinMap
static var _theme: Theme
static var _textures: Dictionary = {}
## Roles whose file was not found at the last load (they use the fallback style).
static var missing: Array[String] = []


## (Re)loads the map and rebuilds the Theme. `path` lets tests use another map.
static func load_map(path := MAP_PATH) -> void:
	_map = load(path) as UiSkinMap if ResourceLoader.exists(path) else null
	if _map == null:
		push_warning("UiSkin: map %s not found (code-drawn style everywhere)" % path)
		_map = UiSkinMap.new()
	_textures.clear()
	missing.clear()
	for role_name in _map.roles.keys():
		var file := _map.folder.path_join(String(_map.roles[role_name].get("file", "")))
		var texture: Texture2D = load(file) as Texture2D if ResourceLoader.exists(file) else null
		if texture == null:
			missing.append(String(role_name))
		else:
			_textures[role_name] = texture
	if not missing.is_empty():
		push_warning("UiSkin: no art for %s (code-drawn fallback used)" % ", ".join(missing))
	_theme = _build_theme()


static func _ensure() -> void:
	if _map == null:
		load_map()


## The one skin Theme. Type variation names: "Skin_<role>".
static func theme() -> Theme:
	_ensure()
	return _theme


static func has_role(role_name: String) -> bool:
	_ensure()
	return _textures.has(role_name)


static func texture(role_name: String) -> Texture2D:
	_ensure()
	return _textures.get(role_name)


static func role(role_name: String) -> Dictionary:
	_ensure()
	return _map.roles.get(role_name, {})


## Text colour on a role's art (hex string or Color in the map).
static func font_color(role_name: String, fallback: Color) -> Color:
	var value: Variant = role(role_name).get("font_color", fallback)
	if value is Color:
		return value
	var text := String(value)
	return Color.html(text) if Color.html_is_valid(text) else fallback


static func variation(role_name: String) -> StringName:
	return StringName("Skin_" + role_name)


## A fresh 9-slice for a role (null when its art is missing).
static func style_box(role_name: String) -> SkinStyleBox:
	_ensure()
	if not _textures.has(role_name):
		return null
	var data := role(role_name)
	var box := SkinStyleBox.new()
	box.texture = _textures[role_name]
	var margins: Array = data.get("margins", [0, 0, 0, 0])
	box.margin_left = float(margins[0])
	box.margin_top = float(margins[1])
	box.margin_right = float(margins[2])
	box.margin_bottom = float(margins[3])
	box.art_scale = float(data.get("scale", 0.5))
	var tile: Array = data.get("tile", [true, true])
	box.tile_horizontal = bool(tile[0])
	box.tile_vertical = bool(tile[1])
	box.expand = float(data.get("expand", 0.0))
	var content: Array = data.get("content", [0, 0, 0, 0])
	box.content_margin_left = float(content[0])
	box.content_margin_top = float(content[1])
	box.content_margin_right = float(content[2])
	box.content_margin_bottom = float(content[3])
	return box


static func _build_theme() -> Theme:
	var result := Theme.new()
	for role_name in _textures.keys():
		var type_name := variation(role_name)
		var box := style_box(role_name)
		if box == null or not role(role_name).has("margins"):
			continue
		var name := String(role_name)
		if name.begins_with("card_") and name != "card_selected_glow":
			result.set_type_variation(type_name, &"Button")
			for state_name in BUTTON_STATES:
				result.set_stylebox(state_name, type_name, _tinted(box, DISABLED_TINT) if state_name == "disabled" else box)
			result.set_stylebox("focus", type_name, StyleBoxEmpty.new())
		elif name.begins_with("button_"):
			result.set_type_variation(type_name, &"Button")
			result.set_stylebox("normal", type_name, box)
			result.set_stylebox("hover", type_name, box)
			result.set_stylebox("focus", type_name, StyleBoxEmpty.new())
			var color := font_color(role_name, M55UiKit.CREAM)
			for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				result.set_color(color_name, type_name, color)
		elif name.begins_with("ribbon_"):
			result.set_type_variation(type_name, &"Label")
			result.set_stylebox("normal", type_name, box)
			result.set_color("font_color", type_name, font_color(role_name, M55UiKit.CREAM))
		else:
			result.set_type_variation(type_name, &"Panel")
			result.set_stylebox("panel", type_name, box)
	return result


static func _tinted(box: SkinStyleBox, tint: Color) -> SkinStyleBox:
	var copy := box.duplicate() as SkinStyleBox
	copy.modulate_color = tint
	return copy


static func _stylebox(role_name: String, state_name: String) -> StyleBox:
	var type_name := variation(role_name)
	if not theme().has_stylebox(state_name, type_name):
		return null
	return theme().get_stylebox(state_name, type_name)


# --- apply helpers (each one is a no-op when the role's art is missing) ------------------------

## Card frame + selected glow on a card button. `content` is the card's content box: it is
## moved inside the frame's text area. Returns true when the art was applied.
static func apply_card(card: Button, role_name: String, content: Control = null) -> bool:
	if card == null or _stylebox(role_name, "normal") == null:
		return false
	for state_name in BUTTON_STATES:
		card.add_theme_stylebox_override(state_name, _stylebox(role_name, state_name))
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.set_meta("ui_skin_role", role_name)
	if content != null:
		var inset: Array = role(role_name).get("content", [0, 0, 0, 0])
		content.offset_left = float(inset[0])
		content.offset_top = float(inset[1])
		content.offset_right = -float(inset[2])
		content.offset_bottom = -float(inset[3])
	_add_glow(card)
	return true


## card_selected_glow behind the card, `expand` art px outside it on every side (centred:
## 400x560 glow on the 360x520 card = offset -20,-20). Shown while pressed and on pick.
static func _add_glow(card: Button) -> void:
	var box := _stylebox("card_selected_glow", "panel")
	if box == null or card.has_node("CardGlow"):
		return
	var glow := Panel.new()
	glow.name = "CardGlow"
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.show_behind_parent = true
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glow.anchor_right = 1.0
	glow.anchor_bottom = 1.0
	glow.add_theme_stylebox_override("panel", box)
	glow.visible = false
	card.add_child(glow)
	card.button_down.connect(set_glow.bind(card, true))
	card.button_up.connect(set_glow.bind(card, false))


static func set_glow(card: Control, shown: bool) -> void:
	if card == null or not is_instance_valid(card):
		return
	var glow := card.get_node_or_null("CardGlow") as Control
	if glow != null:
		glow.visible = shown


## Skinned button (primary = gold). A disabled primary uses button_disabled.
static func apply_button(button: Button, primary := false) -> bool:
	var normal_role := "button_primary" if primary else "button_normal"
	var pressed_role := "button_primary_pressed" if primary else "button_pressed"
	var normal := _stylebox(normal_role, "normal")
	if button == null or normal == null:
		return false
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var pressed := _stylebox(pressed_role, "normal")
	if pressed != null:
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover_pressed", pressed)
	var disabled := _stylebox("button_disabled", "normal")
	if disabled != null:
		button.add_theme_stylebox_override("disabled", disabled)
	var color := font_color(normal_role, M55UiKit.CREAM)
	for color_name in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, color)
	var pressed_color := font_color(pressed_role, color)
	button.add_theme_color_override("font_pressed_color", pressed_color)
	button.add_theme_color_override("font_hover_pressed_color", pressed_color)
	button.add_theme_color_override("font_disabled_color", font_color("button_disabled", Color("7c8790")))
	button.add_theme_color_override("icon_normal_color", Color.WHITE)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("ui_skin_role", normal_role)
	return true


## Title ribbon on a Label (fixed height from the map, text centred on the art).
static func apply_ribbon(label: Label, ribbon_role: String) -> bool:
	var box := _stylebox(ribbon_role, "normal")
	if label == null or box == null:
		return false
	label.add_theme_stylebox_override("normal", box)
	label.add_theme_color_override("font_color", font_color(ribbon_role, M55UiKit.CREAM))
	label.custom_minimum_size.y = float(role(ribbon_role).get("height", 48))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.set_meta("ui_skin_role", ribbon_role)
	return true


## Modal frame on a PanelContainer.
static func apply_modal(panel: Control) -> bool:
	var box := _stylebox("modal_panel", "panel")
	if panel == null or box == null:
		return false
	panel.add_theme_stylebox_override("panel", box)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.set_meta("ui_skin_role", "modal_panel")
	return true


## Ornament rects beside a modal of width `modal_width` centred on a screen `screen_width`
## wide: {"width", "height", "visible"}. They scale down (aspect kept) to the free side
## space, never overlap the modal, and hide below ORNAMENT_MIN_WIDTH.
static func ornament_size(screen_width: float, modal_width: float) -> Dictionary:
	var art := texture("modal_ornament_left")
	if art == null:
		return {"width": 0.0, "height": 0.0, "visible": false}
	var scale := float(role("modal_ornament_left").get("scale", 0.5))
	var full := art.get_size() * scale
	var free := floorf((screen_width - modal_width) * 0.5)
	if free < ORNAMENT_MIN_WIDTH:
		return {"width": 0.0, "height": 0.0, "visible": false}
	var width := minf(full.x, free)
	return {"width": width, "height": width * full.y / full.x, "visible": true}


## Rarity gem (24x24 UI) in the top-right corner of a card or button. The button's text area
## gets extra right padding so text never runs under the gem.
static func add_gem(button: Button, rarity: int) -> bool:
	var gem_role: String = RARITY_GEMS[clampi(rarity, 0, RARITY_GEMS.size() - 1)]
	var art := texture(gem_role)
	if button == null or art == null:
		return false
	var size := art.get_size() * float(role(gem_role).get("scale", 0.5))
	var gem := TextureRect.new()
	gem.name = "RarityGem"
	gem.texture = art
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.anchor_left = 1.0
	gem.anchor_right = 1.0
	gem.offset_left = -size.x - 8.0
	gem.offset_right = -8.0
	gem.offset_top = 6.0
	gem.offset_bottom = 6.0 + size.y
	gem.set_meta("rarity", rarity)
	button.add_child(gem)
	for state_name in BUTTON_STATES:
		if button.has_theme_stylebox_override(state_name):
			var box := button.get_theme_stylebox(state_name).duplicate() as StyleBox
			box.content_margin_right = maxf(box.content_margin_right, size.x + 12.0)
			button.add_theme_stylebox_override(state_name, box)
	return true
