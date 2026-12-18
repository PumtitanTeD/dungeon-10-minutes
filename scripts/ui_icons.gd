class_name UiIcons
extends RefCounted
## Batch 4 UI icons (64x64 in assets/ui/icons), shown scaled with nearest filtering.
## Rooms, passives and meta items map by their data id; room rewards come from
## RoomTypeDefinition.reward_icon.

const DIR := "res://assets/ui/icons/"
const GOLD := "reward_gold"
const COIN := "coin"
const WEAPON := "reward_weapon"
const UPGRADE_CARD := "reward_upgrade_card"
const HEAL := "reward_heal"
const SKULL := "skull"
const LOCK := "lock"
const FUSION := "fusion"
const MYSTERY_ROOM := "room_mystery"
## v0.8.5 Batch 14 card icons (96x96): passives, weapon upgrade cards, charm and flask.
## Looked up here first; the old Batch 4/6 icons stay as the fallback.
const CARD_DIR := "res://assets/ui/skin/cards/"
const CHARM := "charm"
const FLASK := "flask"
## Batch 14 names without a file of the same name in DIR fall back to these old icons.
const FALLBACK := {"charm": "reward_gold", "flask": "reward_heal"}
## Passive ids whose icon file uses a shorter name.
const PASSIVE_FILES := {"critical_chance": "critical"}

static var _cache: Dictionary = {}
## Tests point this at a missing folder to check the fallback (call clear_cache() after).
static var card_dir := CARD_DIR


static func clear_cache() -> void:
	_cache.clear()


## The file shown for `icon_name`: the Batch 14 card icon if there is one, else the old icon.
static func path(icon_name: String) -> String:
	var card_path := card_dir + icon_name + ".png"
	if ResourceLoader.exists(card_path):
		return card_path
	return DIR + String(FALLBACK.get(icon_name, icon_name)) + ".png"


static func texture(icon_name: String) -> Texture2D:
	if not _cache.has(icon_name):
		var file := path(icon_name)
		_cache[icon_name] = load(file) as Texture2D if ResourceLoader.exists(file) else null
		if _cache[icon_name] == null:
			push_error("Missing UI icon: " + file)
	return _cache[icon_name]


## Icon name of a weapon upgrade card ("card_bow_3").
static func card_name(weapon_type: String, level: int) -> String:
	return "card_%s_%d" % [weapon_type, level]


## The Batch 14 icon of a weapon upgrade card, or null (the caller then shows the weapon icon).
static func card_texture(weapon_type: String, level: int) -> Texture2D:
	var file := card_dir + card_name(weapon_type, level) + ".png"
	return load(file) as Texture2D if ResourceLoader.exists(file) else null


static func room_name(room_type_id: String) -> String:
	return "room_" + room_type_id


static func passive_name(passive_id: String) -> String:
	return "passive_" + String(PASSIVE_FILES.get(passive_id, passive_id))


static func meta_name(upgrade: MetaUpgradeDefinition) -> String:
	match upgrade.kind:
		"card":
			return "meta_unlock_card"
		"hero":
			return "meta_hero_unlock"
	return "meta_" + upgrade.id


## Square icon control at `pixels` size.
static func rect(icon_name: String, pixels := 32) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "Icon_" + icon_name
	icon.texture = texture(icon_name)
	icon.custom_minimum_size = Vector2(pixels, pixels)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


## Inline BBCode image for RichTextLabel text.
static func bb(icon_name: String, pixels := 20) -> String:
	return "[img=%dx%d]%s[/img]" % [pixels, pixels, path(icon_name)]


## Puts an icon on a button at `pixels` wide, nearest filtered.
static func set_button_icon(button: Button, icon_name: String, pixels := 28) -> void:
	button.icon = texture(icon_name)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", pixels)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
