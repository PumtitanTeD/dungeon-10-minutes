class_name StoryText
extends Resource
## All story text (intro, hero lines, boss intros, results, UPGRADES subtitle).
## Values are translation keys in localization/strings.csv, so text is edited there.

## Intro panel art, 1920x1080. A missing file shows a dark placeholder panel.
@export var intro_art: Array[String] = []
## One text key per intro panel.
@export var intro_panels: Array[String] = []
## Optional small italic line above a panel's text, keyed by panel index ("3" = panel 4).
@export var intro_place_lines := {}
## Panels whose text is a letter (warmer colour).
@export var intro_letter_panels: Array[int] = []
## Hero id -> story line key, and extra line while the hero is locked.
@export var hero_lines := {}
@export var hero_locked_lines := {}
## Boss id -> name key and intro line key.
@export var boss_names := {}
@export var boss_lines := {}
@export var victory_line := ""
@export var defeat_line := ""
@export var upgrades_subtitle := ""
## Seconds the boss intro stays on screen.
@export var boss_intro_time := 2.5


func boss_name(boss_id: String) -> String:
	return String(boss_names.get(boss_id, ""))


func boss_line(boss_id: String) -> String:
	return String(boss_lines.get(boss_id, ""))
