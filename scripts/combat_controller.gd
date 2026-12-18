extends Node2D

## v0.8.2 enemy archetypes (scripts/melee_enemy.gd).
const ARCHETYPES := ["kiter", "flanker", "shield", "trapper"]
const PLAYER_SPAWN := Vector2(130.0, 270.0)
const LEGACY_PLAYER_SPAWN := Vector2(480.0, 270.0)
const SAFE_SPAWN_POINTS := {
	"open": [Vector2(330, 145), Vector2(560, 145), Vector2(720, 270), Vector2(560, 400), Vector2(330, 400)],
	"cross": [Vector2(285, 145), Vector2(510, 150), Vector2(740, 170), Vector2(690, 395), Vector2(410, 395)],
	"corners": [Vector2(340, 125), Vector2(620, 130), Vector2(755, 285), Vector2(620, 415), Vector2(350, 410)],
}
const LEGACY_SPAWN_POINTS := [Vector2(210, 150), Vector2(750, 150), Vector2(750, 400)]

@export var enemy_scene: PackedScene
@export var boss_scene: PackedScene
@export var auto_spawn := true
@export var dungeon_enabled := true
@export var default_seed := 0
@export var character_select_enabled := true

var dungeon: Array[Dictionary] = []
var current_room_index := -1
var run_seed := 0
var elapsed_time := 0.0
var kills := 0
var run_state := "idle"
var _living_enemies := 0
var _scheduled_enemies := 0
var _spawned_enemies := 0
var _spawn_timer := 0.0
var _reset_generation := 0
var _transitioning := false
var _transition_token := 0
var _suspended_for_focus := false
var _previous_seed := -1
var _rewarded_enemy_ids: Dictionary = {}
var selected_character := "warrior"
## v0.7 Phase 3 room flow.
var challenge_condition := ""
var last_room_result: Dictionary = {}
var _room_completed := false
var _room_elapsed := 0.0
var _challenge_failed := false
var _run_banked := false
## v0.8: chosen run mode, stash item to bring (uid, used once), and run-end state for the UI.
var selected_mode := "normal"
var _pending_stash_uid := -1
## Hardcore victory: the player picks 1 held weapon for the stash before the results.
var extraction_pending := false
## The banked run beat the mode's local record.
var new_record := false
## v0.8.5 hero XP banked by the last run: {"hero", "xp", "level_before", "level_after"}.
var hero_xp_result: Dictionary = {}
## Test helper only: the debug clear can skip the ROOM CLEAR banner wait.
var _debug_skip_clear_banner := false
## v0.8.1 level-up freeze (world stops; see LevelUpFreeze) and room-clear focus point.
var level_freeze := LevelUpFreeze.new()
var _freeze_token := 0
var _last_kill_position := Vector2.ZERO
## Test helper only: debug_enter_exit changes rooms without the fade.
var _skip_room_fade := false
var _results_token := 0
## v0.8.4 boss arena entry sequence (torches lighting) and the boss banner it holds back.
var _arena_intro_running := false
var _pending_boss_banner := ""

@onready var player: CharacterBody2D = $Player
@onready var progression: M3RunState = $Progression
@onready var m3_interface: M3Interface = $UI/Overlay
@onready var arena: Node2D = $Arena
@onready var exit_portal: ExitPortal = $ExitPortal
@onready var hp_bar: ProgressBar = $UI/Overlay/HPBar
@onready var hp_label: Label = $UI/Overlay/HPLabel
@onready var enemy_label: Label = $UI/Overlay/EnemyLabel
## The "Enemies: N  Pending: M" counter is a debug readout: shown in debug builds only.
## Challenge, room-clear, victory and defeat text show in every build.
var show_debug_hud := OS.is_debug_build()
## v0.8.2: shared enemy brain (flow field, attack tokens, separation, traps).
var director: EnemyDirector
## v0.8.2 per-room plan of archetypes ("" = theme melee enemy), one entry per scheduled enemy.
var _archetype_plan: Array = []
var _flankers_spawned := 0
## v0.8.2 room grade inputs: hits taken and HP lost (fraction of max HP) in this room.
var room_hits := 0
var room_hp_lost := 0.0
## The last room's grade entry (M3RunState.record_grade), shown by the stamp after ROOM CLEAR.
var last_grade: Dictionary = {}
## v0.8.2b damage numbers (world layer above the darkness).
var combat_numbers: CombatNumbers
## v0.8.2b spawn safety: enemies appear after a ground marker (spawn.marker_time). Tests that
## need enemies at once can turn this off.
var spawn_markers := true
## v0.8.2b Room Twists in play: the scheduled index of the Bounty enemy (-1 none), the Gold
## Goblin, the darkness mask.
var bounty_index := -1
var goblin: TreasureGoblin
var darkness: DarknessOverlay
## Spawn positions used this run (tests check the safe radius).
var spawn_log: Array[Dictionary] = []
var log_spawns := false
@onready var room_label: Label = $UI/Overlay/RoomLabel
@onready var timer_label: Label = $UI/Overlay/TimerLabel
@onready var kills_label: Label = $UI/Overlay/KillsLabel
@onready var result_panel: Control = $UI/Overlay/DeathPanel
@onready var result_title: Label = $UI/Overlay/DeathPanel/VBox/Title
@onready var result_hint: Label = $UI/Overlay/DeathPanel/VBox/Hint
@onready var retry_button: Button = $UI/Overlay/DeathPanel/VBox/RetryButton
@onready var dash_button: Button = $UI/Overlay/DashButton
@onready var camera: Camera2D = $ViewportCamera


func _ready() -> void:
	Tuning.ensure_loaded()
	# v0.8.5b: the world is Y-sorted (actors by origin, tall map sprites by their footprint, see
	# Arena.SORT_LEAD). Everything else added to the world (effects, telegraphs, markers,
	# pickups) is raised above the actors, as it was when tree order decided.
	y_sort_enabled = true
	child_entered_tree.connect(_on_world_child)
	RunWarmup.start()
	RunWarmup.warm_draw.call_deferred(self)
	RunWarmup.prefill.call_deferred(enemy_scene, boss_scene)
	director = EnemyDirector.new()
	director.name = "EnemyDirector"
	add_child(director)
	combat_numbers = CombatNumbers.new()
	combat_numbers.name = "CombatNumbers"
	add_child(combat_numbers)
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)
	player.revived.connect(_on_player_revived)
	player.health.damaged.connect(_on_player_damaged)
	player.health.healed.connect(_on_player_healed)
	retry_button.pressed.connect(reset_combat)
	dash_button.button_down.connect(_on_dash_pressed)
	exit_portal.player_entered.connect(_on_exit_entered)
	m3_interface.configure(progression, player, self)
	_on_player_health_changed(player.health.current_health, player.health.max_health)
	result_panel.visible = false
	if auto_spawn:
		if dungeon_enabled:
			if character_select_enabled:
				run_state = "select"
				player.visible = false
				player.gameplay_enabled = false
				player.basic_sword.enabled = false
				m3_interface.show_character_select()
			else:
				start_new_run(default_seed)
		else:
			spawn_wave()


## Starts a run. mode_id: normal / hardcore / endless. stash_uid: stash item to bring (-1 none);
## it leaves the stash when the run starts.
func _on_world_child(node: Node) -> void:
	if node is CanvasItem and not (node is CharacterBody2D) and node.get_parent() == self:
		_raise_world_child.call_deferred(node)


## Untyped on purpose: the child can be freed before the deferred call runs.
func _raise_world_child(node) -> void:
	if is_instance_valid(node) and node is CanvasItem and node.get_parent() == self and (node as CanvasItem).z_index == 0:
		(node as CanvasItem).z_index = 1


func _exit_tree() -> void:
	# Pooled enemies, bolts and effects wait outside the tree: free them with the run scene.
	NodePool.clear_all()


## v0.8.2: a dead enemy goes back to the pool instead of being freed (NodePool).
func recycle_enemy(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.has_signal("defeated") and enemy.defeated.is_connected(_on_enemy_defeated):
		enemy.defeated.disconnect(_on_enemy_defeated)
	_rewarded_enemy_ids.erase(enemy.get_instance_id())
	# v0.8.3: a summoned Sporeling goes back to the pool as an ordinary enemy.
	if enemy.is_in_group("boss_summons"):
		enemy.remove_from_group("boss_summons")
	if director != null:
		director.release_token(enemy)
	enemy.prepare_reuse()
	NodePool.give("enemy", enemy)


func _on_flask_pressed() -> void:
	if not dungeon_enabled or run_state not in ["spawning", "combat", "cleared"] or is_frozen() or get_tree().paused:
		return
	if progression.flasks_blocked:
		m3_interface.flash_cursed_flask()
		return
	if progression.drink_flask(player):
		FusionVFX.spawn_heal(player)
	m3_interface.refresh_flask()


func select_character(kind: String, mode_id := "normal", stash_uid := -1) -> bool:
	if run_state != "select" or GameData.hero(kind) == null or not MetaProgress.is_hero_unlocked(kind):
		return false
	selected_character = kind
	selected_mode = GameData.mode(mode_id).id
	# v0.8.5: Boss Rush takes no stash item.
	_pending_stash_uid = -1 if GameData.mode(mode_id).boss_rush else stash_uid
	if not player.configure_character(kind):
		return false
	m3_interface.force_close()
	start_new_run(default_seed if current_room_index < 0 else -1)
	return true


func return_to_main_menu() -> void:
	if run_state != "select":
		return
	_stop_moments()
	_transition_token += 1
	_reset_touch_controls()
	m3_interface.force_close()
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")


func quit_run_to_menu() -> void:
	if run_state not in ["spawning", "combat", "cleared", "victory", "defeat"]:
		return
	if dungeon_enabled and run_state in ["spawning", "combat", "cleared"]:
		_bank_run(false)
	_stop_moments()
	_transition_token += 1
	_reset_touch_controls()
	m3_interface.force_close()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")


func _process(delta: float) -> void:
	# Runs only while the world runs (not frozen, not paused): the freeze cooldown is game time.
	level_freeze.tick_game(delta)
	if dungeon_enabled and run_state in ["spawning", "combat", "cleared"]:
		elapsed_time += delta
		if run_state in ["spawning", "combat"]:
			_room_elapsed += delta
		_update_run_hud()
	if run_state == "spawning" and auto_spawn:
		_process_spawning(delta)


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_suspended_for_focus = true
		_reset_touch_controls()
		get_tree().paused = true
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and _suspended_for_focus:
		_suspended_for_focus = false
		update_pause()
	elif what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh_language()
	elif what == NOTIFICATION_EXIT_TREE:
		# Never leave slow motion behind (scene change, quit).
		Engine.time_scale = 1.0


## The tree is paused while a modal is open, the app is in the background, or a level-up
## freeze is running.
func update_pause() -> void:
	get_tree().paused = _suspended_for_focus or m3_interface.panel.visible or level_freeze.active


func is_frozen() -> bool:
	return level_freeze.active


## v0.8.1: a level-up during combat freezes the world (enemies, projectiles, spawns, timers
## and the run clock) with the LEVEL UP moment. Picks still wait for the room clear.
## v0.8.2b: only the world stops; the hero can move and aim, weapons are silent and the hero
## takes no damage until the freeze ends.
## Called from the kill reward (kills are the only EXP source in combat).
func _on_leveled_up(count: int) -> void:
	if not dungeon_enabled or run_state not in ["spawning", "combat"]:
		return
	if not level_freeze.request(count, UiAnim.reduce_motion):
		m3_interface.refresh()
		return
	_freeze_token += 1
	player.set_freeze_mode(true)
	update_pause()
	GameAudio.play_sfx("level_up")
	m3_interface.play_level_up(level_freeze.shown_levels, level_freeze.remaining)
	UiAnim.timer(self, level_freeze.remaining).timeout.connect(_end_level_freeze.bind(_freeze_token))


func _end_level_freeze(token: int) -> void:
	if token != _freeze_token or not level_freeze.active:
		return
	level_freeze.end_freeze()
	player.set_freeze_mode(false)
	update_pause()
	m3_interface.end_level_up()


## Ends a freeze, slow motion and pending results (new run, menu, quit).
func _stop_moments() -> void:
	_freeze_token += 1
	_results_token += 1
	level_freeze.reset()
	Engine.time_scale = 1.0
	if is_node_ready():
		player.set_freeze_mode(false)
		m3_interface.stop_moments()


func _unhandled_input(_event: InputEvent) -> void:
	if Input.is_action_just_pressed("retry"):
		reset_combat()
		get_viewport().set_input_as_handled()


func start_new_run(seed_override := -1) -> void:
	_stop_moments()
	_transition_token += 1
	m3_interface.force_close()
	clear_enemies()
	clear_effects()
	_reset_touch_controls()
	var generated_seed := int(Time.get_unix_time_from_system() * 1000.0) & 0x7fffffff
	if generated_seed == _previous_seed:
		generated_seed += 1
	run_seed = seed_override if seed_override >= 0 else generated_seed
	_previous_seed = run_seed
	_rewarded_enemy_ids.clear()
	var hero := GameData.hero(selected_character)
	if hero == null:
		hero = GameData.hero("warrior")
	progression.mode = GameData.mode(selected_mode)
	progression.reset_run(run_seed, hero.starting_weapon)
	player.configure_run_state(progression)
	progression.apply_hero(hero)
	MetaProgress.ensure_loaded()
	progression.apply_meta(MetaProgress.snapshot().meta_levels, MetaProgress.unlocked_cards())
	# v0.8.5 per-hero level bonus and the earned colour skin.
	progression.apply_hero_level(MetaProgress.hero_level(hero.id))
	player.apply_hero_skin(MetaProgress.hero_skin_on(hero.id))
	if progression.mode.boss_rush:
		_pending_stash_uid = -1
	if _pending_stash_uid >= 0:
		# The brought item is used up: it leaves the stash now.
		progression.add_stash_weapon(MetaProgress.take_stash_item(_pending_stash_uid))
		_pending_stash_uid = -1
	_run_banked = false
	extraction_pending = false
	new_record = false
	hero_xp_result = {}
	dungeon = _generator().generate(run_seed)
	current_room_index = 0
	elapsed_time = 0.0
	kills = 0
	_transitioning = false
	result_panel.visible = false
	player.reset_player(PLAYER_SPAWN)
	player.apply_run_stats()
	_enter_first_room()


## v0.8.3b: enters room 1 at once when its frames are in memory; otherwise holds a black screen
## (loading indicator after 0.5 s) until the background load has what the room needs.
func _enter_first_room() -> void:
	var needs := _room_needs(current_room_index)
	if RunWarmup.is_ready(needs) or not RunWarmup.wait_enabled or _skip_room_fade:
		RunWarmup.finish_now(needs)
		_enter_current_room()
		return
	_transitioning = true
	run_state = "transition"
	_transition_token += 1
	m3_interface.hold_loading(RunWarmup.is_ready.bind(needs), _finish_room_transition.bind(_transition_token))


func _room_needs(index: int) -> Dictionary:
	var room: Dictionary = dungeon[index] if index >= 0 and index < dungeon.size() else {}
	return RunWarmup.needs_for_room(room, player.pixel_animator.actor_id)


func _enter_current_room() -> void:
	clear_enemies()
	clear_pickups()
	clear_effects()
	_reset_touch_controls()
	exit_portal.set_unlocked(false)
	var room := get_current_room()
	# v0.8.4: the decoration pass uses the room type and a seed fixed per run and room.
	arena.apply_room(String(room.get("template", "open")), String(room.get("theme", "stone_ruins")), int(room.get("visual_variant", 0)), String(room.get("type", "")), room_seed(current_room_index))
	# Phase B: spawn, exit and enemy spawns come from the room layout grid.
	player.prepare_for_room(arena.player_spawn())
	exit_portal.position = arena.exit_position()
	exit_portal.set_theme(String(room.get("theme", "stone_ruins")))
	progression.set_room_number(current_room_index + 1)
	if combat_numbers != null:
		combat_numbers.clear()
	_scheduled_enemies = int(room.get("enemy_count", 1))
	_archetype_plan = plan_archetypes(room, current_room_index + 1, run_seed)
	_flankers_spawned = 0
	room_hits = 0
	room_hp_lost = 0.0
	last_grade = {}
	if director != null:
		director.reset()
	_spawned_enemies = 0
	_spawn_timer = 0.0
	_room_completed = false
	_room_elapsed = 0.0
	_challenge_failed = false
	challenge_condition = ""
	last_room_result = {}
	if String(room.get("type", "")) == DungeonGenerator.ROOM_CHALLENGE:
		challenge_condition = "no_hit" if progression.roll_chance(0.5) else "time"
	run_state = "spawning"
	_start_twist(room)
	_update_run_hud()
	_update_enemy_label()
	m3_interface.refresh()
	_start_arena_intro()
	var definition := GameData.room_type(String(room.get("type", "")))
	if definition != null and not definition.fights:
		# Shop / Rest / Event: no fight, the room is clear on entry.
		_complete_current_room()


## v0.8.4 decoration seed of a room (fixed per run seed and room index).
func room_seed(index: int) -> int:
	var value := hash([run_seed, index, "map"])
	return value if value != 0 else 1


## v0.8.4 boss arena entry: a short camera zoom-out pulse, the torches light one after another,
## then the boss banner shows (held in _pending_boss_banner until the torches are lit).
func _start_arena_intro() -> void:
	_arena_intro_running = false
	_pending_boss_banner = ""
	if not arena.template_id.begins_with("arena_"):
		return
	var map := GameData.map_config()
	_arena_intro_running = true
	if camera != null and not UiAnim.reduce_motion and map.value("arena_zoom_time") > 0.0:
		# Start slightly zoomed in and ease out to 1.0 (a zoom-out with no empty screen edge).
		camera.zoom = Vector2.ONE / maxf(map.value("arena_zoom"), 0.1)
		var tween := camera.create_tween()
		tween.tween_property(camera, "zoom", Vector2.ONE, map.value("arena_zoom_time")).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var torches := arena.map_runtime.get_node_or_null("Torches") as MapTorches
	if torches == null:
		_finish_arena_intro()
		return
	torches.all_lit.connect(_finish_arena_intro, CONNECT_ONE_SHOT)
	torches.light_up(0.0 if UiAnim.reduce_motion else map.value("arena_torch_step"))


func _finish_arena_intro() -> void:
	_arena_intro_running = false
	if _pending_boss_banner != "":
		m3_interface.show_boss_intro(_pending_boss_banner)
		_pending_boss_banner = ""


func _generator() -> DungeonGenerator:
	return DungeonGenerator.new(progression.mode)


## Run time the Heart Clock sees: the run time, or 0 when the mode has the clock off
## (v0.8.5 Boss Rush, mode.<id>.heart_clock).
func clock_time() -> float:
	return elapsed_time if progression.mode.heart_clock != 0 else 0.0


func is_endless() -> bool:
	return progression.mode.endless


func get_current_room() -> Dictionary:
	if current_room_index < 0 or current_room_index >= dungeon.size():
		return {}
	return dungeon[current_room_index]


func _process_spawning(delta: float) -> void:
	var room := get_current_room()
	var max_active := int(room.get("max_active", 1))
	if _spawned_enemies < _scheduled_enemies and _living_enemies < max_active:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_room_enemy(room, spawn_markers)
			# v0.8.2 Heart Clock: spawns speed up per stage (not in boss rooms).
			_spawn_timer = float(room.get("spawn_interval", 0.5)) / GameData.difficulty().clock_spawn_mult(clock_time())
	if _spawned_enemies >= _scheduled_enemies:
		run_state = "combat"
		_check_room_clear()


## Schedules one room enemy. with_marker: it appears after the ground marker (v0.8.2b);
## otherwise at once (tests, review tools). It is counted as spawned and alive right away, so
## the room cannot clear while a marker is up.
func _spawn_room_enemy(room: Dictionary, with_marker := false) -> void:
	var room_type := String(room.get("type", DungeonGenerator.ROOM_COMBAT))
	var is_boss := room_type in DungeonGenerator.BOSS_ROOM_TYPES
	var scene_to_spawn := boss_scene if is_boss else enemy_scene
	if scene_to_spawn == null:
		return
	var enemy: Node = null if is_boss else NodePool.take("enemy")
	if enemy == null:
		enemy = scene_to_spawn.instantiate()
	var theme_id := String(room.get("theme", "stone_ruins"))
	var difficulty := GameData.difficulty()
	if is_boss:
		enemy.boss_kind = "final" if room_type == DungeonGenerator.ROOM_FINAL_BOSS else "mini"
		enemy.theme_id = theme_id
		enemy.hp_mult = enemy_hp_mult(room, true) * difficulty.clock_hp_mult(clock_time())
		enemy.damage_mult = enemy_damage_mult(room, true) * difficulty.clock_damage_mult(clock_time())
		enemy.set_meta("boss_intro", RoomTheme.boss(theme_id, room_type == DungeonGenerator.ROOM_FINAL_BOSS))
		# v0.8.3 boss skills: Hardcore wind-ups and Ultimate repeat, Endless tier scaling.
		enemy.mode_id = selected_mode
		enemy.tier = int(room.get("tier", 0)) if is_endless() else 0
	else:
		enemy.visual_type = RoomTheme.normal_enemy(theme_id, current_room_index + _spawned_enemies + int(room.get("spawn_offset", 0)))
		enemy.hp_mult = enemy_hp_mult(room, false) * difficulty.clock_hp_mult(clock_time())
		enemy.damage_mult = enemy_damage_mult(room, false) * difficulty.clock_damage_mult(clock_time())
		enemy.archetype = String(_archetype_plan[_spawned_enemies]) if _spawned_enemies < _archetype_plan.size() else ""
		if enemy.archetype == "flanker":
			enemy.flank_side = 1.0 if _flankers_spawned % 2 == 0 else -1.0
			_flankers_spawned += 1
		var escort := bool(room.get("escort", false)) and _spawned_enemies == _scheduled_enemies - 1
		if bool(room.get("elite", false)) or escort:
			var config := GameData.run_config()
			enemy.elite = true
			enemy.elite_hp_mult = config.elite_hp_mult
			enemy.elite_damage_mult = config.elite_damage_mult
			enemy.elite_tint = config.elite_tint
		if String(room.get("twist", "")) == "swarm":
			enemy.hp_mult *= GameData.feedback().swarm_hp_mult
		enemy.bounty = _spawned_enemies == bounty_index
	var offset := int(room.get("spawn_offset", 0))
	enemy.position = safe_spawn_point(_spawned_enemies + offset)
	_spawned_enemies += 1
	_living_enemies += 1
	if log_spawns:
		spawn_log.append({"position": enemy.position, "player": player.global_position, "room": current_room_index})
	var marker_time := GameData.feedback().spawn_marker_time
	if with_marker and marker_time > 0.0:
		_show_spawn_marker(enemy, marker_time)
	else:
		_appear_enemy(enemy)
	_update_enemy_label()


## The enemy enters the room (after its marker).
func _appear_enemy(enemy: Node2D) -> void:
	add_child(enemy)
	# v0.8.5b: the spawn point is where the feet go (the collider is on the feet).
	enemy.position = ActorFeet.place(enemy, enemy.position)
	enemy.defeated.connect(_on_enemy_defeated)
	if enemy.has_meta("boss_intro"):
		if _arena_intro_running:
			_pending_boss_banner = String(enemy.get_meta("boss_intro"))
		else:
			m3_interface.show_boss_intro(String(enemy.get_meta("boss_intro")))
		enemy.remove_meta("boss_intro")
	if enemy is BossEnemy and not enemy.phase_changed.is_connected(_on_boss_phase_changed):
		enemy.phase_changed.connect(_on_boss_phase_changed.bind(enemy))


## v0.8.3: Final Boss P2 / P3 show a localized phase line; every phase change shakes the screen.
func _on_boss_phase_changed(new_phase: int, boss: BossEnemy) -> void:
	if not is_instance_valid(boss):
		return
	var config := GameData.boss_skills()
	CombatFeel.shake(camera, config.value("rules.phase_shake_px"), config.value("rules.phase_shake_time"))
	# v0.8.5b: a short banner on every phase change (Mini Boss enrage too).
	m3_interface.show_boss_phase(boss.boss_id, new_phase, boss.is_final())


func _show_spawn_marker(enemy: Node2D, seconds: float) -> void:
	var marker := SpawnMarker.new()
	marker.enemy = enemy
	marker.duration = seconds
	marker.position = enemy.position
	marker.on_done = _on_spawn_marker_done
	add_child(marker)


## Marker time is up: the enemy appears, unless the hero has come too close; then the spawn
## moves to a safe point and a new marker starts there.
func _on_spawn_marker_done(marker: SpawnMarker) -> void:
	var enemy := marker.release_enemy()
	if enemy == null or not is_instance_valid(enemy) or run_state not in ["spawning", "combat"]:
		if enemy != null and is_instance_valid(enemy) and not enemy.is_inside_tree():
			enemy.free()
		return
	if enemy.position.distance_to(player.global_position) < GameData.feedback().spawn_safe_radius:
		enemy.position = safe_spawn_point(_spawned_enemies + int(get_current_room().get("spawn_offset", 0)))
		if log_spawns:
			spawn_log.append({"position": enemy.position, "player": player.global_position, "room": current_room_index, "moved": true})
		_show_spawn_marker(enemy, GameData.feedback().spawn_marker_time)
		return
	_appear_enemy(enemy)


## A spawn point at least spawn.safe_radius from the hero: the room's spawn points in their
## usual order from `preferred`, then the farthest one, then any walkable cell far enough.
func safe_spawn_point(preferred: int) -> Vector2:
	var safe := GameData.feedback().spawn_safe_radius
	var hero := player.global_position
	var points: Array = arena.spawn_points()
	if points.is_empty():
		points = SAFE_SPAWN_POINTS["open"]
	for step in range(points.size()):
		var point: Vector2 = points[(preferred + step) % points.size()]
		if point.distance_to(hero) >= safe:
			return point
	var layout: RoomLayout = arena.layout
	if layout != null:
		var best := Vector2.ZERO
		var best_score := -1.0
		var count := 0
		for y in range(RoomLayout.ROWS):
			for x in range(RoomLayout.COLUMNS):
				var cell := Vector2i(x, y)
				if not layout.is_walkable(cell):
					continue
				var center := RoomLayout.cell_center(cell)
				var distance := center.distance_to(hero)
				if distance < safe:
					continue
				# Spread the picks: the n-th far-enough cell after a seeded offset.
				var score := fposmod(float(count * 7919 + preferred * 104729), 1000.0)
				count += 1
				if score > best_score:
					best_score = score
					best = center
		if best_score >= 0.0:
			return best
	var far: Vector2 = points[0]
	for point in points:
		if (point as Vector2).distance_to(hero) > far.distance_to(hero):
			far = point
	return far


# --- v0.8.2b Room Twists in play ---------------------------------------------------------

func _start_twist(room: Dictionary) -> void:
	bounty_index = -1
	goblin = null
	darkness = null
	var twist := String(room.get("twist", ""))
	match twist:
		"bounty":
			if _scheduled_enemies > 0:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([run_seed, current_room_index, "bounty"])
				bounty_index = rng.randi_range(0, _scheduled_enemies - 1)
		"cursed":
			progression.flasks_blocked = true
		"dark":
			darkness = DarknessOverlay.new()
			darkness.name = "Darkness"
			darkness.hero = player
			add_child(darkness)
		"goblin":
			goblin = TreasureGoblin.new()
			goblin.setup(hash([run_seed, current_room_index, "goblin"]))
			goblin.position = safe_spawn_point(current_room_index + 2)
			goblin.caught.connect(_on_goblin_caught)
			goblin.escaped.connect(_on_goblin_escaped)
			add_child(goblin)
	m3_interface.refresh_flask()


## Room cleared: Time Trial result goes on the room; a goblin still running escapes.
func _end_twist(room: Dictionary) -> void:
	if String(room.get("twist", "")) == "timed":
		room["timed_cleared"] = _room_elapsed <= GameData.feedback().timed_limit
	if is_instance_valid(goblin) and not goblin.is_dead():
		goblin.escape()


func _claim_bounty(at: Vector2) -> void:
	var coins := GameData.feedback().bounty_coins
	progression.coins_earned += coins
	m3_interface.float_text_at(at, Loc.t("hud.bounty_coins", {"coins": coins}), Color("ffd35e"))
	progression.changed.emit()


func _on_goblin_caught(caught: TreasureGoblin, amount: int) -> void:
	var gained := progression.earn_gold(amount)
	m3_interface.float_text_at(caught.global_position, Loc.t("hud.goblin_caught", {"gold": gained}), Color("ffd76a"))
	GameAudio.play_sfx("victory")


func _on_goblin_escaped(escaped_goblin: TreasureGoblin) -> void:
	if run_state in ["spawning", "combat", "cleared"]:
		m3_interface.float_text_at(escaped_goblin.global_position, Loc.t("hud.goblin_escaped"), Color("c9d3de"))


## v0.8.2 archetype mix for a room: ai.mix shares of a combat room's enemies (from room 3 and
## room 7), elite rooms at least ai.elite_min_archetypes different ones, flankers in pairs.
## Same room and seed -> same plan.
static func plan_archetypes(room: Dictionary, room_number: int, seed_value: int) -> Array:
	var count := int(room.get("enemy_count", 0))
	var room_type := String(room.get("type", ""))
	var plan: Array = []
	plan.resize(count)
	plan.fill("")
	if count <= 0 or room_type not in [DungeonGenerator.ROOM_COMBAT, DungeonGenerator.ROOM_CHALLENGE, DungeonGenerator.ROOM_ELITE, DungeonGenerator.ROOM_TREASURE]:
		return plan
	var difficulty := GameData.difficulty()
	var wanted := roundi(count * difficulty.archetype_share(room_number))
	if room_type == DungeonGenerator.ROOM_ELITE:
		wanted = maxi(wanted, difficulty.ai_elite_min_archetypes)
	wanted = mini(wanted, count)
	if wanted <= 0:
		return plan
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, room_number, room_type, "archetypes"])
	var kinds: Array = []
	while kinds.size() < wanted:
		var kind: String = ARCHETYPES[rng.randi_range(0, ARCHETYPES.size() - 1)]
		if kind == "flanker":
			if kinds.size() + 2 <= wanted:
				kinds.append_array(["flanker", "flanker"])
			continue
		kinds.append(kind)
	if room_type == DungeonGenerator.ROOM_ELITE and wanted >= 2:
		var distinct := {}
		for kind in kinds:
			distinct[kind] = true
		if distinct.size() < 2:
			kinds[kinds.size() - 1] = "shield" if kinds[0] != "shield" else "kiter"
	# Spread over the spawn order with a seeded phase; a flanker pair spawns back to back.
	var spacing := float(count) / float(wanted)
	var phase := rng.randf() * maxf(0.0, spacing - 1.0)
	var index := 0
	while index < kinds.size():
		var slot := mini(count - 1, floori(phase + index * spacing))
		while plan[slot] != "" and slot < count - 1:
			slot += 1
		plan[slot] = kinds[index]
		if kinds[index] == "flanker" and index + 1 < kinds.size() and kinds[index + 1] == "flanker":
			var partner := slot + 1 if slot + 1 < count and plan[slot + 1] == "" else plan.find("")
			if partner >= 0:
				plan[partner] = "flanker"
			index += 2
			continue
		index += 1
	return plan


## Mode multiplier (Hardcore, ramped in rooms 1-3 for normal enemies) x Endless tier
## multiplier for a room's enemies or boss.
func enemy_hp_mult(room: Dictionary, boss: bool) -> float:
	var mode := progression.mode
	var base := mode.boss_hp_mult if boss else mode.ramped(mode.enemy_hp_mult, current_room_index + 1)
	return base * mode.tier_hp_mult(int(room.get("tier", 0)))


func enemy_damage_mult(room: Dictionary, boss: bool) -> float:
	var mode := progression.mode
	var base := mode.boss_damage_mult if boss else mode.ramped(mode.enemy_damage_mult, current_room_index + 1)
	return base * mode.tier_damage_mult(int(room.get("tier", 0)))


func _check_room_clear() -> void:
	if run_state not in ["spawning", "combat"]:
		return
	if _spawned_enemies < _scheduled_enemies or _living_enemies > 0:
		return
	_complete_current_room()


## Grants room rewards, prepares the next path cards and starts the post-clear flow:
## level-up -> reward cards/weapon/room popup -> path cards -> exit unlocks.
func _complete_current_room() -> void:
	if _room_completed:
		return
	_room_completed = true
	var room := get_current_room()
	var room_type := String(room.get("type", ""))
	var success := true
	if room_type == DungeonGenerator.ROOM_CHALLENGE:
		success = challenge_success()
		room["challenge_condition"] = challenge_condition
	_end_twist(room)
	var boss := room_type in DungeonGenerator.BOSS_ROOM_TYPES
	# The run ends at the Final Boss (Normal, Hardcore) or after the last boss (Boss Rush).
	var run_over := not is_endless() and (current_room_index >= dungeon.size() - 1 if progression.mode.boss_rush else room_type == DungeonGenerator.ROOM_FINAL_BOSS)
	if boss and run_over:
		last_room_result = progression.complete_room(room, true)
		_grade_room(room_type, int(last_room_result.get("gold", 0)), true)
		progression.finish_boss_rush()
		if _debug_skip_clear_banner:
			_finish_run(true)
		else:
			# Boss kill: slow motion, ring, BOSS DEFEATED banner, then the results.
			_finish_run(true, m3_interface.play_final_boss_clear(_last_kill_position))
		return
	if room_type in DungeonGenerator.BOSS_ROOM_TYPES and is_endless():
		# Endless: each boss beaten raises the tier by 1.
		progression.bosses_beaten += 1
	run_state = "cleared"
	last_room_result = progression.complete_room(room, success)
	var room_definition := GameData.room_type(room_type)
	if room_definition == null or room_definition.fights:
		_grade_room(room_type, int(last_room_result.get("gold", 0)), boss)
	progression.make_path_choices(current_room_index + 1, clock_time())
	mark_path_hazards(current_room_index + 1)
	exit_portal.set_unlocked(false)
	_update_enemy_label()
	m3_interface.refresh()
	# Post-clear sequence: slow motion + ring, ROOM CLEAR banner, level-up picks, room reward,
	# path cards. Rooms without a fight (shop, rest, event) skip the slow motion.
	var definition := GameData.room_type(room_type)
	var fought := definition == null or definition.fights
	m3_interface.begin_room_clear(_debug_skip_clear_banner, _last_kill_position, boss, fought)


## v0.8.2 room grade: score from hits, HP lost and time against the room's par time.
func _grade_room(room_type: String, room_gold: int, boss: bool) -> void:
	var score := M3RunState.grade_score(room_hits, room_hp_lost, _room_elapsed, GameData.difficulty().par_time(room_type))
	last_grade = progression.record_grade(current_room_index + 1, room_type, score, room_gold, boss and room_hits == 0)


func challenge_success() -> bool:
	if challenge_condition == "no_hit":
		return not _challenge_failed
	if challenge_condition == "time":
		return _room_elapsed <= GameData.run_config().challenge_time_limit
	return true


## Called by the UI after a path card is picked.
func on_path_chosen() -> void:
	if run_state == "cleared" and not progression.chosen_path.is_empty():
		exit_portal.set_unlocked(true)
		_update_enemy_label()


func _on_player_damaged(_amount: float) -> void:
	if challenge_condition == "no_hit" and run_state in ["spawning", "combat"]:
		_challenge_failed = true
	if run_state in ["spawning", "combat"]:
		room_hits += 1
		room_hp_lost += _amount / maxf(1.0, player.health.max_health)
	# Shake and red vignette follow the Combat effects setting (the hit flash does not).
	# v0.8.2b: the shake grows at low HP (x1 at full HP, up to x2 at 20% or less).
	var fraction: float = player.health.current_health / maxf(1.0, player.health.max_health)
	CombatFeel.shake(camera, GameData.run_config().hit_shake_pixels * GameData.feedback().shake_mult(fraction))
	m3_interface.flash_vignette()


## v0.8.2b: green "+N" next to the HP bar.
func _on_player_healed(amount: float) -> void:
	if dungeon_enabled and run_state not in ["select", "idle"]:
		m3_interface.show_heal_number(amount)


func _on_exit_entered() -> void:
	if run_state != "cleared" or _transitioning:
		return
	if progression.chosen_path.is_empty():
		m3_interface.advance_flow()
		return
	_transitioning = true
	run_state = "transition"
	exit_portal.set_unlocked(false)
	m3_interface.force_close()
	_reset_touch_controls()
	current_room_index += 1
	if is_endless() and current_room_index >= dungeon.size():
		_generator().extend(dungeon, run_seed)
	if current_room_index >= dungeon.size():
		_finish_run(true)
		return
	_apply_chosen_path(current_room_index)
	_transition_token += 1
	if _skip_room_fade:
		call_deferred("_finish_room_transition", _transition_token)
	else:
		# Fade to black, build the next room, fade in (the room number pops in).
		m3_interface.fade_room(_finish_room_transition.bind(_transition_token), RunWarmup.is_ready.bind(_room_needs(current_room_index)))


## Turns the next path slot into the room type the player picked.
## v0.8.4: the layout each path card would get (same seeded pick as _apply_chosen_path); cards
## of gimmick-heavy layouts carry "hazard" (a small hint on the card).
func predicted_layout(index: int, choice: Dictionary) -> String:
	if index < 0 or index >= dungeon.size():
		return ""
	var previous_layout := String(dungeon[index - 1].get("template", "")) if index > 0 else ""
	var keep_fixed := not bool(dungeon[index].get("path_slot", false)) and String(dungeon[index].get("type", "")) == String(choice.type)
	if keep_fixed:
		return String(dungeon[index].get("template", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed + index * 7919
	var room := _generator().build_room(index, String(choice.type), run_seed, int(dungeon[0].get("theme_start", 0)), rng, previous_layout, String(choice.get("twist", "")))
	return String(room.get("template", ""))


func mark_path_hazards(index: int) -> void:
	for choice in progression.path_choices:
		var layout_id := predicted_layout(index, choice)
		choice["layout"] = layout_id
		choice["hazard"] = layout_id != "" and GameData.layout(layout_id).hazard


func _apply_chosen_path(index: int) -> void:
	var chosen := progression.chosen_path.duplicate()
	progression.path_choices.clear()
	progression.chosen_path.clear()
	if index < 0 or index >= dungeon.size():
		return
	var generator := _generator()
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed + index * 7919
	var previous_layout := String(dungeon[index - 1].get("template", "")) if index > 0 else ""
	var keep_fixed := chosen.is_empty() or (not bool(dungeon[index].get("path_slot", false)) and String(dungeon[index].get("type", "")) == String(chosen.type))
	if not keep_fixed:
		var room := generator.build_room(index, String(chosen.type), run_seed, int(dungeon[0].get("theme_start", 0)), rng, previous_layout, String(chosen.get("twist", "")))
		room["reward_weapon"] = String(chosen.get("weapon_type", ""))
		room["mystery"] = bool(chosen.get("mystery", false))
		dungeon[index] = room
	elif String(dungeon[index].get("template", "")) == previous_layout:
		# Fixed rooms (bosses) were generated before the path was known: never repeat a layout.
		dungeon[index]["template"] = generator.pick_layout(String(dungeon[index].type), rng, previous_layout, String(dungeon[index].get("theme", "")))
		if String(dungeon[index].type) in DungeonGenerator.BOSS_ROOM_TYPES:
			dungeon[index]["template"] = GameData.arena_id(String(dungeon[index].get("theme", "")))


func _finish_room_transition(token: int) -> void:
	if token != _transition_token or run_state != "transition":
		return
	_transitioning = false
	RunWarmup.finish_now(_room_needs(current_room_index))
	_enter_current_room()


## Banks coins and run stats once per run (victory, defeat or quit). Coins are kept on death.
func _bank_run(victory: bool) -> void:
	if _run_banked:
		return
	_run_banked = true
	var details := run_details()
	var xp := progression.hero_xp_earned(victory)
	details["hero_xp"] = xp
	var level_before := MetaProgress.hero_level(selected_character)
	new_record = MetaProgress.record_run(progression.coins_earned, victory, elapsed_time, details)
	hero_xp_result = {"hero": selected_character, "xp": xp, "level_before": level_before, "level_after": MetaProgress.hero_level(selected_character)}


## Stored with the local result (v0.9 uploads it): floor = rooms reached, tier = Endless tier.
func run_details() -> Dictionary:
	return {
		"mode": progression.mode.id,
		"hero": selected_character,
		"floor": maxi(1, current_room_index + 1),
		"tier": progression.tier(),
		"bosses": progression.bosses_killed,
		"used_stash_item": progression.used_stash_item.duplicate(),
		"grade": progression.run_grade(),
		"grades": progression.room_grades.map(func(entry: Dictionary) -> String: return String(entry.grade)),
	}


## results_delay: real seconds before the results panel shows (boss finale); 0 = at once.
func _finish_run(victory: bool, results_delay := 0.0) -> void:
	level_freeze.reset()
	_freeze_token += 1
	_bank_run(victory)
	# Hardcore extraction happens on victory only; never on death.
	extraction_pending = victory and progression.mode.extraction and not progression.slots.is_empty()
	GameAudio.play_sfx("victory" if victory else "defeat")
	run_state = "victory" if victory else "defeat"
	player.gameplay_enabled = false
	player.cancel_motion_input()
	m3_interface.force_close()
	_reset_touch_controls()
	exit_portal.set_unlocked(false)
	result_title.text = Loc.t("results.victory" if victory else "results.defeat")
	result_title.modulate = Color.WHITE
	result_title.add_theme_color_override("font_color", Color("f3ca73") if victory else Color("e7797b"))
	result_hint.text = Loc.t("results.time_kills", {"time": _format_time(elapsed_time), "kills": kills})
	retry_button.text = Loc.t("results.new_run_key")
	_update_enemy_label()
	m3_interface.refresh()
	_results_token += 1
	if results_delay > 0.0:
		UiAnim.timer(self, results_delay).timeout.connect(_show_results.bind(victory, _results_token))
	else:
		_show_results(victory, _results_token)


func _show_results(victory: bool, token: int) -> void:
	if token != _results_token or run_state not in ["victory", "defeat"]:
		return
	Engine.time_scale = 1.0
	result_panel.visible = true
	update_pause()
	m3_interface.show_results(victory)


func spawn_wave() -> void:
	if enemy_scene == null or not player.is_combat_active():
		return
	_living_enemies = 0
	for spawn_position in LEGACY_SPAWN_POINTS:
		if spawn_position.distance_to(player.position) < 120.0:
			continue
		var enemy := enemy_scene.instantiate()
		enemy.position = spawn_position
		add_child(enemy)
		enemy.defeated.connect(_on_enemy_defeated)
		_living_enemies += 1
	_update_enemy_label()


func clear_enemies() -> void:
	_reset_generation += 1
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()
	_living_enemies = 0
	_update_enemy_label()


func clear_pickups() -> void:
	for pickup in get_tree().get_nodes_in_group("room_pickups"):
		if is_instance_valid(pickup):
			pickup.queue_free()


func clear_effects() -> void:
	for effect in get_tree().get_nodes_in_group("room_effects"):
		if is_instance_valid(effect):
			effect.queue_free()


func reset_combat() -> void:
	if dungeon_enabled and run_state in ["spawning", "combat", "cleared"]:
		_bank_run(false)
	_stop_moments()
	if dungeon_enabled:
		if character_select_enabled:
			_transition_token += 1
			clear_enemies()
			clear_pickups()
			clear_effects()
			m3_interface.force_close()
			run_state = "select"
			result_panel.visible = false
			player.visible = false
			player.gameplay_enabled = false
			player.basic_sword.enabled = false
			m3_interface.show_character_select()
			return
		start_new_run(-1)
		return
	clear_enemies()
	_reset_touch_controls()
	player.reset_player(LEGACY_PLAYER_SPAWN)
	result_panel.visible = false
	if auto_spawn:
		call_deferred("spawn_wave")


func set_combat_enabled(value: bool) -> void:
	auto_spawn = value
	if not value:
		clear_enemies()
	else:
		reset_combat()


func _on_enemy_defeated(_enemy: Node) -> void:
	if dungeon_enabled:
		var enemy_id := _enemy.get_instance_id()
		if _rewarded_enemy_ids.has(enemy_id):
			return
		_rewarded_enemy_ids[enemy_id] = true
		if _enemy is Node2D:
			_last_kill_position = (_enemy as Node2D).global_position
		var gold_before := progression.gold
		var level_before := progression.level
		var room := get_current_room()
		var exp_mult := GameData.feedback().dark_exp_mult if String(room.get("twist", "")) == "dark" else 1.0
		progression.reward_kill(float(room.get("reward_div", -1.0)), exp_mult)
		if "bounty" in _enemy and bool(_enemy.get("bounty")):
			_claim_bounty(_last_kill_position)
		if progression.gold > gold_before:
			m3_interface.float_gain(_last_kill_position, progression.gold - gold_before)
		if progression.level > level_before:
			_on_leveled_up(progression.level - level_before)
		if progression.roll_healing_drop() and player.health.current_health < player.health.max_health:
			call_deferred("_spawn_healing_pickup", _enemy.position, _reset_generation)
	_living_enemies = maxi(0, _living_enemies - 1)
	kills += 1
	_update_enemy_label()
	_update_run_hud()
	if dungeon_enabled:
		_check_room_clear()
	elif _living_enemies == 0 and player.is_combat_active() and auto_spawn:
		var generation := _reset_generation
		await get_tree().create_timer(1.25).timeout
		if generation == _reset_generation and player.is_combat_active() and auto_spawn:
			spawn_wave()


func _spawn_healing_pickup(spawn_position: Vector2, generation: int) -> void:
	if generation != _reset_generation or run_state in ["victory", "defeat", "transition"]:
		return
	var pickup := HealingPickup.new()
	pickup.position = spawn_position
	pickup.add_to_group("room_pickups")
	add_child(pickup)


func _on_player_health_changed(current_health: float, maximum_health: float) -> void:
	# v0.8.1: the bar value is exact at once on damage; the trail and heal fill are visual.
	m3_interface.set_hp(current_health, maximum_health)
	hp_label.text = Loc.t("hud.hp", {"hp": roundi(current_health), "max": roundi(maximum_health)})


func _on_player_died() -> void:
	_reset_touch_controls()
	if dungeon_enabled and run_state in ["spawning", "combat", "cleared"] and progression.second_wind_left > 0:
		progression.second_wind_left -= 1
		player.call_deferred("revive", GameData.run_config().second_wind_hp)
		return
	if dungeon_enabled:
		_finish_run(false)
	else:
		result_panel.visible = true
		enemy_label.text = Loc.t("results.defeat")


func _on_player_revived() -> void:
	result_panel.visible = false
	_update_enemy_label()


func _on_dash_pressed() -> void:
	player.request_dash()


func _reset_touch_controls() -> void:
	for joystick in get_tree().get_nodes_in_group("movement_joystick") + get_tree().get_nodes_in_group("aim_joystick"):
		if joystick.has_method("reset_input"):
			joystick.reset_input()
	if is_instance_valid(player):
		player.cancel_motion_input()


func _update_enemy_label() -> void:
	if not is_node_ready():
		return
	if dungeon_enabled:
		var pending := maxi(0, _scheduled_enemies - _spawned_enemies)
		enemy_label.text = Loc.t("hud.enemies", {"alive": _living_enemies, "pending": pending}) if show_debug_hud else ""
		if challenge_condition != "":
			enemy_label.text = Loc.t("hud.challenge_no_hit" if challenge_condition == "no_hit" else "hud.challenge_time", {"status": enemy_label.text, "limit": roundi(GameData.run_config().challenge_time_limit)}).strip_edges()
		if run_state == "cleared":
			enemy_label.text = Loc.t("hud.room_clear_choose" if progression.chosen_path.is_empty() else "hud.room_clear_exit")
		elif run_state == "victory":
			enemy_label.text = Loc.t("hud.dungeon_cleared")
		elif run_state == "defeat":
			enemy_label.text = Loc.t("results.defeat")
	else:
		enemy_label.text = Loc.t("hud.enemies_debug", {"alive": _living_enemies}) if show_debug_hud else ""


func _update_run_hud() -> void:
	if not is_node_ready():
		return
	var definition := GameData.room_type(String(get_current_room().get("type", "")))
	var type_name := Loc.t(definition.display_name).to_upper() if definition != null else ""
	if is_endless():
		room_label.text = Loc.t("hud.floor", {"n": maxi(1, current_room_index + 1), "type": type_name})
	else:
		room_label.text = Loc.t("hud.room", {"n": maxi(1, current_room_index + 1), "total": maxi(1, dungeon.size()), "type": type_name})
	timer_label.text = _format_time(elapsed_time)
	kills_label.text = Loc.t("hud.kills", {"kills": kills})
	m3_interface.update_twist_hud(time_trial_left() if run_state in ["spawning", "combat"] else -1.0)


## Time Trial: seconds left (-1 when the room has no Time Trial).
func time_trial_left() -> float:
	if String(get_current_room().get("twist", "")) != "timed":
		return -1.0
	return maxf(0.0, GameData.feedback().timed_limit - _room_elapsed)


## Language changed (Settings in the pause menu): refresh HUD text at once.
func _refresh_language() -> void:
	if player == null:
		return
	_on_player_health_changed(player.health.current_health, player.health.max_health)
	_update_enemy_label()
	_update_run_hud()
	if run_state in ["victory", "defeat"]:
		result_title.text = Loc.t("results.victory" if run_state == "victory" else "results.defeat")
		result_hint.text = Loc.t("results.time_kills", {"time": _format_time(elapsed_time), "kills": kills})
		retry_button.text = Loc.t("results.new_run_key")


func _format_time(value: float) -> String:
	var total := floori(value)
	return "%02d:%02d" % [total / 60, total % 60]


## Test helper. skip_banner (default) starts the choice sequence at once.
func debug_defeat_room_enemies(skip_banner := true) -> void:
	if _room_completed:
		return
	_debug_skip_clear_banner = skip_banner
	_spawned_enemies = _scheduled_enemies
	for marker in get_tree().get_nodes_in_group("spawn_markers"):
		marker.queue_free()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			if enemy is Node2D:
				_last_kill_position = (enemy as Node2D).global_position
			enemy.queue_free()
	_living_enemies = 0
	run_state = "combat"
	_check_room_clear()
	_debug_skip_clear_banner = false


## Test helper: resolves any pending room flow by taking the first path card, then exits.
func debug_enter_exit() -> void:
	if run_state == "cleared" and progression.chosen_path.is_empty():
		progression.clear_card_choices()
		progression.discard_reward()
		progression.finish_interaction()
		if progression.path_choices.is_empty():
			progression.make_path_choices(current_room_index + 1)
			mark_path_hazards(current_room_index + 1)
		progression.choose_path(0)
		on_path_chosen()
	_skip_room_fade = true
	_on_exit_entered()
	_skip_room_fade = false
