class_name HeroDefinition
extends Resource
## A selectable hero. Coin cost is used by the meta shop unlock.

@export var id := "warrior"
@export var display_name := "Warrior"
@export var role_label := "MELEE"
@export_enum("sword", "bow", "staff", "whip") var starting_weapon := "sword"
## damage_taken (fraction removed), weapon_range (fraction added), regen (fraction of max HP per tick),
## astral_charge (v0.8.2c: after a blink the next attack deals +trait_value, e.g. 0.3 = +30%)
@export var trait_id := "damage_taken"
@export var trait_value := 0.1
@export var trait_interval := 3.0
@export var trait_text := ""
@export var coin_cost := 0
@export var locked_by_default := false
## Production sprite actor used until dedicated art exists at art_path.
@export var sprite_actor := "warrior"
@export_file("*.tres") var art_path := ""
@export var placeholder_tint := Color.WHITE
@export var accent := Color("d76b70")

@export_group("Per-hero stats (v0.8.2c)")
## Base max HP. 0 = the shared hero.base.hp (RunConfig.hero_max_hp).
@export var max_hp := 0.0

@export_group("Colour skin (v0.8.5)")
## Second colour palette, unlocked at hero level ProgressConfig.hero_skin_level (earned in play,
## never sold). Code only, no new art: the hero shader turns the hue of the saturated parts
## (cloth, metal trims, magic) by skin_hue turns (0..1) and scales their saturation; skin tones
## and greys stay as painted.
@export var skin_hue := 0.0
@export var skin_saturation := 1.0

@export_group("Blink dash (v0.8.2c Astral Blinker)")
## "dash" = the normal dash. "blink" = teleport (vanish, gone, appear); see player.gd.
@export_enum("dash", "blink") var dash_style := "dash"
@export var blink_vanish_time := 0.10
@export var blink_gone_time := 0.06
@export var blink_appear_time := 0.12
## Extra invulnerable time after the blink ends (s).
@export var blink_iframe_tail := 0.10
## Astral Charge: an unused charge expires after this (s).
@export var charge_time := 3.0
## Charged look: crystal glow strength (0..1) and the charged hit's impact size (x).
@export var charge_glow := 0.6
@export var charge_impact_scale := 1.35
## Staff art: "" = the shared staff blast. "star_bolt" = a star_bolt flies to the blast point
## at bolt_speed (px/s) and the blast lands on arrival.
@export var staff_art := ""
@export var bolt_speed := 900.0


func uses_dedicated_art() -> bool:
	return art_path != "" and ResourceLoader.exists(art_path)


func visual_actor() -> String:
	return id if uses_dedicated_art() else sprite_actor


func visual_tint() -> Color:
	return Color.WHITE if uses_dedicated_art() else placeholder_tint


func base_hp(shared_hp: float) -> float:
	return max_hp if max_hp > 0.0 else shared_hp


func uses_blink() -> bool:
	return dash_style == "blink"
