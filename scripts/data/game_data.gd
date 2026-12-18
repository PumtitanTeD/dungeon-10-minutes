class_name GameData
extends RefCounted
## Static registry of v0.7/v0.8 data resources. Preloads keep every resource in the export.

## Shown in the menu (main_menu.gd VERSION/ALPHA) and stored with each local result.
const GAME_VERSION := "0.8.5-alpha.3"

const WEAPONS := [
	preload("res://data/weapons/sword.tres"),
	preload("res://data/weapons/bow.tres"),
	preload("res://data/weapons/staff.tres"),
	preload("res://data/weapons/whip.tres"),
]
const UPGRADE_CARDS := [
	preload("res://data/upgrades/sword_2.tres"), preload("res://data/upgrades/sword_3.tres"),
	preload("res://data/upgrades/sword_4.tres"), preload("res://data/upgrades/sword_5.tres"),
	preload("res://data/upgrades/bow_2.tres"), preload("res://data/upgrades/bow_3.tres"),
	preload("res://data/upgrades/bow_4.tres"), preload("res://data/upgrades/bow_5.tres"),
	preload("res://data/upgrades/staff_2.tres"), preload("res://data/upgrades/staff_3.tres"),
	preload("res://data/upgrades/staff_4.tres"), preload("res://data/upgrades/staff_5.tres"),
	preload("res://data/upgrades/whip_2.tres"), preload("res://data/upgrades/whip_3.tres"),
	preload("res://data/upgrades/whip_4.tres"), preload("res://data/upgrades/whip_5.tres"),
]
const RECIPES := [
	preload("res://data/fusions/vinelash_bow.tres"),
	preload("res://data/fusions/runeblade.tres"),
	preload("res://data/fusions/storm_edge.tres"),
	preload("res://data/fusions/chain_blade.tres"),
	preload("res://data/fusions/arcane_barrage.tres"),
	preload("res://data/fusions/thunder_lash.tres"),
]
const HEROES := [
	preload("res://data/heroes/warrior.tres"),
	preload("res://data/heroes/archer.tres"),
	preload("res://data/heroes/vine_warden.tres"),
	preload("res://data/heroes/astral_blinker.tres"),
]


const RUN_CONFIG := preload("res://data/run/run_config.tres")
const ENEMY_TUNING := preload("res://data/enemies/enemy_tuning.tres")
const PROGRESS_CONFIG := preload("res://data/run/progress_config.tres")
## v0.8.2 difficulty (heart clock, spawns, AI, healing, loot, grades).
const DIFFICULTY := preload("res://data/run/difficulty.tres")
## v0.8.2b player feedback pass (low HP, dash, numbers, spawn safety, twists, skulls, Divine).
const FEEDBACK := preload("res://data/run/feedback.tres")
## v0.8.3 boss skills (docs/v082-boss-skills-spec.md).
const BOSS_SKILLS := preload("res://data/bosses/boss_skills.tres")
## v0.8.4 Living Dungeons map tuning (docs/v083-map-spec.md).
const MAP_CONFIG := preload("res://data/map/map_config.tres")
## v0.8 run modes, in mode-select order.
const MODES := [
	preload("res://data/modes/normal.tres"),
	preload("res://data/modes/hardcore.tres"),
	preload("res://data/modes/endless.tres"),
	preload("res://data/modes/boss_rush.tres"),
]
const STORY := preload("res://data/story/story_text.tres")
const ROOM_TYPES := [
	preload("res://data/rooms/combat.tres"),
	preload("res://data/rooms/elite.tres"),
	preload("res://data/rooms/challenge.tres"),
	preload("res://data/rooms/treasure.tres"),
	preload("res://data/rooms/shop.tres"),
	preload("res://data/rooms/rest.tres"),
	preload("res://data/rooms/event.tres"),
	preload("res://data/rooms/mini_boss.tres"),
	preload("res://data/rooms/final_boss.tres"),
]
const META_UPGRADES := [
	preload("res://data/meta/max_hp.tres"),
	preload("res://data/meta/damage.tres"),
	preload("res://data/meta/starting_gold.tres"),
	preload("res://data/meta/path_reroll.tres"),
	preload("res://data/meta/second_wind.tres"),
	preload("res://data/meta/card_regen.tres"),
	preload("res://data/meta/card_gold_rush.tres"),
	preload("res://data/meta/card_armor.tres"),
	preload("res://data/meta/hero_vine_warden.tres"),
	preload("res://data/meta/hero_astral_blinker.tres"),
]
const EVENT_IDS := ["blood_altar", "gambler", "lost_pack"]
const LAYOUTS := [
	preload("res://data/layouts/open.tres"),
	preload("res://data/layouts/cross.tres"),
	preload("res://data/layouts/corners.tres"),
	preload("res://data/layouts/circle.tres"),
	preload("res://data/layouts/l_shape.tres"),
	preload("res://data/layouts/plus.tres"),
	preload("res://data/layouts/pillars.tres"),
	preload("res://data/layouts/pit.tres"),
	preload("res://data/layouts/ring.tres"),
	# v0.8.4: each favours two themes (RoomLayoutDefinition.themes).
	preload("res://data/layouts/bridge.tres"),
	preload("res://data/layouts/gauntlet.tres"),
	preload("res://data/layouts/garden.tres"),
	preload("res://data/layouts/forge_floor.tres"),
	preload("res://data/layouts/ring_pillars.tres"),
	preload("res://data/layouts/split_hall.tres"),
]
## v0.8.4 boss arenas (one per theme, used by Mini and Final boss rooms only).
const ARENAS := [
	preload("res://data/layouts/arena_stone.tres"),
	preload("res://data/layouts/arena_arcane.tres"),
	preload("res://data/layouts/arena_forged.tres"),
	preload("res://data/layouts/arena_root.tres"),
]


static func layout(layout_id: String) -> RoomLayoutDefinition:
	for entry in LAYOUTS:
		if entry.id == layout_id:
			return entry
	for entry in ARENAS:
		if entry.id == layout_id:
			return entry
	return LAYOUTS[0]


## v0.8.4: the boss arena layout id of a theme.
static func arena_id(theme_id: String) -> String:
	return "arena_" + MapKit.short(theme_id)


static func layout_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in LAYOUTS:
		ids.append(entry.id)
	return ids


static func run_config() -> RunConfig:
	return RUN_CONFIG


static func enemy_tuning() -> EnemyTuning:
	return ENEMY_TUNING


static func progress_config() -> ProgressConfig:
	return PROGRESS_CONFIG


static func difficulty() -> DifficultyConfig:
	return DIFFICULTY


static func feedback() -> FeedbackConfig:
	return FEEDBACK


static func boss_skills() -> BossSkillConfig:
	return BOSS_SKILLS


static func map_config() -> MapConfig:
	return MAP_CONFIG.fill_defaults()


## Unknown ids fall back to Normal.
static func mode(mode_id: String) -> RunModeDefinition:
	for entry in MODES:
		if entry.id == mode_id:
			return entry
	return MODES[0]


static func mode_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in MODES:
		ids.append(entry.id)
	return ids


static func room_type(room_id: String) -> RoomTypeDefinition:
	for entry in ROOM_TYPES:
		if entry.id == room_id:
			return entry
	return null


static func story() -> StoryText:
	return STORY


static func meta_upgrade(upgrade_id: String) -> MetaUpgradeDefinition:
	for entry in META_UPGRADES:
		if entry.id == upgrade_id:
			return entry
	return null


static func weapon(weapon_type: String) -> WeaponDefinition:
	for entry in WEAPONS:
		if entry.weapon_type == weapon_type:
			return entry
	return null


static func upgrade_card(weapon_type: String, level: int) -> UpgradeCard:
	for card in UPGRADE_CARDS:
		if card.weapon_type == weapon_type and card.level == level:
			return card
	return null


static func recipe(recipe_id: String) -> FusionRecipe:
	for entry in RECIPES:
		if entry.id == recipe_id:
			return entry
	return null


static func hero(hero_id: String) -> HeroDefinition:
	for entry in HEROES:
		if entry.id == hero_id:
			return entry
	return null


static func hero_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in HEROES:
		ids.append(entry.id)
	return ids
