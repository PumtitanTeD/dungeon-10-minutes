class_name LevelUpFreeze
extends RefCounted
## v0.8.1 level-up freeze rules (no nodes, so tests can drive it directly).
## - A level-up in combat freezes the world for freeze_time (Reduce motion: the shorter time).
## - Several levels at the same moment: one freeze that shows "LEVEL UP x N".
## - No new freeze within `cooldown` game seconds after the last freeze ends; those levels
##   are queued for the badge count instead.

var active := false
## Real seconds left in the current freeze.
var remaining := 0.0
## Game seconds (unfrozen, unpaused) left before another freeze may start.
var cooldown_left := 0.0
## Levels shown by the current or last freeze.
var shown_levels := 0
## Levels that came during the cooldown (shown by the badge, not by a freeze).
var queued_levels := 0
var freezes := 0


func freeze_time(reduce_motion: bool) -> float:
	var config := GameData.run_config()
	return config.levelup_freeze_time_reduced if reduce_motion else config.levelup_freeze_time


## Returns true when this level-up starts a freeze.
func request(levels: int, reduce_motion := false) -> bool:
	if levels <= 0:
		return false
	if active:
		shown_levels += levels
		return false
	if cooldown_left > 0.0:
		queued_levels += levels
		return false
	active = true
	remaining = freeze_time(reduce_motion)
	shown_levels = levels
	freezes += 1
	return true


## Real time while frozen. Returns true on the step the freeze ends.
func tick_freeze(delta: float) -> bool:
	if not active:
		return false
	remaining -= delta
	if remaining > 0.0:
		return false
	end_freeze()
	return true


func end_freeze() -> void:
	if not active:
		return
	active = false
	remaining = 0.0
	cooldown_left = GameData.run_config().levelup_freeze_cooldown


## Game time while the world runs (not frozen or paused).
func tick_game(delta: float) -> void:
	if active:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if cooldown_left <= 0.0:
		queued_levels = 0


func reset() -> void:
	active = false
	remaining = 0.0
	cooldown_left = 0.0
	shown_levels = 0
	queued_levels = 0
