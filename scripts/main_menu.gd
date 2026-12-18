extends Control
## Main menu. On launch: language picker (first launch only), then the intro (until seen),
## then the menu. All text comes from localization/strings.csv and is rebuilt when the
## language changes.

const GAME_SCENE := "res://scenes/main/main.tscn"
const INTRO_SCENE := "res://scenes/menu/intro.tscn"
const BACKGROUND := preload("res://assets/ui/approved_main_menu.png")
const VERSION := "0.8.5"
const ALPHA := 3
## v0.8.2d (Batch 12): logo at 0.5x, visible part from art (209, 24) to (990, 376).
const LOGO_ART_SCALE := 0.5
const LOGO_VISIBLE := Rect2(209, 24, 781, 352)
## Read-only box in the bottom-right: version, best Normal time, wins, language.
## Under the two heroes in the background art (their feet are at about y 392).
const SIDE_PANEL_RECT := Rect2(742, 386, 200, 150)
## Logo glow pulse: one slow cycle (s) and its alpha range. Still with Reduce motion.
const GLOW_PERIOD := 3.2
const GLOW_MIN := 0.7
## Aldric's training hall tabs: id, Batch 6 icon, label key.
const HALL_TABS := [
	["upgrades", "tab_upgrades", "hall.tab.upgrades"],
	["heroes", "tab_heroes", "hall.tab.heroes"],
	["items", "tab_items", "hall.tab.items"],
	["market", "tab_market", "hall.tab.market"],
]
const MEDALS := ["medal_gold", "medal_silver", "medal_bronze"]
## v0.8.5 Batch 13 Training Hall skin: hero level column width, pip size and XP bar height (UI px).
const HERO_LEVEL_WIDTH := 176
const HERO_PIP := 12
const HERO_BAR_HEIGHT := 14
const HALL_ROW_HEIGHT := 60

var _panel: PanelContainer
var _dimmer: ColorRect
var _play_button: Button
var _effects_toggle: CheckButton
var _page := "menu"
var _opening := false
var _picker: VBoxContainer
var _texts: Dictionary = {}
var _hall_tab := "upgrades"
## Stash item shown in the Items tab (uid), and the sell confirmation overlay.
var _stash_selected := -1
var _sell_confirm: Control
var _logo_glow: TextureRect
var _glow_time := 0.0
var _side_panel: PanelContainer
## v0.8.5: hall_bg behind the Training Hall panel (hidden on other pages).
var _hall_backdrop: TextureRect


func _ready() -> void:
	Tuning.ensure_loaded()
	# v0.8.3b: actor and effect frames load in the background while the player is in the menus.
	RunWarmup.start()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_background()
	_load_settings()
	_build_menu()
	_show_menu()
	# Tests add the menu under the root; only the real launch scene runs the launch flow.
	if get_tree().current_scene == self:
		run_launch_flow()


## First launch: picker, then intro. Later launches: menu (intro only until it was seen).
func run_launch_flow() -> void:
	if Loc.needs_picker():
		show_language_picker()
	elif not MetaProgress.intro_seen():
		_open_intro()


func _open_intro() -> void:
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file.call_deferred(INTRO_SCENE)
	_page = "intro"


func _add_background() -> void:
	var background := TextureRect.new()
	background.name = "ApprovedBackground"
	background.texture = BACKGROUND
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.anchor_right = 1.0
	background.anchor_bottom = 1.0
	add_child(background)


func _build_menu() -> void:
	var left := VBoxContainer.new()
	left.name = "MenuButtons"
	left.anchor_left = 0.045
	left.anchor_top = 0.08
	left.anchor_right = 0.41
	left.anchor_bottom = 0.96
	left.add_theme_constant_override("separation", 7)
	add_child(left)
	_add_logo(left)
	var title := Label.new()
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color("eee7d6"))
	left.add_child(title)
	_texts[title] = "menu.title"
	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.add_theme_font_size_override("font_size", 24)
	subtitle.add_theme_color_override("font_color", Color("e6aa45"))
	left.add_child(subtitle)
	_texts[subtitle] = "menu.subtitle"
	# The logo replaces the text title (code-drawn fallback: the two labels).
	var has_logo := left.has_node("Logo")
	title.visible = not has_logo
	subtitle.visible = not has_logo
	if has_logo:
		# The logo is taller than the text title: the column starts higher to keep a margin.
		left.anchor_top = 0.025
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	left.add_child(spacer)
	_play_button = _menu_button("menu.play", true)
	_skin_menu_button(_play_button, true)
	_play_button.name = "PlayButton"
	left.add_child(_play_button)
	_play_button.pressed.connect(_play)
	for entry in [["UpgradesButton", "menu.upgrades", _show_upgrades.bind("")], ["RecordsButton", "menu.records", _show_records], ["StoryButton", "menu.story", _replay_story], ["SettingsButton", "menu.settings", _show_settings], ["HowToPlayButton", "menu.how_to_play", _show_help]]:
		var button := _menu_button(entry[1], false)
		_skin_menu_button(button, false)
		button.name = entry[0]
		left.add_child(button)
		button.pressed.connect(entry[2])
		if entry[0] == "RecordsButton":
			UiIcons.set_button_icon(button, "trophy", 26)
	var footer := Label.new()
	footer.name = "VersionLabel"
	footer.add_theme_color_override("font_color", Color("8a97a5"))
	# Bottom-right, clear of the menu column.
	footer.anchor_left = 0.70
	footer.anchor_top = 0.93
	footer.anchor_right = 0.98
	footer.anchor_bottom = 0.99
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(footer)
	_texts[footer] = ""
	_build_side_panel(footer)
	_dimmer = ColorRect.new()
	_dimmer.name = "MenuDimmer"
	_dimmer.color = Color(0.01, 0.02, 0.04, 0.62)
	_dimmer.anchor_right = 1.0
	_dimmer.anchor_bottom = 1.0
	_dimmer.visible = false
	add_child(_dimmer)
	_hall_backdrop = TextureRect.new()
	_hall_backdrop.name = "HallBackdrop"
	_hall_backdrop.texture = UiSkin.texture("hall_bg")
	_hall_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hall_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hall_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hall_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hall_backdrop.anchor_right = 1.0
	_hall_backdrop.anchor_bottom = 1.0
	_hall_backdrop.visible = false
	add_child(_hall_backdrop)
	_panel = PanelContainer.new()
	_panel.name = "SubmenuPanel"
	_panel.anchor_left = 0.12
	_panel.anchor_top = 0.09
	_panel.anchor_right = 0.88
	_panel.anchor_bottom = 0.91
	_panel.add_theme_stylebox_override("panel", M55UiKit.panel_style())
	_panel.visible = false
	add_child(_panel)
	_apply_texts()


## Sets every persistent label/button from its key (called again on language change).
func _apply_texts() -> void:
	for node in _texts:
		if not is_instance_valid(node):
			continue
		if node.name == "VersionLabel":
			node.text = Loc.t("menu.version", {"version": VERSION, "n": ALPHA})
		else:
			node.text = Loc.t(_texts[node])
	_refresh_side_panel()


func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(10)
	return style


func _menu_button(key: String, primary: bool) -> Button:
	var button := Button.new()
	_texts[button] = key
	button.custom_minimum_size.y = 54 if primary else 42
	button.add_theme_font_size_override("font_size", 22 if primary else 18)
	var fill := Color("dfa33f") if primary else Color("1b2534")
	var edge := Color("ffdc82") if primary else Color("455268")
	button.add_theme_stylebox_override("normal", _style(fill, edge))
	button.add_theme_stylebox_override("hover", _style(fill.lightened(0.14), edge))
	button.add_theme_stylebox_override("pressed", _style(fill.darkened(0.18), edge))
	button.add_theme_stylebox_override("focus", _style(fill, Color("f7d77b")))
	button.add_theme_color_override("font_color", Color("181a20") if primary else Color("e4e9ed"))
	button.add_theme_color_override("font_hover_color", Color("101318") if primary else Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.pressed.connect(GameAudio.play_sfx.bind("button"))
	return button


func _show_menu() -> void:
	_close_sell_confirm()
	if _panel != null and _panel.visible:
		# v0.8.1: the panel closes with the reverse of its open animation (on a copy).
		UiAnim.panel_close(UiAnim.ghost(_panel, self))
	_page = "menu"
	_panel.visible = false
	_dimmer.visible = false
	_hall_backdrop.visible = false
	$MenuButtons.visible = true
	_refresh_side_panel()
	_play_button.grab_focus()


## First-launch language picker: two big buttons, each written in its own language.
func show_language_picker() -> void:
	_page = "language"
	$MenuButtons.visible = false
	_panel.visible = false
	_dimmer.visible = true
	if _picker != null:
		_picker.queue_free()
	_picker = VBoxContainer.new()
	_picker.name = "LanguagePicker"
	_picker.anchor_left = 0.3
	_picker.anchor_right = 0.7
	_picker.anchor_top = 0.3
	_picker.anchor_bottom = 0.75
	_picker.alignment = BoxContainer.ALIGNMENT_CENTER
	_picker.add_theme_constant_override("separation", 18)
	add_child(_picker)
	for code in Loc.LANGUAGES:
		var button := _menu_button("", true)
		_texts.erase(button)
		button.name = "Language_" + code
		button.text = Loc.LANGUAGE_NAMES[code]
		button.custom_minimum_size.y = 72
		button.add_theme_font_size_override("font_size", 28)
		button.pressed.connect(choose_first_language.bind(code))
		_picker.add_child(button)
	_picker.get_child(0).grab_focus()


func choose_first_language(code: String) -> void:
	if not Loc.set_language(code):
		return
	if _picker != null:
		_picker.queue_free()
		_picker = null
	_dimmer.visible = false
	if not MetaProgress.intro_seen():
		_open_intro()
	else:
		_show_menu()


func _replay_story() -> void:
	if _page != "menu":
		return
	_page = "intro"
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(INTRO_SCENE)


func _open_panel(page: String, heading_key: String) -> VBoxContainer:
	$MenuButtons.visible = false
	_dimmer.visible = true
	var compact := page == "settings"
	_panel.anchor_left = 0.18 if compact else 0.12
	_panel.anchor_right = 0.82 if compact else 0.88
	_panel.anchor_top = 0.12 if compact else 0.07
	_panel.anchor_bottom = 0.88 if compact else 0.93
	# v0.8.1: opening from the menu scales in; switching hall tabs keeps the panel still.
	if not _panel.visible:
		var screen := get_viewport_rect().size
		UiAnim.panel_open(_panel, Vector2((_panel.anchor_right - _panel.anchor_left) * screen.x, (_panel.anchor_bottom - _panel.anchor_top) * screen.y) * 0.5)
	_panel.visible = true
	# v0.8.5: the Training Hall uses the Batch 13 frame and backdrop (code-drawn fallback).
	var hall_frame := UiSkin.style_box("hall_panel") if page == "upgrades" else null
	_panel.add_theme_stylebox_override("panel", hall_frame if hall_frame != null else M55UiKit.panel_style())
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if hall_frame != null else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_hall_backdrop.visible = page == "upgrades" and _hall_backdrop.texture != null
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	var column := VBoxContainer.new()
	column.name = "Content"
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var label := Label.new()
	label.name = "Heading"
	label.text = Loc.t(heading_key)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color("e8bc6f"))
	column.add_child(label)
	return column


func _show_settings() -> void:
	_page = "settings"
	var column := _open_panel("settings", "menu.settings")
	_effects_toggle = M55UiKit.build_settings(column)
	_add_back(column)


func _set_effects(enabled: bool) -> void:
	M55UiKit.set_effects(enabled)


func _load_settings() -> void:
	M55UiKit.read_settings()


func _show_help() -> void:
	_page = "help"
	var column := _open_panel("help", "menu.how_to_play")
	M55UiKit.build_help(column)
	_add_back(column)


## Aldric's training hall: Upgrades, Heroes, Items (stash) and Market tabs. Every tab page is
## built each time (inactive ones hidden) and the coin total stays in the header.
func _show_upgrades(tab := "") -> void:
	var previous_tab := _hall_tab if _page == "upgrades" else ""
	if tab != "":
		_hall_tab = tab
	_close_sell_confirm()
	_page = "upgrades"
	MetaProgress.ensure_loaded()
	var column := _open_panel("upgrades", "menu.upgrades")
	column.add_theme_constant_override("separation", 8)
	var heading := column.get_node("Heading") as Label
	heading.text = Loc.t(GameData.story().upgrades_subtitle)
	if UiSkin.has_role("hall_panel"):
		# On the frame's title strip (between its two gold lines).
		heading.add_theme_font_size_override("font_size", 18)
		heading.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var header := HBoxContainer.new()
	header.name = "HallHeader"
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	column.move_child(header, 0)
	heading.reparent(header)
	var coins := M55UiKit.rich_label(Loc.t("upgrades.coins", {"icon": UiIcons.bb(UiIcons.COIN, 26), "coins": MetaProgress.coins()}), 20, M55UiKit.GOLD)
	coins.name = "CoinsLabel"
	coins.autowrap_mode = TextServer.AUTOWRAP_OFF
	coins.size_flags_horizontal = Control.SIZE_SHRINK_END
	coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate_box := UiSkin.style_box("hall_coin_plate")
	if plate_box != null:
		var plate := PanelContainer.new()
		plate.name = "CoinPlate"
		plate.add_theme_stylebox_override("panel", plate_box)
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plate.custom_minimum_size = Vector2(140, 32)
		plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plate.set_meta("ui_skin_role", "hall_coin_plate")
		coins.add_theme_font_size_override("normal_font_size", 18)
		plate.add_child(coins)
		header.add_child(plate)
	else:
		header.add_child(coins)
	var tabs := HBoxContainer.new()
	tabs.name = "HallTabs"
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	for entry in HALL_TABS:
		var active: bool = entry[0] == _hall_tab
		var tab_button := M55UiKit.button(Loc.t(entry[2]), 46, M55UiKit.GOLD if active else Color("556b82"), active)
		tab_button.name = "Tab_" + entry[0]
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.clip_text = true
		UiIcons.set_button_icon(tab_button, entry[1], 28)
		_skin_hall_tab(tab_button, entry[0], active)
		tab_button.pressed.connect(_show_upgrades.bind(entry[0]))
		tabs.add_child(tab_button)
	var pages := VBoxContainer.new()
	pages.name = "HallPages"
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(pages)
	for page in [_build_upgrades_page(), _build_heroes_page(), _build_items_page(), _build_market_page()]:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.visible = page.name == "Page_" + _hall_tab
		pages.add_child(page)
	_add_back(column)
	if UiSkin.has_role("hall_buy_normal"):
		# v0.8.5 Batch 13: a gold BACK button on the left, as in the hall mockup.
		var back := column.get_node("BackButton") as Button
		_skin_hall_button(back)
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.custom_minimum_size.x = 180
	if previous_tab != "" and previous_tab != _hall_tab:
		# v0.8.1: the tab content slides sideways toward the chosen tab.
		var order := []
		for entry in HALL_TABS:
			order.append(entry[0])
		UiAnim.slide_content(pages, 1 if order.find(_hall_tab) > order.find(previous_tab) else -1)


func _hall_scroll(page_name: String, scroll_name: String, list_name: String) -> Array:
	var scroll := ScrollContainer.new()
	scroll.name = scroll_name
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.name = list_name
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	var page := VBoxContainer.new()
	page.name = page_name
	page.add_child(scroll)
	return [page, list]


## Meta passives and card unlocks (hero unlocks are on the Heroes tab).
func _build_upgrades_page() -> Control:
	var parts := _hall_scroll("Page_upgrades", "UpgradeScroll", "UpgradeList")
	for upgrade in GameData.META_UPGRADES:
		if upgrade.kind != "hero":
			parts[1].add_child(_hall_row(_meta_row(upgrade, UiIcons.rect(UiIcons.meta_name(upgrade), 44)), MetaProgress.is_maxed(upgrade)))
	return parts[0]


func _meta_row(upgrade: MetaUpgradeDefinition, icon: TextureRect) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Upgrade_" + upgrade.id
	row.add_theme_constant_override("separation", 10)
	icon.name = "UpgradeIcon"
	row.add_child(icon)
	var owned := MetaProgress.level(upgrade.id)
	var text := M55UiKit.label(Loc.t("upgrades.row", {"name": Loc.t(upgrade.display_name).to_upper(), "level": owned, "max": upgrade.max_level, "desc": Loc.t(upgrade.description)}), 16)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(text)
	row.add_child(_buy_button(upgrade))
	return row


func _buy_button(upgrade: MetaUpgradeDefinition) -> Button:
	var maxed := MetaProgress.is_maxed(upgrade)
	var buy := M55UiKit.button(Loc.t("upgrades.max") if maxed else Loc.t("upgrades.buy", {"price": MetaProgress.price(upgrade)}), 46, M55UiKit.GOLD, not maxed)
	buy.name = "BuyButton"
	buy.custom_minimum_size.x = 130
	buy.disabled = not MetaProgress.can_buy(upgrade)
	# Coin price when affordable; lock when the player cannot afford it yet.
	if not maxed:
		UiIcons.set_button_icon(buy, UiIcons.LOCK if buy.disabled else UiIcons.COIN, 26)
	_skin_hall_button(buy)
	buy.pressed.connect(_buy_upgrade.bind(upgrade.id))
	return buy


## Every hero: portrait, name, role and trait, then (v0.8.5) the hero level (pips and XP bar)
## and the earned colour skin toggle. Locked heroes show LOCKED and their unlock price.
func _build_heroes_page() -> Control:
	var parts := _hall_scroll("Page_heroes", "HeroScroll", "HeroList")
	var list: VBoxContainer = parts[1]
	for hero in GameData.HEROES:
		var unlock: MetaUpgradeDefinition = null
		for upgrade in GameData.META_UPGRADES:
			if upgrade.kind == "hero" and upgrade.unlocks == hero.id:
				unlock = upgrade
		var unlocked := MetaProgress.is_hero_unlocked(hero.id)
		# v0.8.2c: each entry is the hero row plus the hero's story line under it.
		var entry := VBoxContainer.new()
		entry.name = "Hero_" + hero.id
		entry.add_theme_constant_override("separation", 2)
		list.add_child(entry)
		var row := HBoxContainer.new()
		row.name = "HeroRow"
		row.add_theme_constant_override("separation", 10)
		entry.add_child(_hall_row(row, unlocked))
		_add_hero_story(entry, hero)
		row.add_child(_hero_preview(hero, unlocked))
		row.add_child(_hero_text(hero, unlocked))
		row.add_child(_hero_level_column(hero, unlocked))
		if not unlocked and unlock != null:
			# The unlock keeps its meta icon and buy button.
			var buy_box := HBoxContainer.new()
			buy_box.name = "Upgrade_" + unlock.id
			buy_box.add_theme_constant_override("separation", 6)
			buy_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var icon := UiIcons.rect(UiIcons.meta_name(unlock), 28)
			icon.name = "UpgradeIcon"
			buy_box.add_child(icon)
			buy_box.add_child(_buy_button(unlock))
			row.add_child(buy_box)
		else:
			row.add_child(_skin_button(hero))
	return parts[0]


## Hero portrait (first idle frame) in the row's icon well; shows the colour skin when it is on.
func _hero_preview(hero: HeroDefinition, unlocked: bool) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.name = "HeroPortrait"
	portrait.texture = _hero_portrait(hero)
	portrait.self_modulate = hero.visual_tint() if unlocked else Color(0.25, 0.25, 0.3)
	portrait.custom_minimum_size = Vector2(44, 44)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if unlocked and MetaProgress.hero_skin_on(hero.id):
		portrait.material = CombatFeel.flash_material()
		CombatFeel.set_skin(portrait.material, true, hero.skin_hue, hero.skin_saturation)
	return portrait


## Name, role and trait, and the level bonus of an unlocked hero.
func _hero_text(hero: HeroDefinition, unlocked: bool) -> VBoxContainer:
	var text := VBoxContainer.new()
	text.name = "HeroText"
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	var name_label := M55UiKit.label(Loc.t(hero.display_name), 18, M55UiKit.CREAM if unlocked else M55UiKit.MUTED)
	name_label.name = "HeroName"
	text.add_child(name_label)
	var role := M55UiKit.label(Loc.t("hall.hero_role", {"role": Loc.t(hero.role_label), "trait": Loc.t(hero.trait_text)}), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	role.name = "HeroRole"
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(role)
	if unlocked:
		var config := GameData.progress_config()
		var level_number := MetaProgress.hero_level(hero.id)
		var bonus := M55UiKit.label(Loc.t("hall.hero_bonus", {"hp": roundi(config.hero_hp_per_level * level_number * 100.0), "dmg": roundi(config.hero_damage_per_level * level_number * 100.0)}), M55UiKit.MIN_TEXT, hero.accent.lightened(0.35))
		bonus.name = "HeroBonus"
		text.add_child(bonus)
	return text


## OWNED / LEVEL n (or LOCKED), one pip per level, the XP bar and the XP text.
func _hero_level_column(hero: HeroDefinition, unlocked: bool) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "HeroLevelColumn"
	column.custom_minimum_size.x = HERO_LEVEL_WIDTH
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 3)
	var info := MetaProgress.hero_level_info(hero.id)
	var title := M55UiKit.label(Loc.t("hall.hero_level", {"level": int(info.level)}) if unlocked else Loc.t("hall.hero_locked"), M55UiKit.MIN_TEXT, Color("9fd8a0") if unlocked else M55UiKit.MUTED)
	title.name = "HeroLevel"
	column.add_child(title)
	if not unlocked:
		# Only LOCKED here: the name and trait text get the room instead.
		column.custom_minimum_size.x = 0.0
		return column
	var pips := HBoxContainer.new()
	pips.name = "HeroPips"
	pips.add_theme_constant_override("separation", 3)
	column.add_child(pips)
	for index in range(int(info.max)):
		pips.add_child(_hero_pip(index < int(info.level)))
	var maxed := int(info.need) <= 0
	var bar := _hero_xp_bar(1.0 if maxed else float(info.into) / maxf(1.0, float(info.need)))
	column.add_child(bar)
	var xp_text := M55UiKit.label(Loc.t("hall.hero_max") if maxed else Loc.t("hall.hero_xp", {"into": int(info.into), "need": int(info.need)}), M55UiKit.MIN_TEXT, M55UiKit.CREAM)
	xp_text.name = "HeroXp"
	column.add_child(xp_text)
	return column


func _hero_pip(full: bool) -> Control:
	var art := UiSkin.texture("hall_pip_full" if full else "hall_pip_empty")
	if art != null:
		var pip := TextureRect.new()
		pip.texture = art
		pip.custom_minimum_size = Vector2(HERO_PIP, HERO_PIP)
		pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pip.set_meta("full", full)
		return pip
	var flat := ColorRect.new()
	flat.color = M55UiKit.GOLD if full else Color("2a3646")
	flat.custom_minimum_size = Vector2(HERO_PIP, HERO_PIP)
	flat.set_meta("full", full)
	return flat


## hero_level_bar frame with the tiled xp_fill inside (fraction 0..1). Code-drawn fallback.
func _hero_xp_bar(fraction: float) -> Control:
	var bar := Control.new()
	bar.name = "HeroXpBar"
	bar.custom_minimum_size = Vector2(HERO_LEVEL_WIDTH, HERO_BAR_HEIGHT)
	bar.set_meta("fraction", clampf(fraction, 0.0, 1.0))
	var frame := Panel.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.anchor_right = 1.0
	frame.anchor_bottom = 1.0
	var frame_box: StyleBox = UiSkin.style_box("hall_level_bar")
	if frame_box == null:
		frame_box = M55UiKit.panel_style(Color("455268"), Color("0d141f"))
	frame.add_theme_stylebox_override("panel", frame_box)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bar.add_child(frame)
	var fill := Panel.new()
	fill.name = "Fill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_box: StyleBox = UiSkin.style_box("hall_xp_fill")
	if fill_box == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color("c9c24a")
		fill_box = flat
	fill.add_theme_stylebox_override("panel", fill_box)
	fill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Inside the frame's channel: 8 px from the ends, 3 px from top and bottom.
	fill.anchor_bottom = 1.0
	fill.offset_left = 8.0
	fill.offset_top = 3.0
	fill.offset_bottom = -3.0
	fill.offset_right = 8.0 + (HERO_LEVEL_WIDTH - 16.0) * clampf(fraction, 0.0, 1.0)
	fill.visible = fraction > 0.0
	bar.add_child(fill)
	return bar


## Colour skin toggle: locked below ProgressConfig.hero_skin_level, then ON / OFF.
func _skin_button(hero: HeroDefinition) -> Button:
	var unlocked := MetaProgress.hero_skin_unlocked(hero.id)
	var on := MetaProgress.hero_skin_on(hero.id)
	var text := Loc.t("hall.skin_on" if on else "hall.skin_off") if unlocked else Loc.t("hall.skin_locked", {"level": GameData.progress_config().hero_skin_level})
	var button := M55UiKit.button(text, 44, M55UiKit.GOLD if on else Color("556b82"), on)
	button.name = "SkinButton"
	button.custom_minimum_size.x = 124
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
	button.disabled = not unlocked
	button.set_meta("skin_on", on)
	_skin_hall_button(button)
	if not unlocked:
		UiIcons.set_button_icon(button, UiIcons.LOCK, 20)
	button.pressed.connect(_toggle_hero_skin.bind(hero.id))
	return button


func _toggle_hero_skin(hero_id: String) -> void:
	if MetaProgress.set_hero_skin(hero_id, not MetaProgress.hero_skin_on(hero_id)):
		_show_upgrades("heroes")


## The hero's story (moved here from the hero-select cards in v0.8.2c). Locked heroes with a
## locked line show that line instead.
func _add_hero_story(entry: Control, hero: HeroDefinition) -> void:
	var story := GameData.story()
	var key := String(story.hero_lines.get(hero.id, ""))
	if not MetaProgress.is_hero_unlocked(hero.id) and story.hero_locked_lines.has(hero.id):
		key = String(story.hero_locked_lines[hero.id])
	if key == "":
		return
	var line := M55UiKit.label(Loc.t(key), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	line.name = "HeroStory"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Under the text, clear of the 44 px portrait.
	var indent := MarginContainer.new()
	indent.name = "HeroStoryIndent"
	indent.add_theme_constant_override("margin_left", 54)
	indent.add_child(line)
	entry.add_child(indent)


func _hero_portrait(hero: HeroDefinition) -> Texture2D:
	var path := String(PixelAnimator.PRODUCTION_FRAMES.get(hero.visual_actor(), ""))
	if path == "" or not ResourceLoader.exists(path):
		return UiIcons.texture("meta_hero_unlock")
	var frames := load(path) as SpriteFrames
	# v0.8.5: a tighter crop so the hero fills the shop row's icon well.
	return PixelAnimator.frame_region(frames, "idle_down", 0, Rect2(156, 62, 200, 196))


## The stash: list, details, Sell (with confirmation) and "Bring on next run".
func _build_items_page() -> Control:
	var page := HBoxContainer.new()
	page.name = "Page_items"
	page.add_theme_constant_override("separation", 10)
	var items := MetaProgress.stash()
	if MetaProgress.stash_item(_stash_selected).is_empty():
		_stash_selected = int(items[0].uid) if not items.is_empty() else -1
	var left := VBoxContainer.new()
	left.name = "StashColumn"
	left.custom_minimum_size.x = 300
	left.add_theme_constant_override("separation", 6)
	page.add_child(left)
	var capacity := M55UiKit.rich_label(Loc.t("stash.capacity", {"icon": UiIcons.bb("stash", 24), "n": items.size(), "max": MetaProgress.stash_capacity()}), 17, M55UiKit.GOLD)
	capacity.name = "StashCapacity"
	left.add_child(capacity)
	var scroll := ScrollContainer.new()
	scroll.name = "StashScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "StashList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	for item in items:
		var uid := int(item.uid)
		# Selected item: gold frame. Item marked for the next run: green frame.
		var frame := _rarity_color(int(item.rarity))
		if uid == MetaProgress.bring_next():
			frame = Color("75c5a1")
		if uid == _stash_selected:
			frame = M55UiKit.GOLD
		var entry := M55UiKit.button(_stash_name(item), 44, frame)
		entry.name = "StashItem_%d" % uid
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.clip_text = true
		entry.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
		entry.icon = _weapon_icon(String(item.type))
		entry.expand_icon = true
		entry.add_theme_constant_override("icon_max_width", 30)
		entry.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		entry.pressed.connect(_select_stash.bind(uid))
		list.add_child(entry)
	var detail := PanelContainer.new()
	detail.name = "StashDetail"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("405b83"), Color("101e30")))
	page.add_child(detail)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	detail.add_child(body)
	if items.is_empty():
		body.add_child(UiIcons.rect("stash", 64))
		var empty := M55UiKit.label(Loc.t("stash.empty"), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		empty.name = "StashEmpty"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(empty)
		return page
	var selected := MetaProgress.stash_item(_stash_selected)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	body.add_child(top)
	var icon := TextureRect.new()
	icon.texture = _weapon_icon(String(selected.type))
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(icon)
	var name_label := M55UiKit.label(_stash_name(selected), 19, _rarity_color(int(selected.rarity)).lightened(0.3))
	name_label.name = "StashName"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name_label)
	if bool(selected.fused):
		body.add_child(M55UiKit.label(Loc.t("stash.fused"), M55UiKit.MIN_TEXT, M55UiKit.GOLD))
	var value := M55UiKit.rich_label(Loc.t("stash.sell_value", {"icon": UiIcons.bb(UiIcons.COIN, 22), "coins": MetaProgress.sell_price(selected)}), M55UiKit.MIN_TEXT, M55UiKit.CREAM)
	value.name = "SellValue"
	body.add_child(value)
	var bringing := MetaProgress.bring_next() == _stash_selected
	var bring := M55UiKit.button(Loc.t("stash.bringing" if bringing else "stash.bring"), 44, Color("75c5a1") if bringing else Color("556b82"), bringing)
	bring.name = "BringButton"
	bring.clip_text = true
	UiIcons.set_button_icon(bring, "stash", 26)
	bring.pressed.connect(_toggle_bring.bind(_stash_selected))
	body.add_child(bring)
	var sell := M55UiKit.button(Loc.t("stash.sell", {"coins": MetaProgress.sell_price(selected)}), 44, M55UiKit.GOLD)
	sell.name = "SellButton"
	UiIcons.set_button_icon(sell, "sell", 26)
	sell.pressed.connect(_confirm_sell.bind(_stash_selected))
	body.add_child(sell)
	return page


func _build_market_page() -> Control:
	var page := VBoxContainer.new()
	page.name = "Page_market"
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 10)
	var text := M55UiKit.label(Loc.t("hall.market_locked"), 18, M55UiKit.MUTED)
	text.name = "MarketLocked"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var plate_art := UiSkin.texture("hall_market_plate")
	if plate_art != null:
		# v0.8.5 Batch 13: the chained lock plate, the text on its lower half.
		var plate := TextureRect.new()
		plate.name = "MarketPlate"
		plate.texture = plate_art
		plate.custom_minimum_size = plate_art.get_size() * float(UiSkin.role("hall_market_plate").get("scale", 0.5))
		plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		plate.set_meta("ui_skin_role", "hall_market_plate")
		page.add_child(plate)
		text.add_theme_color_override("font_color", M55UiKit.CREAM)
		text.anchor_left = 0.1
		text.anchor_right = 0.9
		text.anchor_top = 0.58
		text.anchor_bottom = 0.86
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plate.add_child(text)
		return page
	var icons := HBoxContainer.new()
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(icons)
	icons.add_child(UiIcons.rect("tab_market", 80))
	icons.add_child(UiIcons.rect(UiIcons.LOCK, 40))
	page.add_child(text)
	return page


# --- v0.8.5 Training Hall skin (Batch 13) ------------------------------------------------------

## shop_row (or shop_row_owned) frame around a hall row; the row's first icon sits in the
## art's icon well. No art: an empty frame (the old look).
func _hall_row(content: Control, owned := false) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = String(content.name) + "Frame"
	var role_name := "hall_shop_row_owned" if owned else "hall_shop_row"
	var style := UiSkin.style_box(role_name)
	if style != null:
		box.add_theme_stylebox_override("panel", style)
		box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.custom_minimum_size.y = HALL_ROW_HEIGHT
		box.set_meta("ui_skin_role", role_name)
	else:
		box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	box.add_child(content)
	return box


## Gold buy-button art with dark text (normal, pressed, disabled).
func _skin_hall_button(button: Button) -> void:
	var normal := UiSkin.style_box("hall_buy_normal")
	if normal == null:
		return
	var pressed := UiSkin.style_box("hall_buy_pressed")
	var disabled := UiSkin.style_box("hall_buy_disabled")
	for state_name in ["normal", "hover", "focus"]:
		button.add_theme_stylebox_override(state_name, normal)
	button.add_theme_stylebox_override("pressed", pressed if pressed != null else normal)
	button.add_theme_stylebox_override("hover_pressed", pressed if pressed != null else normal)
	button.add_theme_stylebox_override("disabled", disabled if disabled != null else normal)
	var color := UiSkin.font_color("hall_buy_normal", Color("181a20"))
	for color_name in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, color)
	var pressed_color := UiSkin.font_color("hall_buy_pressed", color)
	button.add_theme_color_override("font_pressed_color", pressed_color)
	button.add_theme_color_override("font_hover_pressed_color", pressed_color)
	button.add_theme_color_override("font_disabled_color", UiSkin.font_color("hall_buy_disabled", Color("9aa3ab")))
	button.custom_minimum_size.y = 40
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("ui_skin_role", "hall_buy_normal")


## tab_active / tab_inactive art and the Batch 13 tab icon (Batch 6 icon without art).
func _skin_hall_tab(button: Button, tab_id: String, active: bool) -> void:
	var role_name := "hall_tab_active" if active else "hall_tab_inactive"
	var box := UiSkin.style_box(role_name)
	if box == null:
		return
	for state_name in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, box)
	var color := UiSkin.font_color(role_name, M55UiKit.CREAM)
	for color_name in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color_name, color)
	button.custom_minimum_size.y = 44
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("ui_skin_role", role_name)
	var icon := UiSkin.texture("hall_icon_" + tab_id)
	if icon != null:
		button.icon = icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 22)


func _stash_name(item: Dictionary) -> String:
	var rarity := Loc.t("rarity.%d" % clampi(int(item.rarity), 0, M3RunState.RARITIES.size() - 1))
	var name_key := ""
	if bool(item.get("fused", false)):
		var recipe := GameData.recipe(String(item.type))
		name_key = recipe.display_name if recipe != null else ""
	else:
		var weapon := GameData.weapon(String(item.type))
		name_key = weapon.display_name if weapon != null else ""
	return Loc.t("item.rarity_name", {"rarity": rarity, "name": Loc.t(name_key)})


func _rarity_color(rarity: int) -> Color:
	var colors: Array[Color] = GameData.run_config().rarity_colors
	return colors[clampi(rarity, 0, colors.size() - 1)]


## Weapon or fusion icon (same files the run uses; generated art falls back to the weapon icon).
func _weapon_icon(kind: String) -> Texture2D:
	for path in ["res://assets/pixel/items/icon_%s.png" % kind, "res://assets/pixel/%s/icon_%s.png" % [kind, kind]]:
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return UiIcons.texture(UiIcons.WEAPON)


func _select_stash(uid: int) -> void:
	_stash_selected = uid
	_show_upgrades("items")


func _toggle_bring(uid: int) -> void:
	MetaProgress.set_bring_next(-1 if MetaProgress.bring_next() == uid else uid)
	_show_upgrades("items")


## Selling always asks first; nothing is sold until SELL is pressed in the overlay.
func _confirm_sell(uid: int) -> void:
	var item := MetaProgress.stash_item(uid)
	if item.is_empty():
		return
	_close_sell_confirm()
	_sell_confirm = Control.new()
	_sell_confirm.name = "SellConfirm"
	_sell_confirm.anchor_right = 1.0
	_sell_confirm.anchor_bottom = 1.0
	_sell_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_sell_confirm)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.04, 0.7)
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	_sell_confirm.add_child(shade)
	var box := PanelContainer.new()
	box.name = "SellBox"
	box.anchor_left = 0.27
	box.anchor_right = 0.73
	box.anchor_top = 0.28
	box.anchor_bottom = 0.72
	box.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("e89a3c")))
	_sell_confirm.add_child(box)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	box.add_child(column)
	var title := M55UiKit.label(Loc.t("stash.sell_title"), 22, M55UiKit.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var text := M55UiKit.label(Loc.t("stash.sell_confirm", {"name": _stash_name(item), "coins": MetaProgress.sell_price(item)}), 16)
	text.name = "SellText"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var no := M55UiKit.button(Loc.t("stash.sell_no"), 46)
	no.name = "SellNo"
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(_close_sell_confirm)
	row.add_child(no)
	var yes := M55UiKit.button(Loc.t("stash.sell_yes"), 46, M55UiKit.GOLD, true)
	yes.name = "SellYes"
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiIcons.set_button_icon(yes, "sell", 26)
	yes.pressed.connect(_sell.bind(uid))
	row.add_child(yes)
	no.grab_focus()


func _close_sell_confirm() -> void:
	if _sell_confirm != null and is_instance_valid(_sell_confirm):
		_sell_confirm.queue_free()
	_sell_confirm = null


func is_sell_confirm_open() -> bool:
	return _sell_confirm != null and is_instance_valid(_sell_confirm) and not _sell_confirm.is_queued_for_deletion()


func _sell(uid: int) -> void:
	_close_sell_confirm()
	if MetaProgress.sell(uid) > 0:
		GameAudio.play_sfx("victory")
	_show_upgrades("items")


func _buy_upgrade(upgrade_id: String) -> void:
	if MetaProgress.buy(upgrade_id):
		GameAudio.play_sfx("victory")
		_show_upgrades()


## Local records: top results per mode with medals, plus runs and wins.
func _show_records() -> void:
	_close_sell_confirm()
	_page = "records"
	MetaProgress.ensure_loaded()
	var column := _open_panel("records", "records.title")
	var columns := HBoxContainer.new()
	columns.name = "RecordColumns"
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 8)
	column.add_child(columns)
	for run_mode in GameData.MODES:
		columns.add_child(_records_column(run_mode))
	_add_back(column)


func _records_column(run_mode: RunModeDefinition) -> Control:
	var box := PanelContainer.new()
	box.name = "Records_" + run_mode.id
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", M55UiKit.panel_style(run_mode.accent, Color("101e30")))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	box.add_child(list)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	list.add_child(header)
	header.add_child(UiIcons.rect(run_mode.icon, 30))
	var title := M55UiKit.label(Loc.t(run_mode.display_name).to_upper(), 18, run_mode.accent.lightened(0.25))
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	var stats := MetaProgress.mode_stats(run_mode.id)
	var totals := M55UiKit.label(Loc.t("records.runs_wins", {"runs": int(stats.runs), "wins": int(stats.wins)}), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	totals.name = "RunsWins"
	list.add_child(totals)
	# v0.8.2: best run grade per mode.
	if String(stats.get("best_grade", "")) != "":
		var best_grade := M55UiKit.label(Loc.t("records.best_grade", {"grade": String(stats.best_grade)}), M55UiKit.MIN_TEXT, HudSkin.GRADE_COLORS.get(String(stats.best_grade), M55UiKit.GOLD))
		best_grade.name = "BestGrade"
		list.add_child(best_grade)
	var top := MetaProgress.top_results(run_mode.id)
	if top.is_empty():
		var empty := M55UiKit.label(Loc.t("records.empty"), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		empty.name = "RecordsEmpty"
		list.add_child(empty)
	for index in range(top.size()):
		list.add_child(_record_row(run_mode, top[index], index))
	return box


func _record_row(run_mode: RunModeDefinition, entry: Dictionary, index: int) -> Control:
	var row := HBoxContainer.new()
	row.name = "Record_%d" % index
	row.add_theme_constant_override("separation", 4)
	row.custom_minimum_size.y = 30
	if index < MEDALS.size():
		var medal := UiIcons.rect(MEDALS[index], 26)
		medal.name = "Medal"
		row.add_child(medal)
	else:
		var place := M55UiKit.label(str(index + 1), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		place.custom_minimum_size.x = 26
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(place)
	var time_text := _format_time(float(entry.get("time", 0.0)))
	var value_text := Loc.t("records.time", {"icon": UiIcons.bb("timer", 20), "time": time_text})
	if run_mode.endless:
		value_text = Loc.t("records.floor", {"icon": UiIcons.bb("floor_counter", 20), "floor": int(entry.get("floor", 0)), "time": time_text})
	elif run_mode.boss_rush:
		value_text = Loc.t("records.bosses", {"icon": UiIcons.bb(run_mode.icon, 20), "bosses": int(entry.get("bosses", 0)), "total": run_mode.rush_rooms().size(), "time": time_text})
	var value := M55UiKit.rich_label(value_text, M55UiKit.MIN_TEXT, M55UiKit.CREAM)
	value.name = "Value"
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.fit_content = true
	value.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	var hero := GameData.hero(String(entry.get("hero", "")))
	var who := Loc.t(hero.display_name) if hero != null else Loc.t("records.migrated")
	var hero_label := M55UiKit.label(who, M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	hero_label.name = "Hero"
	hero_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero_label.clip_text = true
	hero_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hero_label)
	return row


# --- v0.8.2d main menu skin (Batch 12) --------------------------------------------------------

## logo_glow behind logo, 0.5x, the visible part aligned to the button column's left edge.
func _add_logo(column: VBoxContainer) -> void:
	var art := UiSkin.texture("menu_logo")
	if art == null:
		return
	var logo := Control.new()
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.custom_minimum_size = LOGO_VISIBLE.size * LOGO_ART_SCALE
	column.add_child(logo)
	var glow_art := UiSkin.texture("menu_logo_glow")
	if glow_art != null:
		_logo_glow = _logo_layer("LogoGlow", glow_art)
		logo.add_child(_logo_glow)
	logo.add_child(_logo_layer("LogoArt", art))


func _logo_layer(layer_name: String, art: Texture2D) -> TextureRect:
	var layer := TextureRect.new()
	layer.name = layer_name
	layer.texture = art
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_SCALE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.position = -LOGO_VISIBLE.position * LOGO_ART_SCALE
	layer.size = art.get_size() * LOGO_ART_SCALE
	return layer


## menu_button / menu_button_primary art on a main menu button (normal and pressed).
## Missing art: the button keeps the code-drawn style from _menu_button.
func _skin_menu_button(button: Button, primary: bool) -> void:
	var prefix := "menu_button_primary" if primary else "menu_button"
	var normal := UiSkin.style_box(prefix + "_normal")
	if normal == null:
		return
	var pressed := UiSkin.style_box(prefix + "_pressed")
	if pressed == null:
		pressed = normal
	for state_name in ["normal", "hover", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	var color := UiSkin.font_color(prefix + "_normal", Color("181a20") if primary else Color("e4e9ed"))
	var pressed_color := UiSkin.font_color(prefix + "_pressed", color)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", color)
	button.add_theme_color_override("font_focus_color", color)
	button.add_theme_color_override("font_pressed_color", pressed_color)
	button.add_theme_color_override("font_hover_pressed_color", pressed_color)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("ui_skin_role", prefix + "_normal")


## The bottom-right box (side_panel art, or the code-drawn panel): version, best Normal time,
## wins in every mode, current language. Read-only; the language is changed in Settings.
func _build_side_panel(version_label: Label) -> void:
	_side_panel = PanelContainer.new()
	_side_panel.name = "SidePanel"
	_side_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_panel.position = SIDE_PANEL_RECT.position
	_side_panel.size = SIDE_PANEL_RECT.size
	_side_panel.custom_minimum_size = SIDE_PANEL_RECT.size
	var box := UiSkin.style_box("side_panel")
	if box != null:
		_side_panel.add_theme_stylebox_override("panel", box)
		_side_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_side_panel.set_meta("ui_skin_role", "side_panel")
	else:
		var flat := M55UiKit.panel_style(Color("455268"), Color(0.07, 0.1, 0.15, 0.88))
		flat.set_content_margin_all(10)
		_side_panel.add_theme_stylebox_override("panel", flat)
	add_child(_side_panel)
	var column := VBoxContainer.new()
	column.name = "SideColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_panel.add_child(column)
	version_label.reparent(column, false)
	version_label.anchor_left = 0.0
	version_label.anchor_top = 0.0
	version_label.anchor_right = 0.0
	version_label.anchor_bottom = 0.0
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_label.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
	for line_name in ["SideBest", "SideWins", "SideLanguage"]:
		var line := M55UiKit.label("", M55UiKit.MIN_TEXT, M55UiKit.CREAM)
		line.name = line_name
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(line)


func _refresh_side_panel() -> void:
	if _side_panel == null:
		return
	MetaProgress.ensure_loaded()
	var column := _side_panel.get_node("SideColumn")
	var best := MetaProgress.top_results("normal", 1)
	var time_text := _format_time(float(best[0].get("time", 0.0))) if not best.is_empty() else Loc.t("menu.side.no_time")
	var wins := 0
	for mode_id in GameData.mode_ids():
		wins += int(MetaProgress.mode_stats(mode_id).get("wins", 0))
	(column.get_node("SideBest") as Label).text = Loc.t("menu.side.best", {"time": time_text})
	(column.get_node("SideWins") as Label).text = Loc.t("menu.side.wins", {"wins": wins})
	(column.get_node("SideLanguage") as Label).text = Loc.t("menu.side.language", {"name": Loc.LANGUAGE_NAMES.get(Loc.current(), Loc.current())})


## Slow, subtle logo glow pulse; still (full glow) with Reduce motion. The side box shows only
## with the menu buttons (not under submenus, the picker or the intro).
func _process(delta: float) -> void:
	if _side_panel != null:
		_side_panel.visible = $MenuButtons.visible
	if _logo_glow == null:
		return
	if UiAnim.reduce_motion:
		_glow_time = 0.0
		_logo_glow.modulate.a = 1.0
		return
	_glow_time += delta
	var wave := 0.5 + 0.5 * cos(TAU * _glow_time / GLOW_PERIOD)
	_logo_glow.modulate.a = lerpf(GLOW_MIN, 1.0, wave)


func _format_time(value: float) -> String:
	var total := floori(value)
	return "%02d:%02d" % [total / 60, total % 60]


func _add_back(column: VBoxContainer) -> void:
	var back := _menu_button("common.back", false)
	_texts.erase(back)
	back.text = Loc.t("common.back")
	back.name = "BackButton"
	column.add_child(back)
	back.pressed.connect(_show_menu)
	back.grab_focus()


func _play() -> void:
	if _opening or _page != "menu":
		return
	_opening = true
	get_tree().change_scene_to_file(GAME_SCENE)


## Language switched in Settings: rebuild every visible text at once.
func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready():
		return
	_apply_texts()
	match _page:
		"settings":
			_show_settings()
		"help":
			_show_help()
		"upgrades":
			_show_upgrades()
		"records":
			_show_records()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_sell_confirm_open():
			_close_sell_confirm()
		elif _page not in ["menu", "language", "intro"]:
			_show_menu()
		get_viewport().set_input_as_handled()
