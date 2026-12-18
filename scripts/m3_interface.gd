class_name M3Interface
extends Control

const CHARACTER_ART := {
	"warrior": preload("res://assets/pixel/runtime/warrior/frames.tres"),
	"archer": preload("res://assets/pixel/runtime/archer/frames.tres"),
}
const ITEM_ICONS := {
	"sword": preload("res://assets/pixel/items/icon_sword.png"),
	"bow": preload("res://assets/pixel/items/icon_bow.png"),
	"staff": preload("res://assets/pixel/items/icon_staff.png"),
}
## Passive id -> description key (names use passive.<id>.name).
const PASSIVE_DETAILS := {
	"damage": "passive.damage.desc",
	"attack_speed": "passive.attack_speed.desc",
	"max_hp": "passive.max_hp.desc",
	"move_speed": "passive.move_speed.desc",
	"critical_chance": "passive.critical_chance.desc",
	"regen": "passive.regen.desc",
	"gold_rush": "passive.gold_rush.desc",
	"armor": "passive.armor.desc",
}
## Modals that must be answered; they cannot be closed or skipped.
const LOCKED_MODES := ["level", "character", "cards", "path", "rest", "rush", "event", "reward", "message", "confirm_discard", "mode_select", "stash_pick", "extract", "extract_replace", "notice", "shrine"]
## Run setup screens after hero select (v0.8): Back returns to the previous step.
const SETUP_MODES := ["character", "mode_select", "stash_pick"]
## Mode select and stash pick: fixed description area so every card fits in EN and TH.
const MODE_DESC_LINES := 5
const MODE_CARD_HEIGHT := 300
## v0.8.5: four modes side by side in the 900 px modal.
const MODE_CARD_MIN_WIDTH := 196
const PASSIVE_COLORS := {
	"damage": Color("dc7770"),
	"attack_speed": Color("d7a65e"),
	"max_hp": Color("76b8dd"),
	"move_speed": Color("75c5a1"),
	"critical_chance": Color("b491dd"),
	"regen": Color("75c5a1"),
	"gold_rush": Color("e8bc6f"),
	"armor": Color("8a97a5"),
}

static var _icon_cache: Dictionary = {}
## Path-card reward icon size (room reward icon and the upgraded weapon's icon).
const PATH_REWARD_ICON := 40
## skull.png fills 44 of its 64 px, so a 35 px box draws a ~24 px skull.
const SKULL_ICON := 35
## Hero select: modal height (fits 540 px) and card height; text areas have fixed line counts
## so every card fits in EN and TH (checked by tests/v07_layout_test.gd).
const HERO_MODAL_HEIGHT := 528
const HERO_CARD_HEIGHT := 336
const HERO_TRAIT_LINES := 2
## v0.8.2c: four cards share the 900 px modal (the story line moved to the Training Hall).
const HERO_CARD_MIN_WIDTH := 190
## v0.8.2c results: panel size (centred under the title), title plate and record stamp rects,
## stat row height and the gap between stat lines (each line gets its own stat_row plate).
const RESULT_PANEL_SIZE := Vector2(640, 456)
const RESULT_PANEL_TOP := 74.0
const RESULT_TITLE_RECT := Rect2(300, 12, 360, 56)
const RECORD_STAMP_RECT := Rect2(662, 14, 140, 60)
## record_stamp.png is drawn tilted by this much (degrees, measured from the art).
const RECORD_STAMP_ART_TILT := -5.7
const RESULT_ROW_HEIGHT := 32.0
const RESULT_LINE_GAP := 10
## Weapon name width under each tile (six fit the 560 px panel content).
const RESULT_WEAPON_CAPTION := 84.0
## Choice screens: fade/slide in and ignore taps for a moment (timings in RunConfig).
const CHOICE_MODES := ["level", "cards", "path", "reward", "rest", "rush", "event", "shop", "treasure", "treasure_pick", "message", "notice", "shrine"]
const REVEAL_SLIDE := 16.0
## Screen styles: each kind of choice looks different at a glance (no new art).
## Smallest height of a modal that fits its content (reward, rest, event, event result).
const FIT_MIN_HEIGHT := 220.0
const STYLE_LEVEL := {"frame": Color("e0b04f"), "header_fill": Color("5a4417"), "header_text": Color("ffd98a")}
const STYLE_UPGRADE := {"frame": Color("5b9ee8"), "header_fill": Color("1d3c63"), "header_text": Color("a9d2ff")}
const STYLE_PATH := {"frame": Color("6fbf73"), "header_fill": Color("d9c79c"), "header_text": Color("2f4a2a")}
const STYLE_NEUTRAL := {"frame": Color("8a97a5"), "header_fill": Color(0, 0, 0, 0), "header_text": Color("f1e6ce")}

var state: M3RunState
var player: CharacterBody2D
var controller: Node2D
var mode := ""
var _replacement: Dictionary = {}
var _selected_hero := "warrior"
var _selected_slot := 0
var _start_button: Button
var _option_list: VBoxContainer
var _dimmer: ColorRect
var _portrait: TextureRect
var _pause_button: Button
var _result_stats: RichTextLabel
## Subtitle with inline icons; replaces info_label when a screen shows gold, coins or rewards.
var _info_rich: RichTextLabel
var _gold_icon: TextureRect
var _fuse_badge: TextureRect
var _result_items: HBoxContainer
var _result_menu_button: Button
var _path_reroll_button: Button
var _result_story: Label
var _boss_banner: PanelContainer
var _boss_tween: Tween
var _level_badge: PanelContainer
var _clear_banner: Control
var _input_blocker: Control
var _reveal_tween: Tween
## Level-up picks in this post-clear sequence (for "1 of N").
var _level_total := 0
## ROOM CLEAR banner is showing; the choice sequence starts when it ends.
var banner_active := false
## The banner ended while another screen (pause) was open; continue when it closes.
var _flow_waiting := false
var _input_unlock_token := 0
## v0.8 run setup and run-end screens.
var _selected_mode := "normal"
var _selected_stash_uid := -1
var _mode_icon: TextureRect
var _tier_label: Label
var _vignette: TextureRect
var _vignette_tween: Tween
var _result_badges: HBoxContainer
var _new_record_label: RichTextLabel
var _result_mode_label: RichTextLabel
## v0.8.2c results screen (Batch 11): backdrop, title plate, record stamp, stat rows.
var _result_backdrop: ColorRect
var _result_title_plate: PanelContainer
var _record_stamp: Control
var _result_stat_block: Control
var _retry_button: Button
## Name of the weapon kept by Hardcore extraction ("" when none).
var _extracted_text := ""
## v0.8.1 feel: top layer for ghosts, floating text, banners and the room fade.
const LEVEL_UP_FRAMES := preload("res://assets/pixel/vfx/level_up/level_up_frames.tres")
const CLEAR_WAVE_FRAMES := preload("res://assets/pixel/vfx/room_clear_wave/room_clear_wave_frames.tres")
const ARENA_SCRIPT := preload("res://scripts/arena.gd")
## Outer radius of the ring in the 256 px art (last frames fill the image).
const CLEAR_WAVE_RADIUS := 128.0
## Smallest final ring scale, so a clear next to a wall still shows the ring.
const CLEAR_WAVE_MIN_SCALE := 0.75
const BANNER_ROOM_CLEAR := preload("res://assets/ui/banners/banner_room_clear.png")
const BANNER_LEVEL_UP := preload("res://assets/ui/banners/banner_level_up.png")
const BANNER_BOSS_DEFEATED := preload("res://assets/ui/banners/banner_boss_defeated.png")
## Banner art is 480x96; the level-up badge above the hero is shown at half size.
const LEVEL_POP_SIZE := Vector2(240, 48)
const CLEAR_BANNER_RECT := Rect2(240, 196, 480, 96)
const SETUP_ORDER := ["character", "mode_select", "stash_pick"]
var _fx_layer: Control
var _fade: ColorRect
var _loading_label: Label
## v0.8.3b: how long the last black hold waited for loading (ms), for the timing test.
var last_hold_msec := 0
var _room_pop: Label
var _level_pop: Control
var _level_vfx: AnimatedSprite2D
var _glow_tween: Tween
## Clip box holding the clear ring (freeing it frees the ring).
var _clear_wave: Control
var _hp_trail: ProgressBar
var _hp_tween: Tween
var _hp_front := -1.0
var _exp_bar: ProgressBar
var _exp_tween: Tween
var _exp_level_shown := -1
var _gold_shown := -1
var _gold_target := -1
var _gold_tween: Tween
var _moment_token := 0
## Room-clear steps in the order they happened (tests): slowmo, wave, dissolve, banner, flow.
var moment_log: Array[String] = []
## Real time (ms) of the last step, for tests.
var moment_times: Dictionary = {}
var _pick_ghost := false
## v0.8.1 UI skin: true while a skinned screen (level-up, upgrade, path, reward, rest, event)
## is open; its buttons then use the skin art. Ornaments sit beside the modal.
var _skin_active := false
var _ornament_layer: Control
## v0.8.2 in-run HUD skin and parts (scripts/hud_skin.gd).
var hud_skin: HudSkin
var _trail_role := ""
var _known_items: Dictionary = {}
var _known_seed := -1
var _pulse_pending := false
var _previous_setup := ""
## v0.8.2b: low-HP red edge (follows the current HP), path-screen shop button, twist HUD.
var _low_hp_tint: ColorRect
var _path_shop_button: Button
var _twist_label: Label
var _blessing_label: Label
var _heal_count := 0
## Path card and shop sizes (all items visible at 960x540, EN and TH).
const PATH_MODAL := Vector2(900, 496)
const PATH_CARD_HEIGHT := 292
const SHOP_MODAL := Vector2(900, 526)
const SHOP_CARD := Vector2(266, 162)

@onready var exp_label: Label = $ProgressLabel
@onready var gold_label: Label = $GoldLabel
@onready var inventory_button: Button = $InventoryButton
@onready var shop_button: Button = $ShopButton
@onready var treasure_button: Button = $TreasureButton
@onready var panel: PanelContainer = $SelectionPanel
@onready var title_label: Label = $SelectionPanel/VBox/Title
@onready var info_label: Label = $SelectionPanel/VBox/Info
@onready var scroll: ScrollContainer = $SelectionPanel/VBox/Scroll
@onready var options: HBoxContainer = $SelectionPanel/VBox/Scroll/Options
@onready var close_button: Button = $SelectionPanel/VBox/Footer/CloseButton
@onready var result_panel: PanelContainer = $DeathPanel


func configure(run_state: M3RunState, owner_player: CharacterBody2D, run_controller: Node2D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	state = run_state
	player = owner_player
	controller = run_controller
	M55UiKit.read_settings()
	state.changed.connect(refresh)
	state.level_choices_ready.connect(_on_level_choices_ready)
	inventory_button.pressed.connect(show_inventory)
	shop_button.pressed.connect(show_shop)
	treasure_button.pressed.connect(show_treasure)
	close_button.pressed.connect(_on_close_pressed)
	for button in [inventory_button, shop_button, treasure_button, close_button]:
		button.pressed.connect(GameAudio.play_sfx.bind("button"))
	_build_overlay_parts()
	_layout_hud()
	_apply_theme()
	# v0.8.2: Batch 9 HUD skin and the new HUD parts (heart, flask, grade, boss bar).
	hud_skin = HudSkin.new()
	add_child(hud_skin)
	hud_skin.setup(self)
	hud_skin.flask_button.pressed.connect(_on_flask_button)
	_apply_static_texts()
	refresh()


func _build_overlay_parts() -> void:
	_dimmer = ColorRect.new()
	_dimmer.name = "ModalDimmer"
	_dimmer.color = Color(0.01, 0.02, 0.04, 0.72)
	_dimmer.anchor_right = 1.0
	_dimmer.anchor_bottom = 1.0
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dimmer.visible = false
	add_child(_dimmer)
	move_child(_dimmer, panel.get_index())
	_vignette = TextureRect.new()
	_vignette.name = "HitVignette"
	_vignette.texture = CombatFeel.vignette_texture()
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.anchor_right = 1.0
	_vignette.anchor_bottom = 1.0
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_vignette.visible = false
	add_child(_vignette)
	move_child(_vignette, 0)
	# v0.8.2b low-HP red edge: set from the current HP on every HP change (A2).
	_low_hp_tint = CombatFeel.edge_tint("LowHpTint", Color(0.85, 0.04, 0.04), GameData.feedback().lowhp_edge)
	add_child(_low_hp_tint)
	move_child(_low_hp_tint, 0)
	_twist_label = M55UiKit.label("", M55UiKit.MIN_TEXT, Color("7cc4ff"))
	_twist_label.name = "TwistLabel"
	_twist_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_twist_label.add_theme_constant_override("outline_size", 4)
	_twist_label.visible = false
	add_child(_twist_label)
	_blessing_label = M55UiKit.label("", M55UiKit.MIN_TEXT, Color("7fe0a8"))
	_blessing_label.name = "BlessingLabel"
	_blessing_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_blessing_label.add_theme_constant_override("outline_size", 4)
	_blessing_label.visible = false
	add_child(_blessing_label)
	_mode_icon = UiIcons.rect("mode_normal", 28)
	_mode_icon.name = "ModeIcon"
	add_child(_mode_icon)
	_tier_label = M55UiKit.label("", M55UiKit.MIN_TEXT, Color("c9b3f0"))
	_tier_label.name = "TierLabel"
	_tier_label.visible = false
	add_child(_tier_label)
	_info_rich = M55UiKit.rich_label("", 16, M55UiKit.MUTED)
	_info_rich.name = "InfoIcons"
	_info_rich.visible = false
	# Thai glyphs (e.g. ผ) draw slightly past their origin: never cut them off. The label
	# word-wraps inside the modal's text padding.
	_info_rich.clip_contents = false
	info_label.add_sibling(_info_rich)
	_gold_icon = UiIcons.rect(UiIcons.GOLD, 24)
	_gold_icon.name = "GoldIcon"
	add_child(_gold_icon)
	_fuse_badge = UiIcons.rect(UiIcons.FUSION, 26)
	_fuse_badge.name = "FuseReadyBadge"
	_fuse_badge.visible = false
	inventory_button.add_child(_fuse_badge)
	_fuse_badge.position = Vector2(-10, -10)
	_portrait = TextureRect.new()
	_portrait.name = "HeroPortrait"
	_portrait.position = Vector2(18, 18)
	_portrait.size = Vector2(54, 54)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	_pause_button = M55UiKit.button("II", 46, Color("5e7895"))
	_pause_button.name = "PauseButton"
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -68.0
	_pause_button.offset_right = -18.0
	_pause_button.offset_top = 18.0
	_pause_button.offset_bottom = 64.0
	_pause_button.pressed.connect(show_pause_menu)
	add_child(_pause_button)
	_start_button = M55UiKit.button(Loc.t("hero.start_run"), 48, Color("f2bc69"), true)
	_start_button.name = "StartRunButton"
	_start_button.custom_minimum_size.x = 210
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.visible = false
	_start_button.pressed.connect(_start_selected_run)
	$SelectionPanel/VBox/Footer.add_child(_start_button)
	_path_reroll_button = M55UiKit.button("", 46, Color("b491dd"))
	_path_reroll_button.name = "PathRerollButton"
	_path_reroll_button.custom_minimum_size.x = 210
	_path_reroll_button.visible = false
	_path_reroll_button.pressed.connect(_reroll_path)
	$SelectionPanel/VBox/Footer.add_child(_path_reroll_button)
	# v0.8.2b: the shop opens from the path screen, once per room.
	_path_shop_button = M55UiKit.button("", 46, M55UiKit.GOLD)
	_path_shop_button.name = "PathShopButton"
	_path_shop_button.custom_minimum_size.x = 210
	_path_shop_button.visible = false
	_path_shop_button.pressed.connect(show_room_shop)
	$SelectionPanel/VBox/Footer.add_child(_path_shop_button)
	_build_result_parts()
	_build_boss_banner()
	_build_pacing_parts()
	_build_feel_parts()


## Scene texts that never change with game state (set again when the language changes).
func _apply_static_texts() -> void:
	inventory_button.text = Loc.t("hud.weapons")
	shop_button.text = Loc.t("hud.shop")
	treasure_button.text = Loc.t("hud.treasure")
	# The Batch 9 DASH art carries its own icon (no text on it).
	$DashButton.text = "" if $DashButton.has_meta("ui_skin_role") else Loc.t("hud.dash")
	_result_menu_button.text = Loc.t("results.back_to_menu")
	if mode == "":
		close_button.text = Loc.t("common.close")


## Boss intro: name and one line at the top for a few seconds. Never pauses or blocks touch.
func _build_boss_banner() -> void:
	_boss_banner = PanelContainer.new()
	_boss_banner.name = "BossIntro"
	_boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_banner.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("b88c5b"), Color(0.06, 0.09, 0.13, 0.88)))
	_boss_banner.visible = false
	add_child(_boss_banner)
	_place_centered(_boss_banner, 230, 118, 730, 186)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	_boss_banner.add_child(column)
	var name_label := M55UiKit.label("", 20, M55UiKit.GOLD)
	name_label.name = "BossName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	var line_label := M55UiKit.label("", 15, M55UiKit.CREAM)
	line_label.name = "BossLine"
	line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(line_label)


## LEVEL UP badge (non-blocking), ROOM CLEAR banner, and the tap blocker for new choice screens.
func _build_pacing_parts() -> void:
	_level_badge = PanelContainer.new()
	_level_badge.name = "LevelUpBadge"
	_level_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_badge.add_theme_stylebox_override("panel", M55UiKit.panel_style(STYLE_LEVEL.frame, STYLE_LEVEL.header_fill))
	_level_badge.visible = false
	add_child(_level_badge)
	_place(_level_badge, 80, 124, 250, 154)
	var badge_label := M55UiKit.label("", M55UiKit.MIN_TEXT, STYLE_LEVEL.header_text)
	badge_label.name = "LevelUpText"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_badge.add_child(badge_label)
	# v0.8.1: Batch 7 banner art (no text); the localized text is drawn on top.
	_clear_banner = Control.new()
	_clear_banner.name = "RoomClearBanner"
	_clear_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_banner.visible = false
	add_child(_clear_banner)
	_place(_clear_banner, CLEAR_BANNER_RECT.position.x, CLEAR_BANNER_RECT.position.y, CLEAR_BANNER_RECT.end.x, CLEAR_BANNER_RECT.end.y)
	var clear_art := _banner_art(BANNER_ROOM_CLEAR)
	clear_art.name = "RoomClearArt"
	_clear_banner.add_child(clear_art)
	var clear_label := _banner_text(30, Color("f4ffe9"))
	clear_label.name = "RoomClearText"
	_clear_banner.add_child(clear_label)
	_input_blocker = Control.new()
	_input_blocker.name = "ChoiceInputBlocker"
	_input_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_input_blocker.anchor_right = 1.0
	_input_blocker.anchor_bottom = 1.0
	_input_blocker.visible = false
	add_child(_input_blocker)


## Level-ups during a room only raise the badge; picks wait for the post-clear sequence.
func _on_level_choices_ready() -> void:
	if controller != null and not controller.dungeon_enabled:
		show_level_choices()
	elif mode == "level":
		show_level_choices()
	else:
		refresh()


func _refresh_level_badge() -> void:
	if _level_badge == null:
		return
	var show: bool = state.pending_levels > 0 and mode == "" and controller.run_state in ["spawning", "combat", "cleared"]
	_level_badge.visible = show
	if show:
		var text := Loc.t("hud.level_up") if state.pending_levels == 1 else Loc.t("hud.level_up_count", {"n": state.pending_levels})
		(_level_badge.find_child("LevelUpText", true, false) as Label).text = text


## Room cleared (v0.8.1): slow motion (30% for 0.5 s; bosses 1.0 s and a stronger shake),
## the clear ring from the last kill, leftover shots dissolve, the ROOM CLEAR banner slides in
## and holds, then the choice sequence. The game keeps running (no pause); every step waits
## for a level-up freeze and for the pause menu. fought = false (shop, rest, event): banner only.
func begin_room_clear(skip_banner := false, focus := Vector2.ZERO, boss := false, fought := true) -> void:
	_level_total = state.pending_levels
	if skip_banner:
		advance_flow()
		return
	banner_active = true
	_moment_token += 1
	moment_log.clear()
	moment_times.clear()
	# A pausable 0 s timer: starts right away, or after a level-up freeze ends.
	get_tree().create_timer(0.0, false, false, true).timeout.connect(_room_clear_slow_motion.bind(_moment_token, focus, boss, fought))


func _log_moment(step: String) -> void:
	moment_log.append(step)
	moment_times[step] = Time.get_ticks_msec()


func _room_clear_slow_motion(token: int, focus: Vector2, boss: bool, fought: bool) -> void:
	if token != _moment_token or not banner_active:
		return
	var slow := _play_clear_impact(focus, boss) if fought else 0.0
	get_tree().create_timer(slow, false, false, true).timeout.connect(_show_clear_banner.bind(token, boss))


## Slow motion, shake, ring and dissolve. Returns the slow-motion time (0 with Reduce motion).
func _play_clear_impact(focus: Vector2, boss: bool) -> float:
	var config := GameData.run_config()
	var slow := config.boss_clear_slowmo_time if boss else config.room_clear_slowmo_time
	if UiAnim.reduce_motion:
		slow = 0.0
	else:
		Engine.time_scale = config.room_clear_slowmo_scale
		_log_moment("slowmo")
		if boss:
			CombatFeel.shake(controller.camera, config.boss_clear_shake_pixels, config.boss_clear_shake_time)
		_spawn_clear_wave(focus)
	_dissolve_leftovers()
	return slow


func _show_clear_banner(token: int, boss: bool) -> void:
	if token != _moment_token or not banner_active:
		return
	Engine.time_scale = 1.0
	_log_moment("banner")
	_show_banner(BANNER_BOSS_DEFEATED if boss else BANNER_ROOM_CLEAR, Loc.t("hud.boss_defeated_banner" if boss else "hud.room_clear_banner"))
	# v0.8.2: the room grade stamps in after the banner.
	if not controller.last_grade.is_empty():
		get_tree().create_timer(0.3, false, false, true).timeout.connect(_stamp_grade.bind(token))
	# Pauses with the game, so opening the pause menu holds the banner too.
	get_tree().create_timer(GameData.run_config().room_clear_banner_time, false, false, true).timeout.connect(_end_room_clear_banner.bind(token))


func _show_banner(art: Texture2D, text: String) -> void:
	(_clear_banner.find_child("RoomClearArt", true, false) as TextureRect).texture = art
	(_clear_banner.find_child("RoomClearText", true, false) as Label).text = text
	_clear_banner.visible = true
	_clear_banner.scale = Vector2.ONE
	_place(_clear_banner, CLEAR_BANNER_RECT.position.x, CLEAR_BANNER_RECT.position.y, CLEAR_BANNER_RECT.end.x, CLEAR_BANNER_RECT.end.y)
	_clear_banner.modulate.a = 0.0
	var motion := UiAnim.tween(_clear_banner).set_parallel(true)
	if UiAnim.reduce_motion:
		motion.tween_property(_clear_banner, "modulate:a", 1.0, UiAnim.FADE_ONLY_TIME)
		return
	_clear_banner.offset_left = -CLEAR_BANNER_RECT.size.x
	_clear_banner.offset_right = 0.0
	motion.tween_property(_clear_banner, "modulate:a", 1.0, 0.15)
	motion.tween_property(_clear_banner, "offset_left", CLEAR_BANNER_RECT.position.x, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_property(_clear_banner, "offset_right", CLEAR_BANNER_RECT.end.x, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stamp_grade(token: int) -> void:
	if token != _moment_token or not banner_active or controller.last_grade.is_empty():
		return
	_log_moment("grade")
	hud_skin.show_grade(controller.last_grade)


func _end_room_clear_banner(token := -1) -> void:
	if not banner_active or (token >= 0 and token != _moment_token):
		return
	banner_active = false
	_clear_banner.visible = false
	if hud_skin != null:
		hud_skin.hide_grade()
	if controller.run_state != "cleared":
		return
	_log_moment("flow")
	if mode == "":
		advance_flow()
	else:
		_flow_waiting = true


## Final Boss beaten (run won): the boss impact and BOSS DEFEATED banner, then the results.
## Returns the real seconds the controller waits before the results.
func play_final_boss_clear(focus: Vector2) -> float:
	_moment_token += 1
	moment_log.clear()
	moment_times.clear()
	var slow := _play_clear_impact(focus, true)
	var token := _moment_token
	var config := GameData.run_config()
	UiAnim.timer(self, slow).timeout.connect(func() -> void:
		if token != _moment_token:
			return
		Engine.time_scale = 1.0
		_log_moment("banner")
		_show_banner(BANNER_BOSS_DEFEATED, Loc.t("hud.boss_defeated_banner"))
		UiAnim.timer(self, config.room_clear_banner_time).timeout.connect(func() -> void:
			if token == _moment_token:
				_clear_banner.visible = false))
	return slow + config.room_clear_banner_time


## Ring that expands from the last kill (Batch 7 vfx/room_clear_wave). It is a world node, so
## the HUD and joysticks (UI CanvasLayer) always draw over it. It sits in a clip box the size of
## the room floor, so it never draws outside the room; its scale is capped (config
## room_clear_wave_max_scale) and it has faded out by the time its edge reaches the nearest wall.
func _spawn_clear_wave(focus: Vector2) -> void:
	if not CombatFeel.enabled() or controller == null:
		return
	if is_instance_valid(_clear_wave):
		_clear_wave.queue_free()
	var room: Rect2 = ARENA_SCRIPT.INNER_BOUNDS
	var box := Control.new()
	box.name = "RoomClearWaveClip"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.clip_contents = true
	box.process_mode = Node.PROCESS_MODE_ALWAYS
	box.z_index = 5
	box.set_meta("keep_on_clear", true)
	controller.add_child(box)
	box.global_position = room.position
	box.size = room.size
	_clear_wave = box
	var wave := AnimatedSprite2D.new()
	wave.name = "RoomClearWave"
	wave.sprite_frames = CLEAR_WAVE_FRAMES
	wave.animation = "default"
	wave.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wave.process_mode = Node.PROCESS_MODE_ALWAYS
	wave.set_meta("keep_on_clear", true)
	wave.add_to_group("room_effects")
	box.add_child(wave)
	var center := Vector2(clampf(focus.x, room.position.x, room.end.x), clampf(focus.y, room.position.y, room.end.y))
	wave.position = center - room.position
	var config := GameData.run_config()
	var final_scale := clear_wave_final_scale(center, room, config.room_clear_wave_max_scale)
	wave.scale = Vector2.ONE * minf(0.4, final_scale)
	wave.set_meta("final_scale", final_scale)
	var time := config.room_clear_wave_time
	var motion := UiAnim.tween(wave).set_parallel(true)
	motion.tween_property(wave, "scale", Vector2.ONE * final_scale, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(wave, "frame", CLEAR_WAVE_FRAMES.get_frame_count("default") - 1, time)
	# Fully faded at 80% of the time, when the ring edge is at ~96% of the way to the nearest
	# wall (ease-out growth), so it is gone before it touches the wall.
	motion.tween_property(wave, "modulate:a", 0.0, time * 0.45).set_delay(time * 0.35)
	motion.chain().tween_callback(box.queue_free)
	_log_moment("wave")


## Final ring scale: the outer edge (128 px x scale in the 256 px art) stops at the nearest
## room wall, never above `max_scale`. Very close to a wall the ring keeps a small visible size
## (the clip box hides anything past the wall).
static func clear_wave_final_scale(center: Vector2, room: Rect2, max_scale: float) -> float:
	var to_wall := minf(minf(center.x - room.position.x, room.end.x - center.x), minf(center.y - room.position.y, room.end.y - center.y))
	return clampf(to_wall / CLEAR_WAVE_RADIUS, minf(CLEAR_WAVE_MIN_SCALE, max_scale), max_scale)


## Leftover projectiles and effects fade out.
func _dissolve_leftovers() -> void:
	var time := GameData.run_config().room_clear_dissolve_time
	for effect in get_tree().get_nodes_in_group("room_effects"):
		if not is_instance_valid(effect) or effect.has_meta("keep_on_clear") or effect.is_queued_for_deletion() or not effect is CanvasItem:
			continue
		var item := effect as CanvasItem
		var motion := UiAnim.tween(item)
		motion.tween_property(item, "modulate:a", 0.0, time)
		motion.tween_callback(item.queue_free)
	_log_moment("dissolve")


# --- v0.8.1 level-up freeze -------------------------------------------------------------

## World frozen (controller pauses the tree): hero glows, Batch 7 level-up burst, and
## "LEVEL UP!" pops in above the hero. `count` > 1 shows "LEVEL UP x N".
## v0.8.2b: touch input stays live (the hero moves and aims during the freeze).
func play_level_up(count: int, duration: float) -> void:
	var text := Loc.t("hud.level_up") if count <= 1 else Loc.t("hud.level_up_count", {"n": count})
	(_level_pop.find_child("LevelPopText", true, false) as Label).text = text
	var hero_screen := get_viewport().get_canvas_transform() * player.global_position
	var top_left := hero_screen + Vector2(-LEVEL_POP_SIZE.x * 0.5, -112.0)
	top_left.x = clampf(top_left.x, 8.0, 960.0 - LEVEL_POP_SIZE.x - 8.0)
	top_left.y = clampf(top_left.y, 96.0, 540.0 - LEVEL_POP_SIZE.y - 8.0)
	_level_pop.position = top_left
	_level_pop.size = LEVEL_POP_SIZE
	_level_pop.visible = true
	UiAnim.pop_in(_level_pop)
	if is_instance_valid(_level_vfx):
		_level_vfx.queue_free()
	if CombatFeel.enabled():
		_level_vfx = AnimatedSprite2D.new()
		_level_vfx.name = "LevelUpVFX"
		_level_vfx.sprite_frames = LEVEL_UP_FRAMES
		_level_vfx.animation = "default"
		_level_vfx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_level_vfx.process_mode = Node.PROCESS_MODE_ALWAYS
		_level_vfx.scale = Vector2.ONE * 0.5
		_level_vfx.position = Vector2(0, -4)
		_level_vfx.z_index = 2
		_level_vfx.speed_scale = maxf(0.5, float(LEVEL_UP_FRAMES.get_frame_count("default")) / LEVEL_UP_FRAMES.get_animation_speed("default") / maxf(0.2, duration))
		player.add_child(_level_vfx)
		_level_vfx.animation_finished.connect(_level_vfx.queue_free)
		_level_vfx.play()
	if _glow_tween != null:
		_glow_tween.kill()
	_glow_tween = UiAnim.tween(player)
	_glow_tween.tween_property(player, "modulate", Color(1.7, 1.55, 0.95, 1.0), minf(0.2, duration * 0.3))
	_glow_tween.tween_interval(maxf(0.0, duration * 0.4))
	_glow_tween.tween_property(player, "modulate", Color.WHITE, maxf(0.05, duration * 0.3))


func end_level_up() -> void:
	if _glow_tween != null:
		_glow_tween.kill()
	player.modulate = Color.WHITE
	_input_blocker.visible = false
	var motion := UiAnim.tween(_level_pop)
	motion.tween_property(_level_pop, "modulate:a", 0.0, 0.2)
	motion.tween_callback(_level_pop.hide)
	refresh()


## Stops every moment (new run, menu, quit): normal speed, nothing left on screen.
func stop_moments() -> void:
	_moment_token += 1
	banner_active = false
	Engine.time_scale = 1.0
	if _clear_banner != null:
		_clear_banner.visible = false
	if _level_pop != null:
		_level_pop.visible = false
	if _input_blocker != null:
		_input_blocker.visible = false
	if _fade != null:
		_fade.visible = false
	if is_instance_valid(_clear_wave):
		_clear_wave.queue_free()
	if is_instance_valid(_level_vfx):
		_level_vfx.queue_free()
	if player != null:
		player.modulate = Color.WHITE


# --- v0.8.1 room change, gains and pickups ----------------------------------------------

## Fade to black, run `swap` (the next room is built), fade in; the room number pops in.
func fade_room(swap: Callable, ready_check := Callable()) -> void:
	var time := GameData.run_config().room_fade_time
	_fade.visible = true
	move_child(_fade, get_child_count() - 1)
	_fade.color.a = 0.0
	var motion := UiAnim.tween(_fade)
	motion.tween_property(_fade, "color:a", 1.0, time)
	# v0.8.3b: at full black, wait for the next room's frames if they are still loading.
	motion.tween_callback(_hold_black.bind(ready_check, swap, time))


## Black screen (run start): waits for `ready_check`, then calls `done` and fades in.
func hold_loading(ready_check: Callable, done: Callable) -> void:
	_fade.visible = true
	move_child(_fade, get_child_count() - 1)
	_fade.color.a = 1.0
	_hold_black(ready_check, done, GameData.run_config().room_fade_time)


func _hold_black(ready_check: Callable, swap: Callable, time: float) -> void:
	var start := Time.get_ticks_msec()
	while ready_check.is_valid() and not bool(ready_check.call()):
		if _loading_label == null:
			_loading_label = M55UiKit.label(Loc.t("hud.loading"), 18, M55UiKit.MUTED)
			_loading_label.name = "LoadingLabel"
			_loading_label.position = Vector2(820, 500)
			add_child(_loading_label)
		_loading_label.visible = Time.get_ticks_msec() - start >= int(RunWarmup.LOADING_DELAY * 1000.0)
		move_child(_loading_label, get_child_count() - 1)
		await get_tree().process_frame
	if _loading_label != null:
		_loading_label.visible = false
	last_hold_msec = Time.get_ticks_msec() - start
	swap.call()
	_pop_room_number()
	var motion := UiAnim.tween(_fade)
	motion.tween_property(_fade, "color:a", 0.0, time)
	motion.tween_callback(_fade.hide)


func _pop_room_number() -> void:
	if controller.run_state not in ["spawning", "combat", "cleared"]:
		return
	var number: int = maxi(1, controller.current_room_index + 1)
	_room_pop.text = Loc.t("hud.floor_pop" if controller.is_endless() else "hud.room_pop", {"n": number})
	_room_pop.visible = true
	move_child(_room_pop, get_child_count() - 1)
	_room_pop.modulate.a = 1.0
	_room_pop.size = Vector2(360, 60)
	_room_pop.position = Vector2(300, 150)
	var motion := UiAnim.pop_in(_room_pop, 0.36)
	motion.tween_interval(0.7)
	motion.tween_property(_room_pop, "modulate:a", 0.0, 0.3)
	motion.tween_callback(_room_pop.hide)


## "+N" Gold rises from where it was earned (world position).
func float_gain(world_position: Vector2, amount: int) -> void:
	if _fx_layer == null or amount <= 0:
		return
	var screen := get_viewport().get_canvas_transform() * world_position
	UiAnim.float_text(_fx_layer, screen + Vector2(0, -24), "+%d" % amount, Color("ffd76a"))


## New weapons (reward, treasure, shop, event) fly to the WEAPONS button, which pulses.
func _track_new_items() -> void:
	if state == null or controller == null:
		return
	if _known_seed != controller.run_seed or controller.run_state in ["select", "idle"]:
		_known_seed = controller.run_seed
		_known_items.clear()
		for item in state.slots:
			_known_items[int(item.id)] = true
		return
	for item in state.slots:
		var item_id := int(item.id)
		if _known_items.has(item_id):
			continue
		_known_items[item_id] = true
		if state.is_fused(item):
			continue
		var target := inventory_button.get_global_rect().get_center()
		UiAnim.fly_icon(_fx_layer, _icon_for(String(item.type)), Vector2(480, 270), target, _on_icon_arrived)


func _on_icon_arrived() -> void:
	if inventory_button.visible:
		UiAnim.pulse(inventory_button)
	else:
		_pulse_pending = true


func is_input_locked() -> bool:
	return _input_blocker != null and _input_blocker.visible


## New choice screen: the panel opens, the cards slide in one after another, and taps are
## ignored for a moment (tap lock; kept with Reduce motion).
func _reveal_choice() -> void:
	var config := GameData.run_config()
	_input_blocker.visible = true
	move_child(_input_blocker, get_child_count() - 1)
	_input_unlock_token += 1
	UiAnim.timer(self, config.choice_input_lock).timeout.connect(_unlock_input.bind(_input_unlock_token))
	# After the screen fills its cards (the caller adds them after _open).
	call_deferred("_stagger_cards", config.card_pick_time * 0.5 if _pick_ghost else 0.0)


## Card-like buttons of the open screen, in order (cards or the action list).
func _card_nodes() -> Array:
	var result: Array = []
	for child in options.get_children():
		if child is Button and not child.is_queued_for_deletion():
			result.append(child)
	if result.is_empty() and _option_list != null and is_instance_valid(_option_list):
		for child in _option_list.get_children():
			if child is Button and not child.is_queued_for_deletion():
				result.append(child)
	return result


func _stagger_cards(delay: float) -> void:
	_pick_ghost = false
	if mode in CHOICE_MODES:
		UiAnim.stagger_in(_card_nodes(), delay)


## The picked card scales up and glows, the others fade and drop, then the screen closes.
## Played on a copy of the panel, so the pick itself (game logic) happens at once.
func _play_pick(index: int) -> void:
	var cards := _card_nodes()
	if index < 0 or index >= cards.size() or not panel.visible:
		return
	var copy := UiAnim.ghost(panel, _fx_layer)
	if copy == null:
		return
	var chosen: Control = null
	var others: Array = []
	for card_index in range(cards.size()):
		var copied := copy.get_node_or_null(panel.get_path_to(cards[card_index])) as Control
		if copied == null:
			continue
		if card_index == index:
			chosen = copied
		else:
			others.append(copied)
	_fx_layer.move_to_front()
	# Skinned cards: the selected glow shows around the picked card.
	UiSkin.set_glow(chosen, true)
	UiAnim.pick(copy, chosen, others)
	_pick_ghost = true


func _unlock_input(token: int) -> void:
	if token == _input_unlock_token:
		_input_blocker.visible = false


## Frame and header colours for the open screen.
func _style_screen(style: Dictionary) -> void:
	panel.add_theme_stylebox_override("panel", M55UiKit.panel_style(style.frame))
	var header := StyleBoxFlat.new()
	header.bg_color = style.header_fill
	header.set_corner_radius_all(4)
	header.content_margin_top = 2
	header.content_margin_bottom = 2
	header.content_margin_left = 10
	header.content_margin_right = 10
	if style.header_fill.a > 0.0:
		header.border_color = style.frame
		header.set_border_width_all(1)
	title_label.add_theme_stylebox_override("normal", header)
	title_label.add_theme_color_override("font_color", style.header_text)


## Frame/header style in the rarity colour (RunConfig.rarity_colors).
func rarity_style(rarity: int) -> Dictionary:
	var colors: Array[Color] = GameData.run_config().rarity_colors
	var color: Color = colors[clampi(rarity, 0, colors.size() - 1)]
	return {"frame": color, "header_fill": color.darkened(0.68), "header_text": color.lightened(0.3)}


func _reset_screen_style() -> void:
	panel.add_theme_stylebox_override("panel", M55UiKit.panel_style())
	title_label.remove_theme_stylebox_override("normal")
	title_label.remove_theme_color_override("font_color")
	title_label.custom_minimum_size.y = 0.0
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	panel.remove_meta("ui_skin_role")
	title_label.remove_meta("ui_skin_role")
	_skin_active = false
	if _ornament_layer != null:
		_ornament_layer.visible = false


## v0.8.1 UI skin for this screen (after _style_screen): modal frame, title ribbon of `kind`
## (UiSkin.RIBBONS), ornaments; buttons added after this use the skin. Each part falls back
## to the code-drawn style when its art file is missing.
func _skin_screen(kind: String) -> void:
	_skin_active = true
	UiSkin.apply_modal(panel)
	UiSkin.apply_ribbon(title_label, String(UiSkin.RIBBONS.get(kind, "ribbon_stone")))
	_place_ornaments()
	# Again after the panel has laid out with the frame's content margins.
	call_deferred("_place_ornaments")


## Path screen ribbon: red when a boss is ahead or in Hardcore, otherwise bronze.
func _path_ribbon_kind() -> String:
	var hardcore := state != null and state.mode != null and state.mode.id == "hardcore"
	return "boss" if hardcore or state.is_boss_choice() else "path"


## Ornaments outside the modal's left and right edges, vertically centred. They scale down
## (aspect kept) to the free side space and hide when it is below 56 UI px.
func _place_ornaments() -> void:
	if not _skin_active or UiSkin.texture("modal_ornament_left") == null or UiSkin.texture("modal_ornament_right") == null:
		if _ornament_layer != null:
			_ornament_layer.visible = false
		return
	if _ornament_layer == null:
		# A child of the panel (fitted to it), so the ornaments fade and scale with the modal
		# and are copied into the pick ghost. Drawn behind the panel content.
		_ornament_layer = Control.new()
		_ornament_layer.name = "SkinOrnaments"
		_ornament_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(_ornament_layer)
		panel.move_child(_ornament_layer, 0)
		for side in ["left", "right"]:
			var ornament := TextureRect.new()
			ornament.name = "Ornament_" + side
			ornament.texture = UiSkin.texture("modal_ornament_" + side)
			ornament.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ornament.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ornament.stretch_mode = TextureRect.STRETCH_SCALE
			ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ornament_layer.add_child(ornament)
		_ornament_layer.resized.connect(_place_ornaments)
	var modal_width := maxf(panel.size.x, panel.offset_right - panel.offset_left)
	var modal_height := panel.size.y
	var fit := UiSkin.ornament_size(get_viewport_rect().size.x, modal_width)
	_ornament_layer.visible = bool(fit.visible)
	if not fit.visible:
		return
	# Layer coordinates: the layer sits inside the panel's content margins.
	var origin := _ornament_layer.position
	var top := (modal_height - float(fit.height)) * 0.5 - origin.y
	var left := _ornament_layer.get_node("Ornament_left") as TextureRect
	var right := _ornament_layer.get_node("Ornament_right") as TextureRect
	left.size = Vector2(fit.width, fit.height)
	right.size = left.size
	left.position = Vector2(-origin.x - float(fit.width), top)
	right.position = Vector2(modal_width - origin.x, top)


func show_boss_intro(boss_id: String) -> void:
	var story := GameData.story()
	if _boss_banner == null or story.boss_name(boss_id) == "":
		return
	_boss_banner.set_meta("boss", boss_id)
	(_boss_banner.find_child("BossName", true, false) as Label).text = Loc.t(story.boss_name(boss_id))
	(_boss_banner.find_child("BossLine", true, false) as Label).text = Loc.t(story.boss_line(boss_id))
	_boss_banner.visible = true
	_boss_banner.modulate.a = 1.0
	if _boss_tween != null:
		_boss_tween.kill()
	_place_centered(_boss_banner, 230, 118, 730, 186)
	# v0.8.1: slides in from the top (Reduce motion: fades in).
	UiAnim.slide_from_top(_boss_banner, 190.0, 0.35)
	_boss_tween = create_tween()
	_boss_tween.tween_interval(story.boss_intro_time)
	_boss_tween.tween_property(_boss_banner, "modulate:a", 0.0, 0.4)
	_boss_tween.tween_callback(_hide_boss_intro)


## v0.8.3: Final Boss phase line in the boss banner. P2: "The Heart beats faster...";
## P3: the Ultimate name.
func show_boss_phase(boss_id: String, new_phase: int, final := true) -> void:
	var story := GameData.story()
	if _boss_banner == null or story.boss_name(boss_id) == "":
		return
	var line_key := "boss.phase2" if new_phase == 2 else "boss.%s.ult" % boss_id
	if not final:
		line_key = "boss.enraged"
	_boss_banner.set_meta("boss", boss_id)
	_boss_banner.set_meta("phase_line", line_key)
	(_boss_banner.find_child("BossName", true, false) as Label).text = Loc.t(story.boss_name(boss_id))
	# v0.8.5b: the banner names the phase ("PHASE 2  ·  The Heart beats faster…").
	(_boss_banner.find_child("BossLine", true, false) as Label).text = Loc.t("boss.phase_line", {"n": new_phase, "text": Loc.t(line_key)})
	_boss_banner.visible = true
	_boss_banner.modulate.a = 1.0
	if _boss_tween != null:
		_boss_tween.kill()
	_place_centered(_boss_banner, 230, 118, 730, 186)
	UiAnim.slide_from_top(_boss_banner, 190.0, 0.3)
	_boss_tween = create_tween()
	_boss_tween.tween_interval(maxf(1.2, story.boss_intro_time * 0.7))
	_boss_tween.tween_property(_boss_banner, "modulate:a", 0.0, 0.4)
	_boss_tween.tween_callback(_hide_boss_intro)


func _hide_boss_intro() -> void:
	_boss_banner.visible = false


func _build_result_parts() -> void:
	var column := $DeathPanel/VBox as VBoxContainer
	_retry_button = $DeathPanel/VBox/RetryButton as Button
	_build_result_screen()
	_result_badges = HBoxContainer.new()
	_result_badges.name = "ResultBadges"
	_result_badges.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_badges.add_theme_constant_override("separation", 14)
	column.add_child(_result_badges)
	_result_mode_label = M55UiKit.rich_label("", 17, M55UiKit.CREAM)
	_result_mode_label.name = "ResultMode"
	_result_mode_label.fit_content = true
	_result_mode_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_result_mode_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_badges.add_child(_result_mode_label)
	_result_story = M55UiKit.label("", M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	_result_story.name = "RunStory"
	_result_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_result_story)
	# Time and kills (the controller's Hint label) on its own stat row.
	var hint := $DeathPanel/VBox/Hint as Label
	var time_row := PanelContainer.new()
	time_row.name = "TimeRow"
	time_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(time_row)
	hint.reparent(time_row, false)
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", M55UiKit.CREAM)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stat_row_style(time_row)
	# The other stats: one RichTextLabel; a stat_row plate is drawn behind each line.
	_result_stat_block = Control.new()
	_result_stat_block.name = "StatBlock"
	_result_stat_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_result_stat_block)
	_result_stats = M55UiKit.rich_label("", 16, M55UiKit.CREAM, true)
	_result_stats.name = "RunStats"
	_result_stats.add_theme_constant_override("line_separation", RESULT_LINE_GAP)
	_result_stats.anchor_right = 1.0
	_result_stat_block.add_child(_result_stats)
	# Deferred: the plates are rebuilt after the label lays out (never while it is busy).
	_result_stats.resized.connect(_place_stat_rows, CONNECT_DEFERRED)
	_result_items = HBoxContainer.new()
	_result_items.name = "RunWeapons"
	_result_items.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_items.add_theme_constant_override("separation", 8)
	column.add_child(_result_items)
	var buttons := HBoxContainer.new()
	buttons.name = "ResultButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_retry_button.reparent(buttons, false)
	_retry_button.custom_minimum_size = Vector2(220, 45)
	_result_menu_button = M55UiKit.button("", 45, Color("5e7895"))
	_result_menu_button.name = "ResultMenuButton"
	_result_menu_button.custom_minimum_size.x = 220
	_result_menu_button.pressed.connect(controller.quit_run_to_menu)
	buttons.add_child(_result_menu_button)


## v0.8.2c (Batch 11): full-screen opaque backdrop behind the results panel, the title art above
## it and the NEW RECORD! stamp. They follow the panel's visibility. Each part falls back to a
## code-drawn look when its art is missing.
func _build_result_screen() -> void:
	var overlay := result_panel.get_parent()
	_result_backdrop = ColorRect.new()
	_result_backdrop.name = "ResultBackdrop"
	_result_backdrop.color = Color("0b1018")
	_result_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_backdrop.visible = false
	overlay.add_child(_result_backdrop)
	overlay.move_child(_result_backdrop, result_panel.get_index())
	var art := TextureRect.new()
	art.name = "BackdropArt"
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_backdrop.add_child(art)
	_result_title_plate = PanelContainer.new()
	_result_title_plate.name = "ResultTitle"
	_result_title_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_title_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_result_title_plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_result_title_plate.visible = false
	overlay.add_child(_result_title_plate)
	_place_centered(_result_title_plate, RESULT_TITLE_RECT.position.x, RESULT_TITLE_RECT.position.y, RESULT_TITLE_RECT.end.x, RESULT_TITLE_RECT.end.y)
	var title := $DeathPanel/VBox/Title as Label
	title.reparent(_result_title_plate, false)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	title.add_theme_constant_override("outline_size", 5)
	_record_stamp = Control.new()
	_record_stamp.name = "RecordStamp"
	_record_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_record_stamp.visible = false
	overlay.add_child(_record_stamp)
	_place_centered(_record_stamp, RECORD_STAMP_RECT.position.x, RECORD_STAMP_RECT.position.y, RECORD_STAMP_RECT.end.x, RECORD_STAMP_RECT.end.y)
	var stamp_art := UiSkin.texture("record_stamp")
	if stamp_art != null:
		var plate := TextureRect.new()
		plate.name = "StampArt"
		plate.texture = stamp_art
		plate.set_anchors_preset(Control.PRESET_FULL_RECT)
		plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plate.stretch_mode = TextureRect.STRETCH_SCALE
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_record_stamp.add_child(plate)
	else:
		var fallback := Panel.new()
		fallback.name = "StampFallback"
		fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback.offset_left = 8
		fallback.offset_top = 10
		fallback.offset_right = -8
		fallback.offset_bottom = -10
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback.add_theme_stylebox_override("panel", M55UiKit.panel_style(M55UiKit.GOLD, Color("7a1f26")))
		_record_stamp.add_child(fallback)
	_new_record_label = M55UiKit.rich_label("", 17, UiSkin.font_color("record_stamp", Color("fff1c2")), true)
	_new_record_label.name = "NewRecord"
	_new_record_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_new_record_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_new_record_label.offset_top = 18
	_new_record_label.offset_bottom = -12
	_new_record_label.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.03, 0.9))
	_new_record_label.add_theme_constant_override("outline_size", 4)
	_record_stamp.add_child(_new_record_label)
	result_panel.visibility_changed.connect(_sync_result_screen)


## The stamp art is already drawn tilted (RECORD_STAMP_ART_TILT); the whole stamp turns by the
## rest so it reads at ui.results.record_angle, and the text follows the plate's tilt.
func _orient_record_stamp() -> void:
	var angle := GameData.feedback().ui_record_angle
	var art_tilt := RECORD_STAMP_ART_TILT if UiSkin.has_role("record_stamp") else 0.0
	_record_stamp.pivot_offset = RECORD_STAMP_RECT.size * 0.5
	_record_stamp.rotation_degrees = angle - art_tilt
	_new_record_label.pivot_offset = RECORD_STAMP_RECT.size * 0.5
	_new_record_label.rotation_degrees = art_tilt


func _sync_result_screen() -> void:
	var shown := result_panel.visible
	_result_backdrop.visible = shown
	_result_title_plate.visible = shown
	if not shown:
		_record_stamp.visible = false


func _stat_row_style(control: Control) -> void:
	var box := UiSkin.style_box("stat_row")
	if box == null:
		var flat := M55UiKit.panel_style(Color("526070"), Color("141c28"))
		flat.content_margin_left = 12
		flat.content_margin_right = 12
		control.add_theme_stylebox_override("panel", flat)
	else:
		control.add_theme_stylebox_override("panel", box)
		control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	control.custom_minimum_size.y = RESULT_ROW_HEIGHT


## One stat_row plate behind each line of _result_stats (rebuilt when the text lays out).
func _place_stat_rows() -> void:
	if _result_stat_block == null or _result_stats == null:
		return
	for child in _result_stat_block.get_children():
		if child != _result_stats:
			_result_stat_block.remove_child(child)
			child.queue_free()
	var lines := _result_stats.get_line_count()
	var height := _result_stats.get_content_height()
	_result_stat_block.custom_minimum_size.y = height
	_result_stats.offset_bottom = 0.0
	for line in range(lines):
		var top := _result_stats.get_line_offset(line)
		var bottom := _result_stats.get_line_offset(line + 1) - RESULT_LINE_GAP if line + 1 < lines else float(height)
		var middle := (top + bottom) * 0.5
		var plate := Panel.new()
		plate.name = "StatRow%d" % line
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.show_behind_parent = false
		_stat_row_style(plate)
		plate.anchor_right = 1.0
		plate.offset_top = middle - RESULT_ROW_HEIGHT * 0.5
		plate.offset_bottom = middle + RESULT_ROW_HEIGHT * 0.5
		_result_stat_block.add_child(plate)
		_result_stat_block.move_child(plate, 0)


## Results stat text (bbcode / plain) and the stat row plates (tests and review).
func result_stat_rows() -> Array[Control]:
	var rows: Array[Control] = [$DeathPanel/VBox/TimeRow as Control]
	if _result_stat_block != null:
		for child in _result_stat_block.get_children():
			if child is Panel:
				rows.append(child)
	return rows


## v0.8.5b: like _place, but x is kept relative to the screen centre (960-wide layout values).
## On wide phones (stretch aspect "expand") the viewport is wider than 960 px and the centred
## panels move with it; centred titles and banners now move with them.
func _place_centered(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	_place(control, left - 480.0, top, right - 480.0, bottom)
	control.anchor_left = 0.5
	control.anchor_right = 0.5


func _place(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _layout_hud() -> void:
	$M1Label.visible = false
	$HelpLabel.visible = false
	_place($HPLabel, 80, 19, 255, 40)
	_place($HPBar, 80, 42, 255, 60)
	_place(exp_label, 80, 62, 255, 84)
	# Under the EXP text (the label box is 30 px tall), above the Endless tier line.
	_place(_exp_bar, 80, 89, 255, 93)
	_place(_hp_trail, 80, 42, 255, 60)
	_place(_gold_icon, 274, 20, 298, 44)
	_place(gold_label, 302, 19, 450, 44)
	# v0.8.2b (H2): a wider room plate; the timer and kills plates moved right, so long room
	# names (EN "Room 10 / 12  CHALLENGE", Thai) never touch the Kills panel.
	_place($RoomLabel, 276, 47, 480, 72)
	# v0.8.2: the Heart Clock icon sits left of the run time.
	_place($TimerLabel, 515, 19, 585, 44)
	_place($KillsLabel, 498, 47, 585, 72)
	_place($EnemyLabel, 600, 20, 800, 49)
	_place(_twist_label, 270, 78, 600, 100)
	_place(_blessing_label, 270, 100, 600, 122)
	# Under the portrait; the tier sits below the EXP line (30 px tall in Thai and English).
	_place(_mode_icon, 31, 80, 59, 108)
	_place(_tier_label, 64, 95, 255, 120)
	_place(inventory_button, 620, 72, 746, 112)
	_place(shop_button, 620, 116, 746, 156)
	_place(treasure_button, 753, 116, 910, 156)
	$EnemyLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Long room names (e.g. CHALLENGE, Thai names) must not run into the Kills counter.
	$RoomLabel.clip_text = true
	$RoomLabel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	$SelectionPanel/VBox.add_theme_constant_override("separation", 8)
	scroll.custom_minimum_size.y = 0.0
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation", 10)
	close_button.custom_minimum_size = Vector2(145, 44)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	result_panel.anchor_left = 0.5
	result_panel.anchor_top = 0.5
	result_panel.anchor_right = 0.5
	result_panel.anchor_bottom = 0.5
	result_panel.offset_left = -RESULT_PANEL_SIZE.x * 0.5
	result_panel.offset_right = RESULT_PANEL_SIZE.x * 0.5
	result_panel.offset_top = RESULT_PANEL_TOP - 270.0
	result_panel.offset_bottom = RESULT_PANEL_TOP - 270.0 + RESULT_PANEL_SIZE.y
	($DeathPanel/VBox as VBoxContainer).add_theme_constant_override("separation", 7)
	M55UiKit.apply_joystick_opacity([$MovementJoystick, $AimJoystick])


func _apply_theme() -> void:
	panel.add_theme_stylebox_override("panel", M55UiKit.panel_style())
	result_panel.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("b88c5b")))
	for button_node in [inventory_button, shop_button, treasure_button, close_button, $DashButton, _retry_button]:
		M55UiKit.style_button(button_node)
	var hp := $HPBar as ProgressBar
	hp.add_theme_stylebox_override("background", M55UiKit.panel_style(Color("526070"), Color("192433")))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("c64f55")
	hp.add_theme_stylebox_override("fill", fill)
	for label_node in [exp_label, gold_label, $RoomLabel, $TimerLabel, $KillsLabel, $EnemyLabel]:
		label_node.add_theme_color_override("font_color", M55UiKit.CREAM)
		label_node.add_theme_font_size_override("font_size", 16)


func refresh() -> void:
	if state == null:
		return
	exp_label.text = Loc.t("hud.level_exp", {"level": state.level, "exp": state.exp, "need": state.exp_threshold()})
	_refresh_gold()
	_refresh_exp_bar()
	_track_new_items()
	shop_button.visible = false
	treasure_button.visible = false
	inventory_button.visible = controller.run_state not in ["victory", "defeat", "select"] and mode == ""
	_gold_icon.visible = gold_label.visible
	_fuse_badge.visible = _ready_recipe_count() > 0
	_refresh_level_badge()
	refresh_flask()
	_pause_button.visible = controller.run_state in ["spawning", "combat", "cleared"] and mode == ""
	_portrait.texture = _hero_icon(controller.selected_character)
	_portrait.self_modulate = _hero_tint(controller.selected_character)
	var run_mode: RunModeDefinition = state.mode
	_mode_icon.texture = UiIcons.texture(run_mode.icon)
	_mode_icon.visible = _portrait.visible and controller.run_state not in ["select", "idle"]
	_tier_label.visible = _mode_icon.visible and run_mode.endless
	_tier_label.text = Loc.t("hud.tier", {"tier": state.tier()})


func _hero_frames(kind: String) -> SpriteFrames:
	var hero := GameData.hero(kind)
	var actor := hero.visual_actor() if hero != null else "warrior"
	if CHARACTER_ART.has(actor):
		return CHARACTER_ART[actor]
	var path := String(PixelAnimator.PRODUCTION_FRAMES.get(actor, ""))
	if path != "" and ResourceLoader.exists(path):
		return load(path) as SpriteFrames
	return CHARACTER_ART["warrior"]


func _hero_tint(kind: String) -> Color:
	var hero := GameData.hero(kind)
	return hero.visual_tint() if hero != null else Color.WHITE


## Weapon or fused-weapon icon. Missing art gets a generated placeholder (reserved art paths win).
func _icon_for(kind: String) -> Texture2D:
	if ITEM_ICONS.has(kind):
		return ITEM_ICONS[kind]
	if _icon_cache.has(kind):
		return _icon_cache[kind]
	var reserved := "res://assets/pixel/%s/icon_%s.png" % [kind, kind]
	var texture: Texture2D = load(reserved) as Texture2D if ResourceLoader.exists(reserved) else _placeholder_icon(kind)
	_icon_cache[kind] = texture
	return texture


func _placeholder_icon(kind: String) -> Texture2D:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var recipe := GameData.recipe(kind)
	if recipe != null:
		for y in range(4, 28):
			for x in range(4, 28):
				var edge := x == 4 or y == 4 or x == 27 or y == 27
				image.set_pixel(x, y, M55UiKit.GOLD if edge else (recipe.icon_color_a if x + y < 32 else recipe.icon_color_b))
		for i in range(8, 24):
			image.set_pixel(i, 31 - i, Color("f1e6ce"))
	else:
		# Vine Whip placeholder: a curling green line on a short handle.
		for i in range(4, 29):
			var y := int(16.0 + 7.0 * sin(float(i) * 0.45))
			for t in range(-1, 2):
				image.set_pixel(i, clampi(y + t, 0, 31), Color("2f6b2a") if t != 0 else Color("78e061"))
		for y in range(20, 30):
			image.set_pixel(4, y, Color("8a6a3d"))
			image.set_pixel(5, y, Color("8a6a3d"))
	return ImageTexture.create_from_image(image)


func _item_label(item: Dictionary) -> String:
	if state.is_fused(item):
		return state.item_name(item)
	return Loc.t("item.name_level", {"name": state.item_name(item), "level": state.weapon_level(String(item.type))})


func _hero_icon(kind: String) -> Texture2D:
	return PixelAnimator.frame_region(_hero_frames(kind), "idle_down", 0, Rect2(128, 24, 256, 244))


func _item_icon(kind: String, pixels := 32) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "ItemIcon"
	icon.texture = _icon_for(kind)
	icon.custom_minimum_size = Vector2(pixels, pixels)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return icon


## v0.8.5 Batch 14: a weapon upgrade card shows its own icon (card_<weapon>_<level>); the plain
## weapon icon is the fallback.
func _card_icon(weapon_type: String, level: int, pixels := 32) -> TextureRect:
	var icon := _item_icon(weapon_type, pixels)
	var card := UiIcons.card_texture(weapon_type, level)
	if card != null:
		icon.texture = card
		icon.set_meta("card_icon", UiIcons.card_name(weapon_type, level))
	return icon


func close_modal() -> void:
	if mode in LOCKED_MODES:
		return
	if mode == "replace":
		_cancel_replacement()
		return
	if mode == "shop" and state.pending_interaction == "shop":
		state.finish_interaction()
		advance_flow()
		return
	if mode == "shop" and controller.run_state == "cleared":
		# v0.8.2b: back to the path screen.
		advance_flow()
		return
	if mode == "treasure":
		state.finish_interaction()
		advance_flow()
		return
	force_close()


func force_close() -> void:
	if panel.visible and not _pick_ghost and _fx_layer != null:
		# v0.8.1: the panel closes with the reverse of its open animation (on a copy).
		UiAnim.panel_close(UiAnim.ghost(panel, _fx_layer))
	_pick_ghost = false
	mode = ""
	_extracted_text = ""
	_replacement.clear()
	panel.visible = false
	_dimmer.visible = false
	_start_button.visible = false
	if controller != null and controller.has_method("update_pause"):
		controller.update_pause()
	else:
		get_tree().paused = false
	_set_gameplay_ui_visible(true)
	refresh()
	if _pulse_pending and inventory_button.visible:
		_pulse_pending = false
		UiAnim.pulse(inventory_button)
	if _flow_waiting and controller.run_state == "cleared":
		_flow_waiting = false
		advance_flow()


func _set_gameplay_ui_visible(value: bool) -> void:
	for name in ["HPBar", "HPTrail", "ExpBar", "HPLabel", "EnemyLabel", "RoomLabel", "TimerLabel", "KillsLabel", "ProgressLabel", "GoldLabel", "MovementJoystick", "AimJoystick", "DashButton"]:
		get_node(name).visible = value
	# v0.8.2 HUD parts and skin plates (HudSkin).
	for name in ["HPFrame", "ExpFrame", "GoldPlate", "TimerPlate", "KillsPlate", "RoomPlate", "HeartClock", "FlaskButton", "LevelBadge"]:
		var part := get_node_or_null(name) as CanvasItem
		if part != null:
			part.visible = value
	_portrait.visible = value
	_gold_icon.visible = value
	if _twist_label != null and not value:
		_twist_label.visible = false
		_blessing_label.visible = false
	_mode_icon.visible = value and controller.run_state not in ["select", "idle"]
	_tier_label.visible = _mode_icon.visible and state != null and state.mode.endless
	_pause_button.visible = value and controller.run_state in ["spawning", "combat", "cleared"]
	$M1Label.visible = false
	$HelpLabel.visible = false
	if not value:
		inventory_button.visible = false
		shop_button.visible = false
		treasure_button.visible = false


## Reward, rest, event and event-result modals: the height fits the content plus padding
## (never below `min_height`). The list stops scrolling so the panel grows to it, in both
## directions, staying centred.
func _fit_height(min_height := FIT_MIN_HEIGHT) -> void:
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var width := panel.offset_right - panel.offset_left
	_size_panel(width, min_height)
	panel.pivot_offset = Vector2(width, min_height) * 0.5
	call_deferred("_center_pivot")


func _center_pivot() -> void:
	panel.pivot_offset = panel.size * 0.5


func _size_panel(width: float, height: float) -> void:
	panel.offset_left = -width * 0.5
	panel.offset_right = width * 0.5
	panel.offset_top = -height * 0.5
	panel.offset_bottom = height * 0.5


func _open(new_mode: String, heading: String, details: String, can_close: bool, width := 800.0, height := 430.0) -> void:
	mode = new_mode
	_size_panel(width, height)
	panel.visible = true
	_dimmer.visible = true
	_start_button.visible = new_mode in SETUP_MODES
	_path_reroll_button.visible = false
	_path_shop_button.visible = false
	get_tree().paused = true
	controller._reset_touch_controls()
	_set_gameplay_ui_visible(false)
	player.velocity = Vector2.ZERO
	player._dash_remaining = 0.0
	title_label.text = heading
	info_label.text = details
	info_label.visible = true
	_info_rich.visible = false
	close_button.visible = can_close
	close_button.text = Loc.t("common.back" if new_mode in ["character", "settings", "help", "confirm_quit", "recipes", "fuse_pick", "mode_select", "stash_pick"] else "common.close")
	for child in options.get_children():
		options.remove_child(child)
		child.queue_free()
	_option_list = null
	# Screens that fit their content (_fit_height) turn scrolling off; others scroll.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	options.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_reset_screen_style()
	if _level_badge != null:
		_level_badge.visible = false
	var was_open := panel.modulate.a > 0.99 and _previous_setup != "" and new_mode in SETUP_MODES
	if new_mode in SETUP_MODES and _previous_setup in SETUP_ORDER and _previous_setup != new_mode:
		# Hero -> mode -> stash: the content slides sideways (Back slides the other way).
		UiAnim.slide_content(scroll, 1 if SETUP_ORDER.find(new_mode) > SETUP_ORDER.find(_previous_setup) else -1)
	_previous_setup = new_mode if new_mode in SETUP_MODES else ""
	if not was_open:
		UiAnim.panel_open(panel, Vector2(width, height) * 0.5)
	if new_mode in CHOICE_MODES:
		_reveal_choice()


## Shows the subtitle with inline icons (info_label keeps the plain text).
func _set_info_icons(bbcode: String) -> void:
	_info_rich.text = bbcode
	_info_rich.visible = true
	info_label.visible = false


func _ready_recipe_count() -> int:
	if state == null:
		return 0
	var ready := 0
	for recipe in GameData.RECIPES:
		if state.recipe_ready(recipe):
			ready += 1
	return ready


func _list() -> VBoxContainer:
	if _option_list == null:
		_option_list = VBoxContainer.new()
		_option_list.name = "ActionList"
		_option_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_option_list.add_theme_constant_override("separation", 7)
		options.add_child(_option_list)
	return _option_list


func _option(caption: String, callback: Callable) -> Button:
	var action := M55UiKit.button(caption, 44)
	if _skin_active:
		UiSkin.apply_button(action)
	_list().add_child(action)
	action.pressed.connect(callback)
	return action


func show_character_select(keep_selection := false) -> void:
	_open("character", Loc.t("hero.choose_title"), Loc.t("hero.choose_info"), true, 900, HERO_MODAL_HEIGHT)
	# v0.8.2c: four cards in one row, no scrolling (EN and TH).
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if not keep_selection or not GameData.hero_ids().has(_selected_hero):
		_selected_hero = "warrior"
	for hero in GameData.HEROES:
		_character_option(hero.id)
	_update_hero_choice()


## v0.8.2c hero card (Batch 10): hero_card frame, portrait, name, starting weapon, the three
## stats with their icons, the trait (up to 2 lines). Locked: hero_lock_overlay, name and price.
## Every part falls back to the code-drawn style when its art is missing.
func _character_option(kind: String) -> void:
	var hero := GameData.hero(kind)
	var accent := hero.accent
	var card := M55UiKit.button("", HERO_CARD_HEIGHT, accent)
	card.name = "HeroCard_" + kind
	card.custom_minimum_size.x = HERO_CARD_MIN_WIDTH
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = false
	card.set_meta("hero", kind)
	options.add_child(card)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.anchor_right = 1.0
	content.anchor_bottom = 1.0
	content.name = "CardContent"
	content.offset_left = 8
	content.offset_top = 8
	content.offset_right = -8
	content.offset_bottom = -8
	content.alignment = BoxContainer.ALIGNMENT_BEGIN
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	_skin_hero_card(card, content)
	var portrait_size := GameData.feedback().ui_hero_portrait
	var icon := TextureRect.new()
	icon.name = "HeroPreview"
	var portrait := UiSkin.texture("portrait_" + kind)
	icon.texture = portrait if portrait != null else _hero_icon(kind)
	icon.self_modulate = Color.WHITE if portrait != null else _hero_tint(kind)
	icon.set_meta("portrait_art", portrait != null)
	icon.custom_minimum_size = Vector2(portrait_size, portrait_size)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	var title := M55UiKit.label(Loc.t(hero.display_name).to_upper(), 20, accent)
	title.name = "HeroName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	content.add_child(title)
	# The starting weapon with its icon (the role line is in the Training Hall; with four cards
	# "ROOTBOUND DRUID • VINE WHIP" no longer fits one line).
	var weapon_row := HBoxContainer.new()
	weapon_row.name = "HeroWeapon"
	weapon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	weapon_row.add_theme_constant_override("separation", 4)
	weapon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_row.add_child(_item_icon(hero.starting_weapon, 20))
	var weapon_label := M55UiKit.label(state.weapon_name(hero.starting_weapon).to_upper(), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	weapon_label.name = "HeroWeaponName"
	weapon_row.add_child(weapon_label)
	content.add_child(weapon_row)
	content.add_child(_hero_stats_row(hero))
	var trait_label := M55UiKit.label(Loc.t(hero.trait_text), M55UiKit.MIN_TEXT, accent.lightened(0.25))
	trait_label.name = "HeroTrait"
	trait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trait_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(trait_label)
	_fixed_lines(trait_label, HERO_TRAIT_LINES)
	if not MetaProgress.is_hero_unlocked(kind):
		_lock_hero_card(card, hero)
	card.pressed.connect(_choose_hero.bind(kind))


## HP / ATK / SPD with the Batch 10 icons and the hero's real starting values.
func _hero_stats_row(hero: HeroDefinition) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "HeroStats"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var values := hero_stats(hero)
	for stat_id in ["hp", "atk", "spd"]:
		var art := UiSkin.texture("stat_" + stat_id)
		if art != null:
			var stat_icon := TextureRect.new()
			stat_icon.name = "StatIcon_" + stat_id
			stat_icon.texture = art
			stat_icon.custom_minimum_size = Vector2(16, 16)
			stat_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			stat_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			stat_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			stat_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			stat_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(stat_icon)
		# Code fallback: the letters HP / ATK / SPD before the number.
		var caption := str(values[stat_id]) if art != null else "%s %d" % [stat_id.to_upper(), values[stat_id]]
		var value := M55UiKit.label(caption, M55UiKit.MIN_TEXT, M55UiKit.CREAM)
		value.name = "StatValue_" + stat_id
		row.add_child(value)
		if stat_id != "spd":
			var gap := Control.new()
			gap.custom_minimum_size.x = 6
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(gap)
	return row


## Starting HP (hero base x meta Max HP), the starting weapon's damage and the move speed.
static func hero_stats(hero: HeroDefinition) -> Dictionary:
	var config := GameData.run_config()
	var weapon: WeaponDefinition = null
	for entry in GameData.WEAPONS:
		if entry.weapon_type == hero.starting_weapon:
			weapon = entry
	var hp := hero.base_hp(config.hero_max_hp) * (1.0 + config.meta_max_hp_per_level * MetaProgress.level("max_hp"))
	return {"hp": roundi(hp), "atk": roundi(weapon.base_damage if weapon != null else 0.0), "spd": roundi(config.hero_move_speed)}


## hero_card 9-slice on every button state and the selected glow behind it (art only).
func _skin_hero_card(card: Button, content: Control) -> void:
	var box := UiSkin.style_box("hero_card")
	if box == null:
		return
	for state_name in UiSkin.BUTTON_STATES:
		card.add_theme_stylebox_override(state_name, box)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.set_meta("ui_skin_role", "hero_card")
	var inset: Array = UiSkin.role("hero_card").get("content", [0, 0, 0, 0])
	content.offset_left = float(inset[0])
	content.offset_top = float(inset[1])
	content.offset_right = -float(inset[2])
	content.offset_bottom = -float(inset[3])
	var glow_box := UiSkin.style_box("hero_card_selected_glow")
	if glow_box != null:
		var glow := Panel.new()
		glow.name = "HeroGlow"
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.show_behind_parent = true
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glow.anchor_right = 1.0
		glow.anchor_bottom = 1.0
		glow.add_theme_stylebox_override("panel", glow_box)
		glow.visible = false
		card.add_child(glow)


## Locked card: hero_lock_overlay over the card, with the name and the coin price on it.
func _lock_hero_card(card: Button, hero: HeroDefinition) -> void:
	var overlay_art := UiSkin.texture("hero_lock_overlay")
	var preview := card.find_child("HeroPreview", true, false) as TextureRect
	if preview != null:
		preview.self_modulate = Color(0.25, 0.25, 0.3)
	if overlay_art != null:
		var overlay := TextureRect.new()
		overlay.name = "HeroLockOverlay"
		overlay.texture = overlay_art
		overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		overlay.stretch_mode = TextureRect.STRETCH_SCALE
		overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.anchor_right = 1.0
		overlay.anchor_bottom = 1.0
		card.add_child(overlay)
		# The overlay is a see-through mesh: only the dark portrait shows through it (the
		# name and price are drawn on top); the card text under it is hidden.
		var content := card.get_node("CardContent") as Control
		for child in content.get_children():
			if child.name != "HeroPreview":
				(child as Control).modulate.a = 0.0
	var info := VBoxContainer.new()
	info.name = "HeroLockInfo"
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.anchor_right = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 22
	info.offset_right = -22
	info.offset_top = 26
	info.offset_bottom = -24
	info.add_theme_constant_override("separation", 4)
	card.add_child(info)
	var locked_name := M55UiKit.label(Loc.t(hero.display_name).to_upper(), 20, hero.accent)
	locked_name.name = "HeroLockName"
	locked_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	locked_name.clip_text = true
	locked_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	locked_name.visible = overlay_art != null
	info.add_child(locked_name)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(spacer)
	var lock := M55UiKit.rich_label(Loc.t("hero.locked_price", {"lock": UiIcons.bb(UiIcons.LOCK, 22), "coin": UiIcons.bb(UiIcons.COIN, 22), "coins": hero.coin_cost}), 15, M55UiKit.GOLD, true)
	lock.name = "HeroLock"
	info.add_child(lock)


## Gives a wrapping label a fixed area of `lines` lines; longer text ends with "…".
func _fixed_lines(label: Label, lines: int) -> void:
	label.max_lines_visible = lines
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var spacing := label.get_theme_constant("line_spacing")
	label.custom_minimum_size.y = font.get_height(size) * lines + spacing * (lines - 1)
	label.clip_text = true


func _choose_hero(kind: String) -> void:
	var changed := kind != _selected_hero
	_selected_hero = kind
	_update_hero_choice()
	var card := options.find_child("HeroCard_" + kind, false, false) as Control
	if changed and card != null:
		UiAnim.pulse(card)


func _update_hero_choice() -> void:
	for child in options.get_children():
		if child is Button and child.has_meta("hero"):
			var selected: bool = child.get_meta("hero") == _selected_hero
			child.modulate = Color.WHITE if selected else Color(0.66, 0.72, 0.79)
			var glow := child.get_node_or_null("HeroGlow") as Control
			if glow != null:
				glow.visible = selected
	var unlocked := MetaProgress.is_hero_unlocked(_selected_hero)
	_start_button.disabled = not unlocked
	_start_button.text = Loc.t("mode.next" if unlocked else "hero.locked")
	# A locked hero: the subtitle explains where to unlock it.
	var hero := GameData.hero(_selected_hero)
	info_label.text = Loc.t("hero.choose_info") if unlocked or hero == null else Loc.t("hero.unlock_hint", {"name": Loc.t(hero.display_name), "coins": hero.coin_cost})


## Footer button of the run setup: hero -> mode -> stash pick (only when the stash has items) -> run.
func _start_selected_run() -> void:
	match mode:
		"character":
			if MetaProgress.is_hero_unlocked(_selected_hero):
				show_mode_select()
		"mode_select":
			if _skips_stash():
				_launch_run()
			else:
				show_stash_pick()
		"stash_pick":
			_launch_run()


func _launch_run() -> void:
	var uid := _selected_stash_uid if not MetaProgress.stash_item(_selected_stash_uid).is_empty() else -1
	if GameData.mode(_selected_mode).boss_rush:
		uid = -1
	controller.select_character(_selected_hero, _selected_mode, uid)


func _on_close_pressed() -> void:
	if mode == "character":
		controller.return_to_main_menu()
	elif mode == "mode_select":
		show_character_select(true)
	elif mode == "stash_pick":
		show_mode_select()
	elif mode in ["confirm_quit", "settings", "help"]:
		show_pause_menu()
	elif mode == "recipes":
		show_inventory(_selected_slot)
	elif mode == "fuse_pick":
		show_recipes()
	else:
		close_modal()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if mode == "character":
		controller.return_to_main_menu()
	elif mode in ["mode_select", "stash_pick"]:
		_on_close_pressed()
	elif mode in ["confirm_quit", "settings", "help"]:
		show_pause_menu()
	elif mode == "recipes":
		show_inventory(_selected_slot)
	elif mode == "fuse_pick":
		show_recipes()
	elif mode == "confirm_discard":
		_show_replacement(_replacement.duplicate())
	elif mode == "pause" or mode in ["inventory", "shop", "replace"]:
		close_modal()
	elif mode == "" and controller.run_state in ["spawning", "combat", "cleared"]:
		show_pause_menu()
	get_viewport().set_input_as_handled()


func show_pause_menu() -> void:
	if controller.run_state not in ["spawning", "combat", "cleared"] or mode == "level":
		return
	_open("pause", Loc.t("pause.title"), Loc.t("pause.info"), false, 430, 435)
	_option(Loc.t("pause.resume"), close_modal)
	_option(Loc.t("menu.settings"), show_settings)
	_option(Loc.t("menu.how_to_play"), show_help)
	_option(Loc.t("pause.quit_run"), _confirm_quit)


func show_settings() -> void:
	if mode != "pause" and mode != "settings":
		return
	_open("settings", Loc.t("menu.settings"), Loc.t("settings.info"), true, 680, 524)
	M55UiKit.build_settings(_list(), [$MovementJoystick, $AimJoystick])


func show_help() -> void:
	if mode != "pause" and mode != "help":
		return
	_open("help", Loc.t("menu.how_to_play"), Loc.t("help.info"), true, 800, 440)
	M55UiKit.build_help(_list())


func _confirm_quit() -> void:
	_open("confirm_quit", Loc.t("quit.title"), Loc.t("quit.info"), true, 470, 320)
	_option(Loc.t("quit.yes"), controller.quit_run_to_menu)
	_option(Loc.t("quit.no"), show_pause_menu)


func show_level_choices() -> void:
	if state == null or state.choices.is_empty():
		return
	_level_total = maxi(_level_total, state.pending_levels)
	var pick := _level_total - state.pending_levels + 1
	_open("level", Loc.t("level.title_count", {"i": pick, "n": _level_total}), Loc.t("level.info_pick"), false, 815, 415)
	_style_screen(STYLE_LEVEL)
	_skin_screen("level")
	for passive_id in state.choices:
		var card := M55UiKit.button("", 245, STYLE_LEVEL.frame)
		card.name = "LevelCard_" + passive_id
		card.custom_minimum_size.x = 205
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.anchor_right = 1.0
		content.anchor_bottom = 1.0
		content.offset_left = 10
		content.offset_top = 15
		content.offset_right = -10
		content.offset_bottom = -10
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(content)
		UiSkin.apply_card(card, "card_levelup", content)
		var icon := UiIcons.rect(UiIcons.passive_name(passive_id), 88)
		icon.name = "PassiveIcon"
		content.add_child(icon)
		var heading := M55UiKit.label(Loc.t("passive.%s.name" % passive_id).to_upper(), 19, STYLE_LEVEL.header_text)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(heading)
		var detail := M55UiKit.label(Loc.t(String(PASSIVE_DETAILS.get(passive_id, passive_id))), 15, M55UiKit.MUTED)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(detail)
		card.pressed.connect(_select_passive.bind(passive_id))
		options.add_child(card)


func _select_passive(passive_id: String) -> void:
	if state.pending_levels <= 0 or not state.choices.has(passive_id):
		return
	_play_pick(state.choices.find(passive_id))
	if not state.choose_passive(passive_id):
		return
	if state.pending_levels == 0:
		_level_total = 0
		if controller.run_state == "cleared":
			advance_flow()
		elif state.card_picks > 0 and not state.card_choices.is_empty():
			show_card_choices()
		else:
			force_close()


func _weapon_stats(item: Dictionary) -> String:
	var stats := {"atk": "%.1f" % state.item_damage(item), "range": roundi(state.item_range(item)), "rate": "%.2f" % state.item_attack_rate(item)}
	if state.is_fused(item):
		var recipe := GameData.recipe(String(item.type))
		stats["desc"] = Loc.t(recipe.description) if recipe != null else ""
		return Loc.t("weapon.stats_fused", stats)
	stats["level"] = state.weapon_level(String(item.type))
	stats["max"] = state.MAX_WEAPON_LEVEL
	return Loc.t("weapon.stats_level", stats)


func show_inventory(slot_index := 0) -> void:
	if state == null or controller.run_state in ["victory", "defeat", "select"] or mode == "level":
		return
	_selected_slot = clampi(slot_index, 0, maxi(0, state.slots.size() - 1))
	_open("inventory", Loc.t("hud.weapons"), Loc.t("inventory.info", {"used": state.slots.size(), "max": state.MAX_SLOTS}), true, 820, 440)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 390
	left.add_theme_constant_override("separation", 8)
	options.add_child(left)
	left.add_child(M55UiKit.label(Loc.t("inventory.equipped"), 18, M55UiKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	for index in range(state.MAX_SLOTS):
		var caption := Loc.t("inventory.empty") if index >= state.slots.size() else Loc.t("inventory.slot", {"n": index + 1, "name": _item_label(state.slots[index]).to_upper(), "rarity": state.rarity_name(int(state.slots[index].rarity))})
		var slot := M55UiKit.button(caption, 86, M55UiKit.GOLD if index == _selected_slot else Color("556b82"))
		slot.custom_minimum_size.x = 122
		slot.disabled = index >= state.slots.size()
		if not slot.disabled:
			slot.icon = _icon_for(String(state.slots[index].type))
			slot.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			slot.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
			slot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(slot)
		if not slot.disabled:
			slot.pressed.connect(show_inventory.bind(index))
	var right := VBoxContainer.new()
	right.name = "WeaponDetail"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 9)
	options.add_child(right)
	if state.slots.is_empty():
		return
	var item: Dictionary = state.slots[_selected_slot]
	right.add_child(M55UiKit.label(Loc.t("item.rarity_name", {"rarity": state.rarity_name(int(item.rarity)), "name": state.item_name(item)}), 22, M55UiKit.GOLD))
	right.add_child(_item_icon(String(item.type), 64))
	right.add_child(M55UiKit.label(_weapon_stats(item), 16))
	var main := M55UiKit.button(Loc.t("inventory.main" if _selected_slot == 0 else "inventory.set_main"), 44, M55UiKit.GOLD, _selected_slot != 0)
	main.disabled = _selected_slot == 0
	right.add_child(main)
	main.pressed.connect(_set_main.bind(_selected_slot))
	var ready := _ready_recipe_count()
	var book := M55UiKit.button(Loc.t("recipe.book_ready", {"n": ready}) if ready > 0 else Loc.t("recipe.book"), 42, M55UiKit.GOLD if ready > 0 else Color("556b82"))
	book.name = "RecipeBookButton"
	UiIcons.set_button_icon(book, UiIcons.FUSION, 30)
	right.add_child(book)
	book.pressed.connect(show_recipes)


func _set_main(index: int) -> void:
	state.set_main_slot(index)
	show_inventory(0)


func show_recipes() -> void:
	if state == null or controller.run_state in ["victory", "defeat", "select"] or mode == "level":
		return
	_open("recipes", Loc.t("recipe.book"), Loc.t("recipe.info"), true, 820, 440)
	var list := _list()
	for recipe in GameData.RECIPES:
		var row := HBoxContainer.new()
		row.name = "Recipe_" + recipe.id
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		row.add_child(_item_icon(recipe.id, 40))
		var text := M55UiKit.label(Loc.t("recipe.row", {"name": Loc.t(recipe.display_name).to_upper(), "desc": Loc.t(recipe.description), "a": _ingredient_text(recipe.ingredient_a), "b": _ingredient_text(recipe.ingredient_b)}), M55UiKit.MIN_TEXT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(text)
		var fuse := M55UiKit.button(Loc.t("recipe.fuse"), 44, M55UiKit.GOLD, true)
		fuse.name = "FuseButton"
		fuse.custom_minimum_size.x = 104
		fuse.disabled = not state.recipe_ready(recipe)
		if not fuse.disabled:
			UiIcons.set_button_icon(fuse, UiIcons.FUSION, 26)
		row.add_child(fuse)
		fuse.pressed.connect(_begin_fuse.bind(recipe.id))


func _ingredient_text(weapon_type: String) -> String:
	var held := not state.recipe_slots(weapon_type).is_empty()
	var level := state.weapon_level(weapon_type)
	var weapon_name := state.weapon_name(weapon_type)
	if not held:
		return Loc.t("recipe.not_held", {"name": weapon_name})
	return Loc.t("recipe.ingredient_ready" if level >= state.MAX_WEAPON_LEVEL else "item.name_level", {"name": weapon_name, "level": level})


func _begin_fuse(recipe_id: String) -> void:
	var recipe := GameData.recipe(recipe_id)
	if recipe == null or not state.recipe_ready(recipe):
		return
	var a_slots := state.recipe_slots(recipe.ingredient_a)
	var b_slots := state.recipe_slots(recipe.ingredient_b)
	if a_slots.size() > 1:
		_show_fuse_pick(recipe_id, recipe.ingredient_a, -1)
	elif b_slots.size() > 1:
		_show_fuse_pick(recipe_id, recipe.ingredient_b, a_slots[0])
	else:
		_complete_fuse(recipe_id, a_slots[0], b_slots[0])


## Asks which copy of an ingredient to consume when more than one is held.
func _show_fuse_pick(recipe_id: String, weapon_type: String, chosen_a: int) -> void:
	var recipe := GameData.recipe(recipe_id)
	_open("fuse_pick", Loc.t("fuse.choose_title", {"weapon": state.weapon_name(weapon_type).to_upper()}), Loc.t("fuse.choose_info", {"weapon": state.weapon_name(weapon_type), "recipe": Loc.t(recipe.display_name)}), true, 640, 400)
	for index in state.recipe_slots(weapon_type):
		var item: Dictionary = state.slots[index]
		var choice := _option(Loc.t("fuse.slot", {"n": index + 1, "rarity": state.rarity_name(int(item.rarity)), "name": state.item_name(item)}), _pick_fuse_slot.bind(recipe_id, weapon_type, chosen_a, index))
		choice.name = "FuseSlot_%d" % index
		choice.icon = _icon_for(weapon_type)
		choice.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _pick_fuse_slot(recipe_id: String, weapon_type: String, chosen_a: int, index: int) -> void:
	var recipe := GameData.recipe(recipe_id)
	if weapon_type == recipe.ingredient_a:
		var b_slots := state.recipe_slots(recipe.ingredient_b)
		if b_slots.size() > 1:
			_show_fuse_pick(recipe_id, recipe.ingredient_b, index)
		else:
			_complete_fuse(recipe_id, index, b_slots[0])
	else:
		_complete_fuse(recipe_id, chosen_a, index)


func _complete_fuse(recipe_id: String, slot_a: int, slot_b: int) -> void:
	if state.fuse_recipe(recipe_id, slot_a, slot_b):
		GameAudio.play_sfx("victory")
		player.apply_run_stats()
		show_inventory(mini(slot_a, slot_b))
	else:
		show_recipes()


## "Choose 1 of N" upgrade / passive cards (room reward). Cannot be closed without a pick.
func show_card_choices() -> void:
	if state == null or state.card_choices.is_empty() or state.card_picks <= 0:
		return
	if state.pending_levels > 0:
		return
	var detail := Loc.t("cards.info") if state.card_picks <= 1 else Loc.t("cards.info_picks", {"n": state.card_picks})
	_open("cards", Loc.t("cards.title"), detail, false, 815, 415)
	_style_screen(STYLE_UPGRADE)
	_skin_screen("upgrade")
	for index in range(state.card_choices.size()):
		var choice: Dictionary = state.card_choices[index]
		var is_upgrade: bool = choice.kind == "upgrade"
		var accent: Color = STYLE_UPGRADE.frame if is_upgrade else STYLE_LEVEL.frame
		var card := M55UiKit.button("", 245, accent)
		card.name = "Card_%d" % index
		card.custom_minimum_size.x = 205
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.anchor_right = 1.0
		content.anchor_bottom = 1.0
		content.offset_left = 10
		content.offset_top = 15
		content.offset_right = -10
		content.offset_bottom = -10
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(content)
		UiSkin.apply_card(card, "card_upgrade" if is_upgrade else "card_levelup", content)
		var heading_text := ""
		var detail_text := ""
		if is_upgrade:
			var weapon_icon := _card_icon(String(choice.type), int(choice.level), 88)
			weapon_icon.name = "WeaponIcon"
			content.add_child(weapon_icon)
			var kind_label := M55UiKit.label(Loc.t("cards.weapon_upgrade"), M55UiKit.MIN_TEXT, STYLE_UPGRADE.header_text)
			kind_label.name = "CardKind"
			kind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			content.add_child(kind_label)
			var upgrade := GameData.upgrade_card(String(choice.type), int(choice.level))
			var definition := state.definition(String(choice.type))
			heading_text = Loc.t("cards.upgrade_heading", {"weapon": state.weapon_name(String(choice.type)).to_upper(), "level": int(choice.level)})
			detail_text = Loc.t(upgrade.description) if upgrade != null else ""
		else:
			var icon := UiIcons.rect(UiIcons.passive_name(String(choice.type)), 64)
			icon.name = "PassiveIcon"
			content.add_child(icon)
			heading_text = Loc.t("passive.%s.name" % String(choice.type)).to_upper()
			detail_text = Loc.t(String(PASSIVE_DETAILS.get(String(choice.type), String(choice.type))))
		var heading := M55UiKit.label(heading_text, 18)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(heading)
		var detail_label := M55UiKit.label(detail_text, 15, M55UiKit.MUTED)
		detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(detail_label)
		card.pressed.connect(_select_card.bind(index))
		options.add_child(card)


func _select_card(index: int) -> void:
	if state.card_picks <= 0 or index < 0 or index >= state.card_choices.size():
		return
	_play_pick(index)
	if not state.choose_card(index):
		_pick_ghost = false
		return
	player.apply_run_stats()
	if state.card_picks > 0 and not state.card_choices.is_empty():
		show_card_choices()
	elif controller.run_state == "cleared":
		advance_flow()
	else:
		force_close()


## v0.8.2b shop: opened from the path screen (once per room) or from an old Shop room. Every
## item is a card in a 3 x 2 grid, all visible at 960x540 (no scrolling), Batch 8 skin. No
## reroll and no selling. `selected_offer_id` is kept for older callers (unused).
func show_shop(_selected_offer_id := -1) -> void:
	if state == null or controller.run_state != "cleared" or state.pending_levels > 0:
		return
	if state.pending_interaction != "shop" and state.shop_room != state.current_room:
		return
	_open("shop", Loc.t("shop.title"), Loc.t("shop.info_v2", {"icon": "", "gold": state.gold}).strip_edges(), true, SHOP_MODAL.x, SHOP_MODAL.y)
	_style_screen(STYLE_NEUTRAL)
	_skin_screen("neutral")
	_set_info_icons(Loc.t("shop.info_v2", {"icon": UiIcons.bb(UiIcons.GOLD), "gold": state.gold}))
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.name = "ShopGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	options.add_child(grid)
	for offer in state.shop_offers:
		grid.add_child(_shop_card(offer))
	close_button.text = Loc.t("common.back")


func _shop_card(offer: Dictionary) -> Button:
	var kind := String(offer.kind)
	var rarity := int(offer.get("rarity", 0))
	var accent: Color = rarity_style(rarity).frame if kind == "weapon" else M55UiKit.GOLD
	var card := M55UiKit.button("", int(SHOP_CARD.y), accent)
	card.name = "ShopCard_%d" % int(offer.id)
	card.custom_minimum_size = SHOP_CARD
	card.focus_mode = Control.FOCUS_NONE
	# The card is only a frame; its BUY button takes the tap.
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_meta("offer", int(offer.id))
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.anchor_right = 1.0
	content.anchor_bottom = 1.0
	content.offset_left = 10
	content.offset_top = 8
	content.offset_right = -10
	content.offset_bottom = -8
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	UiSkin.apply_card(card, "card_neutral", content)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	content.add_child(head)
	var icon: TextureRect
	match kind:
		"weapon":
			icon = _item_icon(String(offer.type), 38)
		"upgrade":
			icon = _card_icon(String(offer.type), state.weapon_level(String(offer.type)) + 1, 38)
		"passive":
			icon = UiIcons.rect(UiIcons.passive_name(String(offer.type)), 38)
		"flask":
			icon = UiIcons.rect(UiIcons.FLASK, 38)
		"heal":
			icon = UiIcons.rect(UiIcons.HEAL, 38)
		_:
			icon = UiIcons.rect(UiIcons.CHARM, 38)
	icon.name = "OfferIcon"
	head.add_child(icon)
	# The icon and the name tell the kind (weapon, card, passive, charm, flask).
	var name_label := M55UiKit.label(_offer_name(offer), 17, accent.lightened(0.3) if kind == "weapon" else M55UiKit.CREAM)
	name_label.name = "OfferName"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(name_label)
	var detail := M55UiKit.label(_offer_detail(offer), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	detail.name = "OfferDetail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(detail)
	_fixed_lines(detail, 2)
	var buy := M55UiKit.button(Loc.t("shop.sold") if bool(offer.sold) else Loc.t("shop.buy", {"price": int(offer.price)}), 36, M55UiKit.GOLD, true)
	buy.name = "BuyButton"
	buy.mouse_filter = Control.MOUSE_FILTER_STOP
	var blocked := _offer_blocked(offer)
	buy.disabled = bool(offer.sold) or state.gold < int(offer.price) or blocked != ""
	if blocked != "" and not bool(offer.sold):
		buy.text = blocked
	elif not bool(offer.sold):
		UiIcons.set_button_icon(buy, UiIcons.GOLD, 24)
	if _skin_active:
		UiSkin.apply_button(buy, true)
	buy.pressed.connect(_buy.bind(int(offer.id)))
	content.add_child(buy)
	if kind == "weapon":
		UiSkin.add_gem(card, rarity)
		if DivineFx.is_divine(rarity):
			DivineFx.decorate_card(card)
	if bool(offer.sold):
		card.modulate = Color(0.6, 0.6, 0.65)
	return card


## Why an offer cannot be bought now ("" = it can, gold aside).
func _offer_blocked(offer: Dictionary) -> String:
	match String(offer.kind):
		"flask":
			if not state.flask_on_sale():
				return Loc.t("shop.flask_full")
		"special":
			if state.treasure_bonus >= GameData.run_config().shop_charm_bonus:
				return Loc.t("shop.charm_owned")
		"upgrade":
			if not state.upgradeable_types().has(String(offer.type)):
				return Loc.t("shop.already_max")
		"passive":
			if state.is_passive_maxed(String(offer.type)):
				return Loc.t("shop.already_max")
	return ""


func _offer_detail(offer: Dictionary) -> String:
	match String(offer.kind):
		"upgrade":
			var card := state.next_upgrade_card(String(offer.type))
			return Loc.t(card.description) if card != null else Loc.t("shop.already_max")
		"weapon":
			var item := {"type": String(offer.type), "rarity": int(offer.rarity)}
			return Loc.t("shop.weapon_stats", {"atk": "%.1f" % state.item_damage(item), "range": roundi(state.item_range(item)), "rate": "%.2f" % state.item_attack_rate(item)})
		"flask":
			var difficulty := GameData.difficulty()
			return Loc.t("shop.flask_desc", {"percent": roundi(difficulty.heal_flask_amount * 100.0), "count": state.flasks, "max": difficulty.heal_flask_max})
		"heal":
			return Loc.t("shop.heal_desc", {"hp": roundi(GameData.run_config().shop_heal_amount)})
		"passive":
			return Loc.t(String(PASSIVE_DETAILS.get(String(offer.type), "shop.passive_desc")))
		_:
			return Loc.t("shop.charm_desc", {"gold": GameData.run_config().shop_charm_bonus})


## Path screen SHOP button: rolls this room's stock and opens it (once per room).
func show_room_shop() -> void:
	if mode != "path" or controller.run_state != "cleared":
		return
	var room_type := String(controller.get_current_room().get("type", ""))
	if not state.open_room_shop(room_type):
		return
	show_shop()


func _offer_name(offer: Dictionary) -> String:
	match String(offer.kind):
		"weapon":
			return Loc.t("item.rarity_name", {"rarity": state.rarity_name(int(offer.rarity)), "name": state.weapon_name(String(offer.type))})
		"upgrade":
			return Loc.t("shop.offer_card", {"weapon": state.weapon_name(String(offer.type)), "level": state.weapon_level(String(offer.type)) + 1})
		"passive":
			return Loc.t("shop.offer_passive", {"name": Loc.t("passive.%s.name" % String(offer.type))})
		"heal":
			return Loc.t("shop.offer_heal")
		"flask":
			return Loc.t("shop.offer_flask")
		_:
			return Loc.t("shop.offer_charm")


func _buy(offer_id: int) -> void:
	var selected: Dictionary = {}
	for offer in state.shop_offers:
		if offer.id == offer_id:
			selected = offer
	if selected.is_empty():
		return
	if selected.kind == "weapon" and state.slots.size() >= state.MAX_SLOTS and state.gold >= selected.price:
		_show_replacement({"source": "shop", "id": offer_id})
		return
	if state.buy_offer(offer_id, player):
		player.apply_run_stats()
		if String(selected.kind) == "weapon" and DivineFx.is_divine(int(selected.get("rarity", 0))):
			DivineFx.burst(_fx_layer, Vector2(480, 270))
	show_shop()


func show_treasure() -> void:
	if state == null or controller.run_state != "cleared" or state.treasure_claimed or state.pending_levels > 0 or state.pending_interaction != "chest":
		return
	# v0.8.2: the chest offers pick 1 of N first.
	if state.pending_treasure.is_empty() and state.roll_treasure_choices().size() > 1:
		_show_item_choices("treasure_pick", Loc.t("hud.treasure"), Loc.t("reward.choose_info", {"n": state.treasure_choices.size()}), state.treasure_choices, "neutral", _pick_treasure)
		return
	var result := state.claim_treasure()
	if result.has("needs_replacement"):
		_show_replacement({"source": "treasure"})
		return
	var treasure_params := {"gold": result.gold, "rarity": state.rarity_name(result.rarity), "weapon": state.weapon_name(String(result.type)), "gold_icon": "", "weapon_icon": ""}
	_open("treasure", Loc.t("hud.treasure"), Loc.t("treasure.info", treasure_params).strip_edges(), false, 500, 290)
	_style_screen(STYLE_NEUTRAL)
	treasure_params["gold_icon"] = UiIcons.bb(UiIcons.GOLD)
	treasure_params["weapon_icon"] = UiIcons.bb(UiIcons.WEAPON)
	_set_info_icons(Loc.t("treasure.info", treasure_params))
	var continue_button := _option(Loc.t("common.continue"), close_modal)
	continue_button.icon = _icon_for(String(result.type))
	continue_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	continue_button.custom_minimum_size.y = 64
	refresh()


func _pick_treasure(index: int) -> void:
	_play_pick(index)
	if state.choose_treasure(index):
		show_treasure()


func _show_replacement(request: Dictionary) -> void:
	_replacement = request
	_open("replace", Loc.t("replace.title"), Loc.t("replace.info"), true, 680, 380)
	if String(request.get("source", "")) == "reward":
		# The skin frame is thicker and gems need room: 3 weapon names fit at 760 px.
		if UiSkin.has_role("modal_panel"):
			_size_panel(760, 380)
		_skin_screen("neutral")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	options.add_child(grid)
	for index in range(state.slots.size()):
		var item: Dictionary = state.slots[index]
		var slot := M55UiKit.button(Loc.t("inventory.slot", {"n": index + 1, "name": _item_label(item), "rarity": state.rarity_name(int(item.rarity))}), 85)
		slot.custom_minimum_size.x = 180
		slot.icon = _icon_for(String(item.type))
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if _skin_active:
			UiSkin.apply_button(slot)
			UiSkin.add_gem(slot, int(item.rarity))
		grid.add_child(slot)
		slot.pressed.connect(_replace.bind(index))


func _replace(index: int) -> void:
	var source := String(_replacement.get("source", ""))
	var success := false
	if source == "shop":
		success = state.buy_offer(int(_replacement.id), player, index)
	elif source == "treasure":
		success = not state.claim_treasure(index).is_empty()
		if success:
			state.finish_interaction()
	elif source == "reward":
		var result := state.claim_reward(index)
		success = not result.is_empty() and not bool(result.get("needs_replacement", false))
	if success:
		player.apply_run_stats()
		_replacement.clear()
		if source == "shop":
			show_shop()
		elif controller.run_state == "cleared":
			advance_flow()
		else:
			force_close()


## Room grades as coloured letters (the font draws them), e.g. "S A A B".
static func grade_bbcode(grades: Array) -> String:
	var parts: Array[String] = []
	for entry in grades:
		parts.append(_grade_bb(String(entry.grade)))
	return " ".join(parts)


static func _grade_bb(letter: String) -> String:
	var color: Color = HudSkin.GRADE_COLORS.get(letter, M55UiKit.CREAM)
	return "[color=#%s]%s[/color]" % [color.to_html(false), letter]


func show_results(victory: bool) -> void:
	if controller.extraction_pending:
		show_extraction()
		return
	_dimmer.visible = true
	_set_gameplay_ui_visible(false)
	result_panel.visible = true
	# Above every HUD part (the HUD skin adds its nodes after the results parts).
	for layer in [_result_backdrop, result_panel, _result_title_plate, _record_stamp]:
		layer.move_to_front()
	_skin_result_screen(victory)
	var total_rooms: int = controller.dungeon.size()
	var stats_params := {"room": maxi(1, controller.current_room_index + 1), "rooms": maxi(1, total_rooms), "level": state.level, "gold_icon": UiIcons.bb(UiIcons.GOLD), "gold": state.gold, "coin_icon": UiIcons.bb(UiIcons.COIN), "coins": state.coins_earned, "total": MetaProgress.coins()}
	if state.mode.endless:
		stats_params["floor_icon"] = UiIcons.bb("floor_counter")
		stats_params["tier"] = state.tier()
		_result_stats.text = Loc.t("results.stats_endless", stats_params)
	elif state.mode.boss_rush:
		stats_params["boss_icon"] = UiIcons.bb(state.mode.icon)
		stats_params["bosses"] = state.bosses_killed
		_result_stats.text = Loc.t("results.stats_rush", stats_params)
	else:
		_result_stats.text = Loc.t("results.stats", stats_params)
	# v0.8.5: the hero XP goes at the end of the coins line (no extra row on the panel).
	var hero_line := hero_xp_line()
	if hero_line != "":
		_result_stats.text += "    " + hero_line
	if not state.room_grades.is_empty():
		_result_stats.text += "\n" + Loc.t("results.grades", {"grades": grade_bbcode(state.room_grades), "grade": _grade_bb(state.run_grade())})
	if _extracted_text != "":
		_result_stats.text += "\n" + _extracted_text
	_result_mode_label.text = UiIcons.bb(state.mode.icon, 26) + " " + Loc.t(state.mode.display_name).to_upper()
	_record_stamp.visible = bool(controller.new_record)
	_new_record_label.text = Loc.t("results.new_record")
	_orient_record_stamp()
	var story := GameData.story()
	_result_story.text = Loc.t(story.victory_line if victory else story.defeat_line)
	for child in _result_items.get_children():
		_result_items.remove_child(child)
		child.queue_free()
	for item in state.slots:
		_result_items.add_child(_result_weapon_tile(item))
	_result_menu_button.visible = true
	_retry_button.text = Loc.t("results.play_again" if victory else "results.new_run")
	call_deferred("_place_stat_rows")
	_animate_results()


## v0.8.5: the hero XP the run banked, and the new hero level when it went up.
func hero_xp_line() -> String:
	var result: Dictionary = controller.hero_xp_result
	var hero := GameData.hero(String(result.get("hero", "")))
	if hero == null or int(result.get("xp", 0)) <= 0:
		return ""
	var params := {"name": Loc.t(hero.display_name).to_upper(), "xp": int(result.xp), "level": int(result.level_after)}
	if int(result.level_after) > int(result.level_before):
		return Loc.t("results.hero_level_up", params)
	return Loc.t("results.hero_xp", params)


## Backdrop, title plate and panel frame for a win or a loss (Batch 11; code fallback).
func _skin_result_screen(victory: bool) -> void:
	var art := _result_backdrop.get_node("BackdropArt") as TextureRect
	art.texture = UiSkin.texture("results_victory_bg" if victory else "results_defeat_bg")
	_result_backdrop.color = Color("101a24") if victory else Color("140c12")
	_result_backdrop.set_meta("result_kind", "victory" if victory else "defeat")
	var title_role := "results_title_victory" if victory else "results_title_defeat"
	var title_box := UiSkin.style_box(title_role)
	_result_title_plate.add_theme_stylebox_override("panel", title_box if title_box != null else StyleBoxEmpty.new())
	_result_title_plate.set_meta("ui_skin_role", title_role if title_box != null else "")
	var title := _result_title_plate.get_node("Title") as Label
	title.add_theme_font_size_override("font_size", 26)
	if title_box != null:
		title.add_theme_color_override("font_color", UiSkin.font_color(title_role, M55UiKit.CREAM))
	if not UiSkin.apply_modal(result_panel):
		result_panel.add_theme_stylebox_override("panel", M55UiKit.panel_style(Color("b88c5b")))
	# v0.8.5b: Batch 8 button art (NEW RUN / PLAY AGAIN primary gold, BACK TO MENU normal).
	UiSkin.apply_button(_retry_button, true)
	UiSkin.apply_button(_result_menu_button, false)


## One held weapon: weapon_tile with the icon and the rarity gem, the name under it.
func _result_weapon_tile(item: Dictionary) -> VBoxContainer:
	var tile_size := GameData.feedback().ui_weapon_tile
	var holder := VBoxContainer.new()
	holder.name = "ResultWeapon"
	holder.add_theme_constant_override("separation", 1)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile := PanelContainer.new()
	tile.name = "WeaponTile"
	tile.custom_minimum_size = Vector2(tile_size, tile_size)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiSkin.style_box("weapon_tile")
	tile.add_theme_stylebox_override("panel", box if box != null else M55UiKit.panel_style(Color("887052")))
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(tile)
	tile.add_child(_item_icon(String(item.type), int(tile_size * 0.6)))
	var rarity := int(item.get("rarity", 0))
	var gem_art := UiSkin.texture(UiSkin.RARITY_GEMS[clampi(rarity, 0, UiSkin.RARITY_GEMS.size() - 1)])
	if gem_art != null:
		# The weapon_tile art has a round gem socket in its bottom-right corner.
		var gem := TextureRect.new()
		gem.name = "RarityGem"
		gem.texture = gem_art
		gem.set_meta("rarity", rarity)
		gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gem_size := tile_size * 0.26
		var socket := Vector2(tile_size, tile_size) * Vector2(91.0 / 112.0, 98.0 / 112.0)
		var gem_holder := Control.new()
		gem_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(gem_holder)
		gem_holder.add_child(gem)
		gem.position = socket - Vector2.ONE * gem_size * 0.5 - Vector2(6, 6)
		gem.size = Vector2.ONE * gem_size
	# Up to two lines (long fused names wrap between words; Thai keeps its vowels).
	var caption := M55UiKit.label(state.item_name(item).to_upper(), M55UiKit.MIN_TEXT)
	caption.name = "WeaponName"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.custom_minimum_size.x = RESULT_WEAPON_CAPTION
	holder.add_child(caption)
	_fixed_lines(caption, 2)
	return holder


## v0.8.1: the panel opens, stats appear line by line, NEW RECORD! stamps in last.
## Text and visibility are final at once (only the drawing is animated).
func _animate_results() -> void:
	UiAnim.panel_open(result_panel, RESULT_PANEL_SIZE * 0.5)
	var delay := GameData.run_config().result_line_delay
	_result_stats.visible_characters = 0 if not UiAnim.reduce_motion else -1
	if not UiAnim.reduce_motion:
		var motion := UiAnim.tween(_result_stats)
		motion.tween_interval(0.15)
		motion.tween_callback(func() -> void:
			var lines := _result_stats.get_line_count()
			var steps := UiAnim.tween(_result_stats)
			for line in range(lines):
				var end := _result_stats.get_line_range(line).y
				steps.tween_callback(func() -> void: _result_stats.visible_characters = end)
				steps.tween_interval(delay)
			steps.tween_callback(func() -> void: _result_stats.visible_characters = -1)
			if _record_stamp.visible:
				steps.tween_callback(func() -> void: UiAnim.stamp(_record_stamp)))
	elif _record_stamp.visible:
		UiAnim.stamp(_record_stamp)
	if not UiAnim.reduce_motion and _record_stamp.visible:
		_record_stamp.modulate.a = 0.0
	var tiles := _result_items.get_children()
	for index in range(tiles.size()):
		var tile := tiles[index] as Control
		tile.modulate.a = 0.0
		var fade := UiAnim.tween(tile)
		fade.tween_interval(0.1 + index * 0.05)
		fade.tween_property(tile, "modulate:a", 1.0, 0.18)


## Post-clear flow: level-up -> reward cards -> reward weapon -> room popup -> path cards -> exit.
func advance_flow() -> void:
	if state == null or controller.run_state != "cleared":
		return
	if state.pending_levels > 0:
		if mode != "level":
			show_level_choices()
		return
	if state.card_picks > 0 and not state.card_choices.is_empty():
		show_card_choices()
		return
	# v0.8.2b (A1): rewards that fell back to gold (or were not earned) are always explained.
	if not state.notices.is_empty():
		show_notice(state.next_notice())
		return
	if not state.pending_reward.is_empty():
		show_weapon_reward()
		return
	if state.shrine_pending:
		show_shrine()
		return
	match state.pending_interaction:
		"chest":
			show_treasure()
			return
		"shop":
			show_shop()
			return
		"rest":
			show_rest()
			return
		"rush":
			show_rush_pick()
			return
		"event":
			show_event()
			return
	if state.chosen_path.is_empty() and not state.path_choices.is_empty():
		show_path_choices()
		return
	force_close()


## rich: inline gold / coin icons for the path screen subtitle.
func _room_result_text(rich := false) -> String:
	var result: Dictionary = controller.last_room_result
	if result.is_empty():
		return Loc.t("path.info_first")
	var params := {"gold": int(result.get("gold", 0)), "coins": int(result.get("coins", 0)), "gold_icon": UiIcons.bb(UiIcons.GOLD) if rich else "", "coin_icon": UiIcons.bb(UiIcons.COIN) if rich else ""}
	var text := Loc.t("path.room_clear", params)
	if String(result.get("type", "")) == DungeonGenerator.ROOM_CHALLENGE:
		text = Loc.t("path.challenge_done" if bool(result.get("success", true)) else "path.challenge_failed", {"text": text})
	if result.has("upgrade"):
		text = Loc.t("path.with_upgrade", {"text": text, "weapon": state.weapon_name(String(result.upgrade))})
	return text if rich else text.replace("  ", " ").replace("  ", " ").strip_edges()


static func skull_texture() -> Texture2D:
	return UiIcons.texture(UiIcons.SKULL)


func show_path_choices() -> void:
	if state == null or state.path_choices.is_empty():
		return
	var boss := state.is_boss_choice()
	_open("path", Loc.t("path.boss_ahead" if boss else "path.title"), _room_result_text(), false, PATH_MODAL.x, PATH_MODAL.y)
	_style_screen(STYLE_PATH)
	_skin_screen(_path_ribbon_kind())
	_set_info_icons(_room_result_text(true))
	for index in range(state.path_choices.size()):
		options.add_child(_path_card(state.path_choices[index], index))
	if state.path_choices.size() == 1:
		# One card (boss ahead): the normal 3-card width, centred.
		var card := options.get_child(options.get_child_count() - 1) as Control
		var content := panel.get_theme_stylebox("panel")
		var inner := (panel.offset_right - panel.offset_left) - content.content_margin_left - content.content_margin_right
		var gap := float(options.get_theme_constant("separation"))
		card.custom_minimum_size.x = floorf((inner - gap * 2.0) / 3.0)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		options.alignment = BoxContainer.ALIGNMENT_CENTER
	_path_reroll_button.visible = not boss and state.path_rerolls_left > 0
	_path_reroll_button.text = Loc.t("path.reroll", {"n": state.path_rerolls_left})
	_refresh_path_shop_button()


func _path_card(choice: Dictionary, index: int) -> Button:
	var definition := GameData.room_type(String(choice.type))
	var mystery := bool(choice.get("mystery", false))
	var accent: Color = Color("8a97a5") if mystery or definition == null else definition.color
	var card := M55UiKit.button("", PATH_CARD_HEIGHT, accent)
	card.name = "PathCard_%d" % index
	card.custom_minimum_size.x = 250
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.anchor_right = 1.0
	content.anchor_bottom = 1.0
	content.offset_left = 10
	content.offset_top = 12
	content.offset_right = -10
	content.offset_bottom = -10
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 7)
	card.add_child(content)
	if _skin_active:
		UiSkin.apply_card(card, "card_path", content)
	var icon := UiIcons.rect(UiIcons.MYSTERY_ROOM if mystery else UiIcons.room_name(definition.id), 64)
	icon.name = "RoomIcon"
	content.add_child(icon)
	var title := M55UiKit.label(Loc.t("path.mystery") if mystery else Loc.t(definition.display_name).to_upper(), 20)
	title.name = "RoomName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	# v0.8.2b: every card shows the difficulty (5 slots, coloured by level; "?" when mystery).
	content.add_child(_skull_row(int(choice.get("skulls", 0)), mystery))
	var reward := HBoxContainer.new()
	reward.name = "Reward"
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.add_theme_constant_override("separation", 6)
	content.add_child(reward)
	var weapon_type := String(choice.get("weapon_type", ""))
	var twist := "" if mystery else String(choice.get("twist", ""))
	var reward_text := Loc.t("path.unknown_reward")
	if not mystery:
		reward_text = Loc.t(definition.reward_text)
		var reward_icon := definition.reward_icon
		if String(choice.get("reward_kind", "")) == "upgrade" and twist == "cursed":
			# Cursed: a weapon pick replaces the upgrade.
			reward_icon = UiIcons.WEAPON
			reward_text = Loc.t("path.weapon_pick")
			weapon_type = ""
		elif String(choice.get("reward_kind", "")) == "upgrade":
			if weapon_type != "":
				reward_text = Loc.t("path.weapon_upgrade", {"weapon": state.weapon_name(weapon_type)})
			else:
				reward_icon = UiIcons.GOLD
				reward_text = Loc.t("common.plus_gold", {"gold": GameData.run_config().empty_reward_gold})
		if reward_icon != "":
			var reward_image := UiIcons.rect(reward_icon, 32)
			reward_image.name = "RewardIcon"
			reward.add_child(reward_image)
		if String(choice.get("reward_kind", "")) == "upgrade" and weapon_type != "":
			reward.add_child(_item_icon(weapon_type, 32))
	var reward_label := M55UiKit.label(reward_text, 15, M55UiKit.MUTED)
	reward_label.name = "RewardText"
	# Icon(s) and text sit together, centred under the skulls.
	reward_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reward_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reward.add_child(reward_label)
	if twist != "":
		content.add_child(_twist_box(twist))
	# v0.8.4: gimmick-heavy layout hint (hidden on mystery cards).
	if bool(choice.get("hazard", false)) and not mystery:
		var hazard := M55UiKit.label(Loc.t("path.hazard"), M55UiKit.MIN_TEXT, Color("ffb05c"))
		hazard.name = "HazardHint"
		hazard.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(hazard)
	card.pressed.connect(_select_path.bind(index))
	return card


## "Difficulty" label and the 5-slot skull meter (v0.8.2b).
func _skull_row(rating: int, mystery: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Skulls"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var caption := M55UiKit.label(Loc.t("path.difficulty"), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	caption.name = "DifficultyLabel"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	var meter := SkullMeter.new()
	meter.name = "SkullMeter"
	meter.setup(rating, mystery)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(meter)
	return row


## Twist box on a path card: icon, name (twist colour) and the one-line effect.
func _twist_box(twist_id: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "Twist"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := RoomTwists.color(twist_id)
	var style := M55UiKit.panel_style(tint.darkened(0.15), Color(0.04, 0.05, 0.08, 0.82))
	style.set_content_margin_all(5)
	box.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var icon := TextureRect.new()
	icon.name = "TwistIcon"
	icon.texture = RoomTwists.icon(twist_id)
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	var name_label := M55UiKit.label(Loc.t(RoomTwists.name_key(twist_id)).to_upper(), 16, tint.lightened(0.2))
	name_label.name = "TwistName"
	name_label.clip_text = true
	text.add_child(name_label)
	var effect := M55UiKit.label(RoomTwists.effect_text(twist_id), M55UiKit.MIN_TEXT, M55UiKit.CREAM)
	effect.name = "TwistEffect"
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(effect)
	_fixed_lines(effect, 2)
	return box


func _refresh_path_shop_button() -> void:
	var room_type := String(controller.get_current_room().get("type", ""))
	var offered := room_type in M3RunState.ROOM_SHOP_TYPES
	_path_shop_button.visible = mode == "path" and offered
	var open := state.can_open_room_shop(room_type)
	_path_shop_button.disabled = not open
	_path_shop_button.text = Loc.t("path.shop" if open else "path.shop_used")
	UiIcons.set_button_icon(_path_shop_button, UiIcons.GOLD, 26)
	if _skin_active:
		UiSkin.apply_button(_path_shop_button)


func _select_path(index: int) -> void:
	if index < 0 or index >= state.path_choices.size():
		return
	_play_pick(index)
	if not state.choose_path(index):
		return
	controller.on_path_chosen()
	advance_flow()


func _reroll_path() -> void:
	if mode == "path" and state.reroll_path():
		show_path_choices()


func show_weapon_reward() -> void:
	var reward := state.pending_reward
	if reward.is_empty():
		return
	# v0.8.2: item rewards are pick 1 of N.
	if state.reward_choices.size() > 1:
		var source := String(reward.get("source", ""))
		var titles := {"no_hit_boss": "reward.no_hit_title", "grade_s": "reward.grade_s_title", "cursed": "reward.cursed_title", "escort": "reward.escort_title"}
		var title: String = titles.get(source, "reward.choose_title")
		var ribbon := "boss" if source == "no_hit_boss" else ("level" if source == "grade_s" else "neutral")
		_show_item_choices("reward", Loc.t(title), Loc.t("reward.choose_info", {"n": state.reward_choices.size()}), state.reward_choices, ribbon, _pick_reward)
		return
	var weapon_name := state.weapon_name(String(reward.type))
	var rarity := state.rarity_name(int(reward.rarity))
	_open("reward", Loc.t("reward.title"), Loc.t("item.rarity_name", {"rarity": rarity, "name": weapon_name}), false, 520, 300)
	_style_screen(rarity_style(int(reward.rarity)))
	_skin_screen("neutral")
	_set_info_icons(UiIcons.bb(UiIcons.WEAPON, 24) + " " + Loc.t("item.rarity_name", {"rarity": rarity, "name": weapon_name}))
	var take := _option(Loc.t("reward.take", {"rarity": rarity.to_upper(), "name": weapon_name.to_upper()}), _take_reward)
	take.name = "TakeRewardButton"
	take.icon = _icon_for(String(reward.type))
	take.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	take.custom_minimum_size.y = 64
	UiSkin.apply_button(take, true)
	UiSkin.add_gem(take, int(reward.rarity))
	if DivineFx.is_divine(int(reward.rarity)):
		DivineFx.decorate_card(take)
		call_deferred("_divine_reveal", take)
	_fit_height()


func _pick_reward(index: int) -> void:
	if not state.choose_reward(index):
		return
	_take_reward(index)


## Pick 1 of N item cards (reward and treasure): card frame, weapon icon, name, rarity and
## rarity gem. on_pick receives the card index.
func _show_item_choices(screen: String, title: String, info: String, items: Array, ribbon: String, on_pick: Callable) -> void:
	_open(screen, title, info, false, 760, 330)
	_style_screen(STYLE_NEUTRAL)
	_skin_screen(ribbon)
	for index in range(items.size()):
		var item: Dictionary = items[index]
		var card := M55UiKit.button("", 220, rarity_style(int(item.rarity)).frame)
		card.name = "ItemChoice_%d" % index
		card.custom_minimum_size.x = 200
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := VBoxContainer.new()
		content.name = "CardContent"
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.anchor_right = 1.0
		content.anchor_bottom = 1.0
		content.offset_left = 10
		content.offset_top = 12
		content.offset_right = -10
		content.offset_bottom = -10
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 6)
		card.add_child(content)
		UiSkin.apply_card(card, "card_neutral", content)
		var icon := _item_icon(String(item.type), 72)
		icon.name = "WeaponIcon"
		content.add_child(icon)
		var heading := M55UiKit.label(state.weapon_name(String(item.type)).to_upper(), 18)
		heading.name = "ItemName"
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(heading)
		var rarity := M55UiKit.label(state.rarity_name(int(item.rarity)), M55UiKit.MIN_TEXT, rarity_style(int(item.rarity)).header_text)
		rarity.name = "ItemRarity"
		rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(rarity)
		UiSkin.add_gem(card, int(item.rarity))
		card.pressed.connect(on_pick.bind(index))
		options.add_child(card)
		if DivineFx.is_divine(int(item.rarity)):
			# v0.8.2b: Divine cards get rays, sparkles and a gold edge; the reveal bursts.
			DivineFx.decorate_card(card)
			call_deferred("_divine_reveal", card)
	_fit_height(280.0)


func _take_reward(_index := 0) -> void:
	_play_pick(_index)
	var taken := int(state.pending_reward.get("rarity", 0))
	var result := state.claim_reward()
	if DivineFx.is_divine(taken) and not bool(result.get("needs_replacement", false)) and not result.is_empty():
		DivineFx.burst(_fx_layer, Vector2(480, 270))
	if bool(result.get("needs_replacement", false)):
		_show_replacement({"source": "reward"})
		return
	player.apply_run_stats()
	advance_flow()


## Closing the replace screen: a shop purchase just returns to the shop; a reward weapon
## asks "Discard this weapon?" first (Yes discards, Back returns to the replace screen).
func _cancel_replacement() -> void:
	var request := _replacement.duplicate()
	match String(request.get("source", "")):
		"shop":
			_replacement.clear()
			show_shop()
		"reward", "treasure":
			_confirm_discard(request)
		_:
			_replacement.clear()
			force_close()


func _confirm_discard(request: Dictionary) -> void:
	_open("confirm_discard", Loc.t("discard.title"), Loc.t("discard.info"), false, 520, 300)
	_replacement = request
	if String(request.get("source", "")) == "reward":
		_skin_screen("neutral")
	_option(Loc.t("discard.yes"), _discard_reward.bind(request)).name = "DiscardYes"
	_option(Loc.t("common.back"), _show_replacement.bind(request)).name = "DiscardBack"


func _discard_reward(request: Dictionary) -> void:
	_replacement.clear()
	if String(request.get("source", "")) == "treasure":
		state.treasure_claimed = true
		state.pending_treasure.clear()
		state.finish_interaction()
	else:
		state.discard_reward()
	advance_flow()


func show_rest() -> void:
	_open("rest", Loc.t("rest.title"), Loc.t("rest.info"), false, 560, 330)
	_style_screen(STYLE_NEUTRAL)
	_skin_screen("rest")
	var heal := _option(Loc.t("rest.heal", {"percent": roundi(GameData.run_config().rest_heal_fraction * 100.0)}), _rest_heal)
	heal.name = "RestHealButton"
	UiIcons.set_button_icon(heal, UiIcons.FLASK)
	var has_upgrade := not state.upgradeable_types().is_empty()
	var upgrade := _option(Loc.t("rest.upgrade") if has_upgrade else Loc.t("rest.no_upgrade", {"gold": GameData.run_config().empty_reward_gold}), _rest_upgrade)
	upgrade.name = "RestUpgradeButton"
	UiIcons.set_button_icon(upgrade, UiIcons.UPGRADE_CARD if has_upgrade else UiIcons.GOLD)
	_fit_height()


## v0.8.5 Boss Rush: between bosses, pick 1 of 3 (heal, upgrade card, weapon).
func show_rush_pick() -> void:
	var total := state.total_rooms()
	_open("rush", Loc.t("rush.title"), Loc.t("rush.info", {"n": state.bosses_killed, "total": total}), false, 560, 380)
	_style_screen(STYLE_NEUTRAL)
	_skin_screen("boss")
	var heal := _option(Loc.t("rest.heal", {"percent": roundi(state.mode.rush_heal_fraction * 100.0)}), _rush_heal)
	heal.name = "RushHealButton"
	UiIcons.set_button_icon(heal, UiIcons.FLASK)
	var has_upgrade := not state.upgradeable_types().is_empty()
	var upgrade := _option(Loc.t("rest.upgrade") if has_upgrade else Loc.t("rest.no_upgrade", {"gold": GameData.run_config().empty_choice_gold}), _rush_upgrade)
	upgrade.name = "RushUpgradeButton"
	UiIcons.set_button_icon(upgrade, UiIcons.UPGRADE_CARD if has_upgrade else UiIcons.GOLD)
	var weapon := _option(Loc.t("rush.weapon"), _rush_weapon)
	weapon.name = "RushWeaponButton"
	UiIcons.set_button_icon(weapon, UiIcons.WEAPON)
	_fit_height()


func _rush_heal() -> void:
	_play_pick(0)
	if state.rush_heal(player):
		advance_flow()


func _rush_upgrade() -> void:
	_play_pick(1)
	if state.rush_upgrade():
		advance_flow()


func _rush_weapon() -> void:
	_play_pick(2)
	if state.rush_weapon():
		advance_flow()


func _rest_heal() -> void:
	_play_pick(0)
	if state.rest_heal(player):
		advance_flow()


func _rest_upgrade() -> void:
	_play_pick(1)
	if state.rest_upgrade():
		advance_flow()


func show_event() -> void:
	var config := GameData.run_config()
	match state.event_id:
		"blood_altar":
			_open("event", Loc.t("event.blood_altar.title"), Loc.t("event.blood_altar.info", {"percent": roundi(config.blood_altar_hp_cost * 100.0)}), false, 600, 330)
			_style_screen(STYLE_NEUTRAL)
			_skin_screen("neutral")
			_option(Loc.t("event.blood_altar.offer"), _resolve_event.bind("offer")).name = "EventAccept"
			_option(Loc.t("event.leave"), _resolve_event.bind("leave")).name = "EventLeave"
			_fit_height()
		"gambler":
			_open("event", Loc.t("event.gambler.title"), Loc.t("event.gambler.info", {"gold": config.gambler_price, "percent": roundi(config.gambler_win_chance * 100.0)}), false, 600, 330)
			_style_screen(STYLE_NEUTRAL)
			_skin_screen("neutral")
			var pay := _option(Loc.t("event.gambler.pay", {"gold": config.gambler_price}), _resolve_event.bind("pay"))
			pay.name = "EventAccept"
			UiIcons.set_button_icon(pay, UiIcons.GOLD)
			pay.disabled = state.gold < config.gambler_price
			_option(Loc.t("event.leave"), _resolve_event.bind("leave")).name = "EventLeave"
			_fit_height()
		"lost_pack":
			_open("event", Loc.t("event.lost_pack.title"), Loc.t("event.lost_pack.info", {"gold": config.lost_pack_gold}), false, 600, 330)
			_style_screen(STYLE_NEUTRAL)
			_skin_screen("neutral")
			var take_weapon := _option(Loc.t("event.lost_pack.take_weapon"), _resolve_event.bind("weapon"))
			take_weapon.name = "EventAccept"
			UiIcons.set_button_icon(take_weapon, UiIcons.WEAPON)
			var take_gold := _option(Loc.t("event.lost_pack.take_gold", {"gold": config.lost_pack_gold}), _resolve_event.bind("gold"))
			take_gold.name = "EventLeave"
			UiIcons.set_button_icon(take_gold, UiIcons.GOLD)
			_fit_height()
		_:
			state.finish_interaction()
			advance_flow()


func _resolve_event(choice: String) -> void:
	var title := title_label.text
	_play_pick(0 if choice in ["offer", "pay", "weapon"] else 1)
	var result := state.resolve_event(choice, player)
	if result.is_empty():
		return
	player.apply_run_stats()
	_open("message", title, String(result.get("message", "")), false, 520, 280)
	_style_screen(STYLE_NEUTRAL)
	_skin_screen("neutral")
	var continue_button := _option(Loc.t("common.continue"), advance_flow)
	continue_button.name = "ContinueButton"
	UiSkin.apply_button(continue_button, true)
	_fit_height()


# --- v0.8 run setup: mode select and stash pick -------------------------------------

func show_mode_select() -> void:
	_open("mode_select", Loc.t("mode.choose_title"), Loc.t("mode.choose_info"), true, 900, HERO_MODAL_HEIGHT)
	if not GameData.mode_ids().has(_selected_mode):
		_selected_mode = "normal"
	for run_mode in GameData.MODES:
		options.add_child(_mode_card(run_mode))
	_update_mode_choice()


func _mode_card(run_mode: RunModeDefinition) -> Button:
	var card := M55UiKit.button("", MODE_CARD_HEIGHT, run_mode.accent)
	card.name = "ModeCard_" + run_mode.id
	card.custom_minimum_size.x = MODE_CARD_MIN_WIDTH
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("mode", run_mode.id)
	var content := _card_content(card)
	var icon := UiIcons.rect(run_mode.icon, 80)
	icon.name = "ModeIcon"
	content.add_child(icon)
	var title := M55UiKit.label(Loc.t(run_mode.display_name).to_upper(), 22, run_mode.accent.lightened(0.2))
	title.name = "ModeName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var detail := M55UiKit.label(Loc.t(run_mode.description), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	detail.name = "ModeDesc"
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(detail)
	_fixed_lines(detail, MODE_DESC_LINES)
	card.pressed.connect(_choose_mode.bind(run_mode.id))
	return card


## Fills a card button with a top-aligned content column (children ignore taps).
func _card_content(card: Button) -> VBoxContainer:
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.anchor_right = 1.0
	content.anchor_bottom = 1.0
	content.offset_left = 10
	content.offset_top = 12
	content.offset_right = -10
	content.offset_bottom = -10
	content.add_theme_constant_override("separation", 6)
	card.add_child(content)
	return content


func _choose_mode(mode_id: String) -> void:
	_selected_mode = mode_id
	_update_mode_choice()


func _update_mode_choice() -> void:
	for child in options.get_children():
		if child is Button and child.has_meta("mode"):
			child.modulate = Color.WHITE if child.get_meta("mode") == _selected_mode else Color(0.62, 0.68, 0.75)
	_start_button.disabled = false
	_start_button.text = Loc.t("hero.start_run") if _skips_stash() else Loc.t("mode.next")


## No stash step when the stash is empty or the mode takes no item (v0.8.5 Boss Rush).
func _skips_stash() -> bool:
	return MetaProgress.stash().is_empty() or GameData.mode(_selected_mode).boss_rush


func show_stash_pick() -> void:
	var items := MetaProgress.stash()
	_open("stash_pick", Loc.t("stash.pick_title"), Loc.t("stash.pick_info"), true, 900, HERO_MODAL_HEIGHT)
	if _selected_stash_uid != -1 and MetaProgress.stash_item(_selected_stash_uid).is_empty():
		_selected_stash_uid = -1
	if _selected_stash_uid == -1 and not MetaProgress.stash_item(MetaProgress.bring_next()).is_empty():
		_selected_stash_uid = MetaProgress.bring_next()
	var left := VBoxContainer.new()
	left.name = "StashPickList"
	left.custom_minimum_size.x = 560
	left.add_theme_constant_override("separation", 6)
	options.add_child(left)
	var capacity := M55UiKit.rich_label(Loc.t("stash.capacity", {"icon": UiIcons.bb("stash", 22), "n": items.size(), "max": MetaProgress.stash_capacity()}), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
	capacity.name = "StashCapacity"
	left.add_child(capacity)
	var grid := GridContainer.new()
	grid.name = "StashGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	var none := M55UiKit.button(Loc.t("stash.bring_nothing"), 56, M55UiKit.GOLD if _selected_stash_uid == -1 else Color("556b82"))
	none.name = "StashNone"
	none.custom_minimum_size.x = 180
	none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	none.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
	none.pressed.connect(_choose_stash.bind(-1))
	grid.add_child(none)
	for item in items:
		var uid := int(item.uid)
		var entry := M55UiKit.button(_stash_caption(item), 56, M55UiKit.GOLD if uid == _selected_stash_uid else rarity_style(int(item.rarity)).frame)
		entry.name = "StashItem_%d" % uid
		entry.custom_minimum_size.x = 180
		entry.icon = _icon_for(String(item.type))
		entry.expand_icon = false
		entry.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		entry.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
		entry.pressed.connect(_choose_stash.bind(uid))
		grid.add_child(entry)
	var detail := VBoxContainer.new()
	detail.name = "StashDetail"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 8)
	options.add_child(detail)
	var selected := MetaProgress.stash_item(_selected_stash_uid)
	if selected.is_empty():
		detail.add_child(UiIcons.rect("stash", 64))
		var nothing := M55UiKit.label(Loc.t("stash.nothing_detail"), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		nothing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(nothing)
	else:
		var name_label := M55UiKit.label(_stash_name(selected), 19, rarity_style(int(selected.rarity)).header_text)
		name_label.name = "StashSelectedName"
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(name_label)
		detail.add_child(_item_icon(String(selected.type), 64))
		var note := M55UiKit.label(Loc.t("stash.bring_detail"), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(note)
	_start_button.disabled = false
	_start_button.text = Loc.t("hero.start_run")


func _choose_stash(uid: int) -> void:
	_selected_stash_uid = uid
	show_stash_pick()


func _stash_name(item: Dictionary) -> String:
	return Loc.t("item.rarity_name", {"rarity": state.rarity_name(int(item.rarity)), "name": state.item_name(item)})


func _stash_caption(item: Dictionary) -> String:
	return state.item_name(item).to_upper() + "\n" + state.rarity_name(int(item.rarity))


# --- v0.8 Hardcore extraction ---------------------------------------------------------

## Hardcore victory: keep 1 held weapon (type, rarity, fused id; level resets).
## With a full stash the player then picks a stash item to replace (it is sold), or keeps nothing.
func show_extraction() -> void:
	result_panel.visible = false
	var full := MetaProgress.stash_full()
	var info := Loc.t("extract.full", {"max": MetaProgress.stash_capacity()}) if full else Loc.t("extract.info")
	_open("extract", Loc.t("extract.title"), info, false, 780, 420)
	_style_screen(rarity_style(4))
	var grid := _choice_grid("ExtractGrid")
	for index in range(state.slots.size()):
		var item: Dictionary = state.slots[index]
		var choice := _grid_choice(grid, "Extract_%d" % index, _stash_caption(item), rarity_style(int(item.rarity)).frame, String(item.type))
		choice.pressed.connect(_finish_extraction.bind(index))
	if full:
		_keep_nothing_button()


## Full stash: the stash with each item's sell price. Picking one sells it and keeps the weapon.
func show_extract_replace(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= state.slots.size():
		return
	var kept: Dictionary = state.slots[slot_index]
	_open("extract_replace", Loc.t("extract.replace_title"), Loc.t("extract.replace_info", {"name": _stash_name(kept)}), false, 820, 470)
	_style_screen(rarity_style(int(kept.rarity)))
	var grid := _choice_grid("ReplaceGrid")
	for item in MetaProgress.stash():
		var caption := Loc.t("extract.replace_caption", {"name": state.item_name(item).to_upper(), "rarity": state.rarity_name(int(item.rarity)), "coins": MetaProgress.sell_price(item)})
		var choice := _grid_choice(grid, "Replace_%d" % int(item.uid), caption, rarity_style(int(item.rarity)).frame, String(item.type))
		choice.pressed.connect(_replace_for_extraction.bind(slot_index, int(item.uid)))
	_keep_nothing_button()


func _choice_grid(grid_name: String) -> GridContainer:
	var column := VBoxContainer.new()
	column.name = "ExtractColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	options.add_child(column)
	var grid := GridContainer.new()
	grid.name = grid_name
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	return grid


func _grid_choice(grid: GridContainer, choice_name: String, caption: String, frame: Color, icon_kind: String) -> Button:
	var choice := M55UiKit.button(caption, 92, frame)
	choice.name = choice_name
	choice.custom_minimum_size.x = 236
	choice.icon = _icon_for(icon_kind)
	choice.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice.add_theme_font_size_override("font_size", M55UiKit.MIN_TEXT)
	grid.add_child(choice)
	return choice


func _keep_nothing_button() -> void:
	var skip := M55UiKit.button(Loc.t("extract.keep_nothing"), 46, Color("8a97a5"))
	skip.name = "ExtractSkip"
	skip.pressed.connect(_finish_extraction.bind(-1))
	# Above the grid, so it stays visible when 20 stash items scroll.
	var column := options.get_node("ExtractColumn") as VBoxContainer
	column.add_child(skip)
	column.move_child(skip, 0)


## index -1 keeps nothing. A full stash goes to the replace screen first. Then the results show.
func _finish_extraction(index: int) -> void:
	if not controller.extraction_pending:
		return
	var kept := ""
	if index >= 0 and index < state.slots.size():
		if MetaProgress.stash_full():
			show_extract_replace(index)
			return
		var item: Dictionary = state.slots[index]
		if MetaProgress.stash_add(String(item.type), int(item.rarity), state.is_fused(item)) > 0:
			kept = Loc.t("results.extracted", {"icon": UiIcons.bb("extract"), "name": _stash_name(item)})
			GameAudio.play_sfx("victory")
	_end_extraction(kept)


func _replace_for_extraction(slot_index: int, uid: int) -> void:
	if not controller.extraction_pending or slot_index < 0 or slot_index >= state.slots.size():
		return
	var item: Dictionary = state.slots[slot_index]
	var old := MetaProgress.stash_item(uid)
	var coins := MetaProgress.replace_stash_item(uid, String(item.type), int(item.rarity), state.is_fused(item))
	if coins < 0:
		return
	GameAudio.play_sfx("victory")
	_end_extraction(Loc.t("results.extracted_replaced", {"icon": UiIcons.bb("extract"), "name": _stash_name(item), "old": _stash_name(old), "coin_icon": UiIcons.bb(UiIcons.COIN), "coins": coins}))


func _end_extraction(line: String) -> void:
	controller.extraction_pending = false
	force_close()
	_extracted_text = line
	show_results(true)


# --- v0.8.1 HUD feel ---------------------------------------------------------------------

## Builds the top FX layer, room fade, room number pop, LEVEL UP pop, HP trail and EXP bar.
func _build_feel_parts() -> void:
	_fx_layer = Control.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.anchor_right = 1.0
	_fx_layer.anchor_bottom = 1.0
	add_child(_fx_layer)
	_fade = ColorRect.new()
	_fade.name = "RoomFade"
	_fade.color = Color(0, 0, 0, 0)
	_fade.anchor_right = 1.0
	_fade.anchor_bottom = 1.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	add_child(_fade)
	_room_pop = M55UiKit.label("", 34, Color("ffe3a3"))
	_room_pop.name = "RoomNumberPop"
	_room_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_pop.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_room_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room_pop.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_room_pop.add_theme_constant_override("outline_size", 6)
	_room_pop.visible = false
	add_child(_room_pop)
	_level_pop = Control.new()
	_level_pop.name = "LevelUpPop"
	_level_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_pop.size = LEVEL_POP_SIZE
	_level_pop.visible = false
	add_child(_level_pop)
	var pop_art := _banner_art(BANNER_LEVEL_UP)
	pop_art.name = "LevelPopArt"
	_level_pop.add_child(pop_art)
	var pop_text := _banner_text(19, Color("fff1c2"))
	pop_text.name = "LevelPopText"
	_level_pop.add_child(pop_text)
	# HP: the HP bar keeps the exact value; a trail behind it drains (damage) or shows
	# green (heal) while the front bar catches up.
	var hp := $HPBar as ProgressBar
	_hp_trail = ProgressBar.new()
	_hp_trail.name = "HPTrail"
	_hp_trail.show_percentage = false
	_hp_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_trail.add_theme_stylebox_override("background", M55UiKit.panel_style(Color("526070"), Color("192433")))
	add_child(_hp_trail)
	move_child(_hp_trail, hp.get_index())
	_set_trail_color(Color("f0c9a6"))
	_exp_bar = ProgressBar.new()
	_exp_bar.name = "ExpBar"
	_exp_bar.show_percentage = false
	_exp_bar.max_value = 1.0
	_exp_bar.step = 0.0
	_exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var exp_back := StyleBoxFlat.new()
	exp_back.bg_color = Color("1b2433")
	_exp_bar.add_theme_stylebox_override("background", exp_back)
	var exp_fill := StyleBoxFlat.new()
	exp_fill.bg_color = Color("6fb6ff")
	_exp_bar.add_theme_stylebox_override("fill", exp_fill)
	add_child(_exp_bar)


func _banner_art(texture: Texture2D) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.anchor_right = 1.0
	art.anchor_bottom = 1.0
	return art


func _banner_text(font_size: int, color: Color) -> Label:
	var text := M55UiKit.label("", font_size, color)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.anchor_right = 1.0
	text.anchor_bottom = 1.0
	text.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
	text.add_theme_constant_override("outline_size", 6)
	return text


func _set_trail_color(color: Color) -> void:
	# v0.8.2 HUD skin: tiled trail art (damage) or heal art (green) when available.
	if _trail_role != "":
		var role_name := "hud_hp_heal" if color.g > color.r else "hud_hp_trail"
		if UiSkin.has_role(role_name):
			_hp_trail.add_theme_stylebox_override("fill", UiSkin.style_box(role_name))
			return
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	_hp_trail.add_theme_stylebox_override("fill", fill)


func set_trail_role(role_name: String) -> void:
	_trail_role = role_name
	_set_trail_color(Color("f0c9a6"))


func _on_flask_button() -> void:
	controller._on_flask_pressed()


func refresh_flask() -> void:
	if hud_skin != null:
		hud_skin.refresh_flask()


## Called by the controller on every HP change. The HP bar value is exact at once on damage.
func set_hp(current: float, maximum: float) -> void:
	var hp := $HPBar as ProgressBar
	if _hp_trail == null:
		hp.max_value = maximum
		hp.value = current
		return
	var config := GameData.run_config()
	hp.max_value = maximum
	_hp_trail.max_value = maximum
	if _hp_tween != null:
		_hp_tween.kill()
	var shown := hp.value if _hp_front >= 0.0 else current
	_hp_front = current
	if current < shown - 0.01:
		# Damage: the front drops at once, the trail waits and drains.
		hp.value = current
		_set_trail_color(Color("f0c9a6"))
		_hp_trail.value = maxf(_hp_trail.value, shown)
		_hp_tween = UiAnim.tween(_hp_trail)
		_hp_tween.tween_interval(config.hp_trail_delay)
		_hp_tween.tween_property(_hp_trail, "value", current, config.hp_trail_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	elif current > shown + 0.01:
		# Heal: the gain shows green, then the front fills up.
		_set_trail_color(Color("6fd18b"))
		_hp_trail.value = current
		_hp_tween = UiAnim.tween(hp)
		_hp_tween.tween_property(hp, "value", current, config.hp_trail_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		hp.value = current
		_hp_trail.value = current
	_update_low_hp(current, maximum)


## Gold counts up (or down) to the new value.
func _refresh_gold() -> void:
	if _gold_shown < 0 or controller.run_state in ["select", "idle"]:
		_gold_shown = state.gold
		_gold_target = state.gold
		gold_label.text = Loc.t("hud.gold", {"gold": state.gold})
		return
	if state.gold == _gold_target:
		gold_label.text = Loc.t("hud.gold", {"gold": _gold_shown})
		return
	_gold_target = state.gold
	if _gold_tween != null:
		_gold_tween.kill()
	_gold_tween = UiAnim.count_up(gold_label, _gold_shown, _gold_target, func(value: int) -> void:
		_gold_shown = value
		gold_label.text = Loc.t("hud.gold", {"gold": value}))


## EXP bar fills smoothly; at a level-up it fills, flashes and starts again.
func _refresh_exp_bar() -> void:
	if _exp_bar == null:
		return
	var target := clampf(float(state.exp) / float(maxi(1, state.exp_threshold())), 0.0, 1.0)
	var config := GameData.run_config()
	if _exp_level_shown < 0 or state.level < _exp_level_shown or controller.run_state in ["select", "idle"]:
		_exp_level_shown = state.level
		_exp_bar.value = target
		return
	if state.level == _exp_level_shown and is_equal_approx(_exp_bar.value, target):
		return
	if _exp_tween != null:
		_exp_tween.kill()
	_exp_tween = UiAnim.tween(_exp_bar)
	if state.level > _exp_level_shown:
		_exp_level_shown = state.level
		_exp_tween.tween_property(_exp_bar, "value", 1.0, config.exp_fill_time * 0.5)
		_exp_tween.tween_property(_exp_bar, "modulate", Color(2.2, 2.2, 1.6, 1.0), 0.08)
		_exp_tween.tween_property(_exp_bar, "modulate", Color.WHITE, 0.25)
		_exp_tween.tween_callback(func() -> void: _exp_bar.value = 0.0)
	_exp_tween.tween_property(_exp_bar, "value", target, config.exp_fill_time)


# --- v0.8.2b feedback pass ------------------------------------------------------------

## A reward that fell back to gold, or a twist result: one clear message with CONTINUE.
func show_notice(entry: Dictionary) -> void:
	if entry.is_empty():
		advance_flow()
		return
	var kind := String(entry.get("kind", ""))
	var title := ""
	var line := ""
	var detail := ""
	var gold := int(entry.get("gold", 0))
	match kind:
		"challenge_failed":
			title = Loc.t("notice.challenge_failed.title")
			line = Loc.t("notice.challenge_failed.info", {"gold": gold})
			if String(entry.get("condition", "")) == "no_hit":
				detail = Loc.t("notice.challenge_failed.no_hit")
			elif String(entry.get("condition", "")) == "time":
				detail = Loc.t("notice.challenge_failed.time", {"limit": roundi(GameData.run_config().challenge_time_limit)})
		"empty_cards":
			title = Loc.t("notice.empty_cards.title")
			line = Loc.t("notice.empty_cards.info", {"gold": gold})
		"level_gold":
			title = Loc.t("notice.level_gold.title")
			line = Loc.t("notice.level_gold.info", {"gold": gold})
		"timed":
			title = Loc.t("notice.timed_done.title")
			var mult: float = float(entry.get("mult", 2.0))
			line = Loc.t("notice.timed_done.info", {"mult": str(int(mult)) if is_equal_approx(mult, roundf(mult)) else String.num(mult, 1), "gold": gold}) if bool(entry.get("success", false)) else Loc.t("notice.timed_failed.info")
		_:
			title = Loc.t("reward.title")
			line = Loc.t("common.plus_gold", {"gold": gold})
	_open("notice", title, line, false, 560, 300)
	_style_screen(STYLE_NEUTRAL)
	_skin_screen("neutral")
	_set_info_icons(UiIcons.bb(UiIcons.GOLD, 26) + " " + line)
	_info_rich.add_theme_font_size_override("normal_font_size", 20)
	if detail != "":
		var reason := M55UiKit.label(detail, M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		reason.name = "NoticeDetail"
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list().add_child(reason)
	var continue_button := _option(Loc.t("common.continue"), _close_notice)
	continue_button.name = "ContinueButton"
	UiSkin.apply_button(continue_button, true)
	_fit_height()


func _close_notice() -> void:
	_info_rich.remove_theme_font_size_override("normal_font_size")
	_play_pick(0)
	advance_flow()


## Shrine twist: pick 1 of 3 blessings for the next rooms.
func show_shrine() -> void:
	if not state.shrine_pending:
		advance_flow()
		return
	var feedback := GameData.feedback()
	_open("shrine", Loc.t("shrine.title"), Loc.t("shrine.info", {"n": feedback.shrine_rooms}), false, 815, 380)
	_style_screen(STYLE_LEVEL)
	_skin_screen("rest")
	var index := 0
	for blessing_id in FeedbackConfig.BLESSINGS:
		var card := M55UiKit.button("", 230, Color("7fe0a8"))
		card.name = "Blessing_" + blessing_id
		card.custom_minimum_size.x = 205
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := _card_content(card)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		UiSkin.apply_card(card, "card_levelup", content)
		content.add_child(UiIcons.rect(UiIcons.passive_name(blessing_id), 72))
		var heading := M55UiKit.label(Loc.t("blessing.%s.name" % blessing_id, {"n": roundi(feedback.shrine_bonus * 100.0)}), 18, Color("bff5d6"))
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(heading)
		var detail := M55UiKit.label(Loc.t("blessing.%s.desc" % blessing_id), M55UiKit.MIN_TEXT, M55UiKit.MUTED)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(detail)
		card.pressed.connect(_pick_blessing.bind(blessing_id, index))
		options.add_child(card)
		index += 1


func _pick_blessing(blessing_id: String, index: int) -> void:
	_play_pick(index)
	if state.choose_blessing(blessing_id):
		advance_flow()


## Green "+N" next to the HP bar (not over the play area). Follows the Combat numbers setting.
func show_heal_number(amount: float) -> void:
	if not CombatNumbers.enabled or amount < 0.5 or _fx_layer == null or not $HPBar.visible:
		return
	var label := M55UiKit.label(Loc.t("hud.heal_number", {"n": roundi(amount)}), 17, Color("6fe08b"))
	label.name = "HealNumber"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	_fx_layer.add_child(label)
	# Right-aligned just above the HP bar's right end (the HP text row), so it never covers
	# the GOLD plate or the play area.
	var hp := $HPBar as Control
	var slot := _heal_count % 3
	_heal_count += 1
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size = Vector2(90, 24)
	label.position = Vector2(hp.offset_right - 90.0, hp.offset_top - 26.0 - slot * 3.0)
	var time := GameData.feedback().heal_number_time
	var motion := UiAnim.tween(label).set_parallel(true)
	if not UiAnim.reduce_motion:
		motion.tween_property(label, "position:y", -6.0, time).as_relative()
	motion.tween_property(label, "modulate:a", 0.0, time * 0.5).set_delay(time * 0.5)
	motion.chain().tween_callback(label.queue_free)


## Floating text at a world position (twist rewards).
func float_text_at(world_position: Vector2, text: String, color: Color) -> void:
	if _fx_layer == null:
		return
	var screen := get_viewport().get_canvas_transform() * world_position
	UiAnim.float_text(_fx_layer, screen + Vector2(0, -30), text, color)


## Cursed twist: tapping the flask says why nothing happens.
func flash_cursed_flask() -> void:
	if hud_skin == null or _fx_layer == null:
		return
	var at := hud_skin.flask_button.get_global_rect().position + Vector2(-60, -24)
	UiAnim.float_text(_fx_layer, at, Loc.t("hud.flask_cursed"), Color("d7a5ff"))


## Time Trial countdown (seconds left; < 0 hides it) and the active blessing.
func update_twist_hud(time_left: float) -> void:
	if _twist_label == null:
		return
	var playing: bool = controller.run_state in ["spawning", "combat", "cleared"] and mode == "" and $HPBar.visible
	_twist_label.visible = playing and time_left >= 0.0
	if time_left >= 0.0:
		var seconds := ceili(time_left)
		_twist_label.text = Loc.t("hud.time_trial", {"time": "%d:%02d" % [seconds / 60, seconds % 60]})
		_twist_label.add_theme_color_override("font_color", Color("ff8c7a") if time_left <= 10.0 else Color("7cc4ff"))
	var blessing_id := state.active_blessing()
	_blessing_label.visible = playing and blessing_id != ""
	if blessing_id != "":
		_blessing_label.text = Loc.t("hud.blessing", {"name": Loc.t("blessing.%s.name" % blessing_id, {"n": roundi(GameData.feedback().shrine_bonus * 100.0)}), "n": state.blessing_rooms_left()})


## Low-HP red edge: strength from the current HP (none at 50% or more, strongest at 15% or
## less). It never waits for a tween, so a heal clears it at once. Shown with Reduce motion.
func _update_low_hp(current: float, maximum: float) -> void:
	if _low_hp_tint == null:
		return
	var feedback := GameData.feedback()
	var fraction := current / maxf(1.0, maximum)
	var strength := feedback.lowhp_strength(fraction) if current > 0.0 else 0.0
	_low_hp_tint.modulate.a = strength * feedback.lowhp_max_alpha
	_low_hp_tint.visible = strength > 0.0
	(_low_hp_tint.material as ShaderMaterial).set_shader_parameter("edge", feedback.lowhp_edge)


func low_hp_alpha() -> float:
	return _low_hp_tint.modulate.a if _low_hp_tint != null and _low_hp_tint.visible else 0.0


## A Divine card was revealed: gold-white burst on it (once per screen) with the chime.
func _divine_reveal(card: Control) -> void:
	if not is_instance_valid(card) or not card.is_inside_tree() or _fx_layer == null:
		return
	DivineFx.burst(_fx_layer, card.get_global_rect().get_center())


# --- v0.8 hit feedback ----------------------------------------------------------------

## Red edge vignette when the hero is hit. Hidden when combat effects are off.
func flash_vignette() -> void:
	if _vignette == null or not CombatFeel.enabled():
		return
	var config := GameData.run_config()
	if _vignette_tween != null:
		_vignette_tween.kill()
	_vignette.visible = true
	_vignette.modulate.a = config.hit_vignette_alpha
	_vignette_tween = create_tween()
	_vignette_tween.tween_property(_vignette, "modulate:a", 0.0, config.hit_vignette_time)
	_vignette_tween.tween_callback(_vignette.hide)


## Language switched in Settings (from the pause menu): refresh every visible text at once.
func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready() or state == null or _result_menu_button == null:
		return
	_apply_static_texts()
	refresh()
	match mode:
		"settings":
			show_settings()
		"help":
			show_help()
		"pause":
			show_pause_menu()
