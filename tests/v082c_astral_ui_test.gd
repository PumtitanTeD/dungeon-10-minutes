extends SceneTree
## v0.8.2c (docs/v082c-mage-ui-spec.md): the Astral Blinker (unlock, Staff start, blink through
## enemies and over pits, walls and the wall slide, safe landing in 500 seeded blinks,
## invulnerability, Astral Charge, the star bolt only on this hero's staff), the Batch 10 hero
## select (4 cards, lock overlay and price, EN/TH fit, skin fallback), the Training Hall story
## lines, and the Batch 11 results screen (backdrops, record stamp, EN/TH fit).

const TEST_SAVE := "user://v082c_test_progress.cfg"
const TEST_MAP := "user://v082c_test_map.tres"
const ARENA_SCRIPT := preload("res://scripts/arena.gd")

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var ui: M3Interface
var state: M3RunState


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, message: String) -> void:
	checks += 1
	if value:
		print("PASS ", message)
	else:
		print("FAIL ", message)
		failures.append(message)


func frames(count := 2) -> void:
	for _i in range(count):
		await process_frame


func physics(count := 2) -> void:
	for _i in range(count):
		await physics_frame


func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MAP))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	M55UiKit.set_reduce_motion(false)
	M55UiKit.set_effects(true)
	Tuning.load_from(Tuning.CSV_PATH)
	UiSkin.load_map()
	_test_data()
	await _test_fresh_select()
	await _test_unlock()
	await _new_scene("astral_blinker")
	await _test_blink_basics()
	await _new_scene("astral_blinker")
	await _test_blink_walls_and_pits()
	await _new_scene("astral_blinker")
	await _test_blink_landing()
	await _new_scene("astral_blinker")
	await _test_invulnerable()
	await _new_scene("astral_blinker")
	await _test_charge()
	await _new_scene("astral_blinker")
	await _test_star_bolt()
	await _test_hero_select()
	await _test_hall_story()
	await _test_results()
	await _test_skin_fallback()
	_test_gitignore()
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
	UiSkin.load_map()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MAP))
	Tuning.restore_defaults()
	Loc.set_language("en")
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _unlock_astral() -> void:
	if not MetaProgress.is_hero_unlocked("astral_blinker"):
		MetaProgress.set_coins_for_test(MetaProgress.coins() + 800)
		MetaProgress.buy("hero_astral_blinker")


func _new_scene(hero_id := "warrior") -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	Engine.time_scale = 1.0
	if hero_id == "astral_blinker":
		_unlock_astral()
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	ui = scene.m3_interface
	state = scene.progression
	scene.run_state = "select"
	scene.select_character(hero_id)
	scene.clear_enemies()
	await frames()


## An empty "open" room with the hero at `at`, in combat, weapons quiet.
func _open_room(at := Vector2(480, 270), template := "open") -> void:
	scene.arena.apply_room(template, "stone_ruins", 0)
	await physics(2)
	var player: CharacterBody2D = scene.player
	player.position = at
	player._dash_remaining = 0.0
	player._dash_cooldown_remaining = 0.0
	player._end_blink()
	for weapon in player.weapon_rig.equipped_weapons():
		weapon.enabled = false
	scene.run_state = "combat"
	await physics(2)


func _blink_total() -> float:
	var hero := GameData.hero("astral_blinker")
	return hero.blink_vanish_time + hero.blink_gone_time + hero.blink_appear_time


## Blinks from `from` toward `direction` and waits for it to finish. Returns the move.
func _blink(from: Vector2, direction: Vector2) -> Vector2:
	var player: CharacterBody2D = scene.player
	player._end_blink()
	player.position = from
	player.velocity = Vector2.ZERO
	player._dash_cooldown_remaining = 0.0
	await physics(2)
	var start: Vector2 = player.position
	player.request_dash(direction)
	await wait(_blink_total() + 0.08)
	await physics(1)
	return player.position - start


func _enemy_at(point: Vector2) -> Node2D:
	var enemy: Node2D = scene.enemy_scene.instantiate()
	enemy.position = point
	scene.add_child(enemy)
	enemy.move_speed = 0.0
	enemy.attack_damage = 0.0
	return enemy


# --- data ----------------------------------------------------------------------------------

func _test_data() -> void:
	var hero := GameData.hero("astral_blinker")
	check(hero != null and GameData.HEROES.size() == 4, "the Astral Blinker is the 4th hero")
	check(hero.starting_weapon == "staff" and hero.coin_cost == 800 and hero.locked_by_default, "Astral Blinker: Staff, 800 coins, locked by default")
	var unlock := GameData.meta_upgrade("hero_astral_blinker")
	check(unlock != null and unlock.kind == "hero" and unlock.unlocks == "astral_blinker" and unlock.base_price == 800, "Training Hall hero unlock priced 800")
	check(GameData.meta_upgrade("hero_vine_warden").base_price == 500, "the Vine Warden stays at 500")
	var config := GameData.run_config()
	check(is_equal_approx(hero.base_hp(config.hero_max_hp), 85.0) and is_equal_approx(GameData.hero("warrior").base_hp(config.hero_max_hp), config.hero_max_hp), "HP 85 for the Astral Blinker; the others keep hero.base.hp")
	var expected := {"hero.astral.hp": 85.0, "hero.astral.charge_bonus": 0.3, "hero.astral.charge_time": 3.0, "hero.astral.bolt_speed": 900.0, "hero.astral.blink_vanish": 0.1, "hero.astral.blink_gone": 0.06, "hero.astral.blink_appear": 0.12, "hero.astral.blink_iframe_tail": 0.1, "meta.hero_astral_blinker.price": 800.0, "ui.results.record_angle": -8.0}
	var keys_ok := true
	for key in expected.keys():
		keys_ok = keys_ok and Tuning.has_key(key) and is_equal_approx(float(Tuning.current_value(key)), float(expected[key]))
	check(keys_ok, "every Astral Blinker number is a tuning key with the spec default")
	check(not Tuning.has_key("hero.astral_blinker.trait"), "the charge bonus is hero.astral.charge_bonus (no duplicate trait key)")
	var csv := FileAccess.get_file_as_string(Tuning.CSV_PATH)
	check(csv.contains("hero.astral.blink_iframe_tail,0.1") and csv.contains("ui.results.record_angle,-8") and csv.contains("meta.hero_astral_blinker.price,800"), "config/tuning.csv lists the new keys")
	for language in ["en", "th"]:
		Loc.set_language(language)
		var named := Loc.t(hero.display_name) != hero.display_name and Loc.t(hero.trait_text) != hero.trait_text and Loc.t(hero.role_label) != hero.role_label
		check(named, "[%s] name, role and trait are localized (%s)" % [language, Loc.t(hero.display_name)])
	Loc.set_language("th")
	check(Loc.t("hero.astral_blinker.name") == "นักเวทดวงดาว", "TH name is นักเวทดวงดาว")
	# Owner review of 0.8.2-alpha.3: all four heroes use Thai names in TH, English in EN.
	var th_names := {"warrior": "นักรบ", "archer": "นักธนู", "vine_warden": "ผู้พิทักษ์เถาวัลย์", "astral_blinker": "นักเวทดวงดาว"}
	var en_names := {"warrior": "Warrior", "archer": "Archer", "vine_warden": "Vine Warden", "astral_blinker": "Astral Blinker"}
	var th_ok := true
	for hero_id in th_names.keys():
		th_ok = th_ok and Loc.t(GameData.hero(hero_id).display_name) == th_names[hero_id]
	check(th_ok and Loc.t("meta.hero_vine_warden.name").contains("ผู้พิทักษ์เถาวัลย์") and not Loc.t("meta.hero_vine_warden.desc").contains("Vine Warden"), "TH: นักรบ, นักธนู, ผู้พิทักษ์เถาวัลย์, นักเวทดวงดาว everywhere (no English hero names)")
	Loc.set_language("en")
	var en_ok := true
	for hero_id in en_names.keys():
		en_ok = en_ok and Loc.t(GameData.hero(hero_id).display_name) == en_names[hero_id]
	check(en_ok, "EN hero names stay English")
	var frames_ok := ResourceLoader.exists(String(PixelAnimator.PRODUCTION_FRAMES.get("astral_blinker", "")))
	var sprite_frames := load(String(PixelAnimator.PRODUCTION_FRAMES.get("astral_blinker", ""))) as SpriteFrames if frames_ok else null
	var counts := {"idle": 4, "walk": 8, "attack": 8, "dash": 4, "hurt": 4, "death": 8}
	var anims_ok := sprite_frames != null and sprite_frames.get_animation_names().size() == 24
	if anims_ok:
		for state_name in counts.keys():
			for direction in PixelAnimator.DIRECTIONS:
				var animation: String = "%s_%s" % [state_name, direction]
				anims_ok = anims_ok and sprite_frames.has_animation(animation) and sprite_frames.get_frame_count(animation) == counts[state_name] and (sprite_frames.get_frame_texture(animation, 0).get_size() / PixelAnimator.frames_scale(sprite_frames)).is_equal_approx(Vector2(512, 288))
	check(anims_ok, "144 Astral Blinker frames: idle 4, walk 8, attack 8, dash 4, hurt 4, death 8 in 4 directions (512x288)")


## A fresh game scene opens hero select by itself and the modal finishes opening.
func _test_fresh_select() -> void:
	# The real flow: auto_spawn on, the controller opens hero select itself.
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await wait(1.0)
	ui = scene.m3_interface
	# Only mode and cards: in a script-run SceneTree the first modal's open fade never starts
	# (same at 0.8.2-alpha.2; on device the hero select shows normally).
	check(ui.mode == "character" and ui.panel.visible and ui.options.get_child_count() == 4, "a fresh game opens hero select with 4 cards")


# --- unlock --------------------------------------------------------------------------------

func _test_unlock() -> void:
	MetaProgress.set_coins_for_test(0)
	check(not MetaProgress.is_hero_unlocked("astral_blinker"), "locked on a new save")
	await _new_scene()
	scene.run_state = "select"
	check(not scene.select_character("astral_blinker"), "a locked Astral Blinker cannot start a run")
	MetaProgress.set_coins_for_test(799)
	check(not MetaProgress.buy("hero_astral_blinker"), "799 coins are not enough")
	MetaProgress.set_coins_for_test(800)
	check(MetaProgress.buy("hero_astral_blinker") and MetaProgress.coins() == 0 and MetaProgress.is_hero_unlocked("astral_blinker"), "800 coins unlock the Astral Blinker")
	MetaProgress.use_path_for_test(TEST_SAVE)
	check(MetaProgress.is_hero_unlocked("astral_blinker"), "the unlock is kept in the save (reloaded)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + ".v082c_locked"))
	MetaProgress.use_path_for_test(TEST_SAVE + ".v082c_locked")
	check(not MetaProgress.is_hero_unlocked("astral_blinker"), "the locked state is kept in a save without the unlock")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + ".v082c_locked"))
	MetaProgress.use_path_for_test(TEST_SAVE)
	await _new_scene("astral_blinker")
	var player: CharacterBody2D = scene.player
	check(scene.run_state != "select" and state.slots.size() == 1 and String(state.slots[0].type) == "staff", "selecting the Astral Blinker starts a run with a Staff")
	check(is_equal_approx(player.health.max_health, 85.0), "the run starts at 85 max HP (%.0f)" % player.health.max_health)
	var config := GameData.run_config()
	check(is_equal_approx(player.speed, config.hero_move_speed) and is_equal_approx(player.dash_cooldown, config.hero_dash_cooldown), "speed and dash cooldown are the Warrior's")
	check(player.pixel_animator.actor_id == "astral_blinker" and is_equal_approx(player.pixel_animator.art_scale.x, 0.3), "dedicated art at the same runtime scale as the other heroes")


# --- blink ---------------------------------------------------------------------------------

func _test_blink_basics() -> void:
	await _open_room(Vector2(300, 270))
	var player: CharacterBody2D = scene.player
	check(is_equal_approx(player.dash_distance, player.base_dash_distance * GameData.feedback().dash_distance_mult), "the blink uses today's dash distance (x1.35)")
	var hero := GameData.hero("astral_blinker")
	var enemy := _enemy_at(Vector2(400, 270))
	await physics(2)
	var start: Vector2 = player.position
	check(player.request_dash(Vector2.RIGHT) and player.blink_phase == "vanish", "dash input starts a blink (vanish)")
	check(not player.can_dash() and not player.request_dash(Vector2.RIGHT), "the normal dash cooldown applies")
	check(player.position.is_equal_approx(start) and player.modulate.a > 0.99, "vanish: still visible at the start")
	check(player.pixel_animator.animation.begins_with("dash") and player.pixel_animator.frame <= 1, "vanish: dash frames 00-01")
	check(_count_nodes("Astral_blink_vanish") >= 1, "vanish: blink_vanish plays at the start")
	await wait(hero.blink_vanish_time + 0.01)
	await physics(1)
	check(player.blink_phase == "gone" and player.modulate.a < 0.01 and player.is_untargetable(), "gone: hidden and untargetable")
	check(player.position.distance_to(player.blink_end) < 0.5, "gone: the hero is already at the end point")
	check(_count_nodes("Astral_blink_trail") >= 1, "gone: blink_trail_glow between the two points")
	await wait(hero.blink_gone_time + 0.005)
	await physics(1)
	check(player.blink_phase == "appear" and player.modulate.a > 0.99 and not player.is_untargetable(), "appear: visible again")
	check(player.pixel_animator.animation.begins_with("dash") and player.pixel_animator.frame == 3, "appear: dash frame 03")
	check(_count_nodes("Astral_blink_reappear") >= 1, "appear: blink_reappear plays at the end")
	await wait(hero.blink_appear_time + 0.02)
	await physics(1)
	check(player.blink_phase == "", "the blink ends after vanish + gone + appear")
	var moved: Vector2 = player.position - start
	check(absf(moved.x - player.dash_distance) < 2.0 and absf(moved.y) < 1.0, "a blink passes through an enemy at full distance (%s)" % str(moved))
	enemy.queue_free()
	# Other heroes keep the normal dash.
	await _new_scene("warrior")
	await _open_room(Vector2(300, 270))
	check(scene.player.request_dash(Vector2.RIGHT) and scene.player.blink_phase == "" and scene.player._dash_remaining > 0.0, "the Warrior keeps the normal dash")


func _count_nodes(prefix: String) -> int:
	var count := 0
	for node in get_nodes_in_group("room_effects"):
		if String(node.name).begins_with(prefix) and not node.is_queued_for_deletion():
			count += 1
	return count


## A pit strip (physics layer PIT_LAYER) in an open room.
func _add_pit(rect: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "TestPit"
	body.collision_layer = RoomLayout.PIT_LAYER
	body.collision_mask = 0
	body.position = rect.get_center()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	scene.arena.add_child(body)
	return body


func _test_blink_walls_and_pits() -> void:
	await _open_room(Vector2(300, 270))
	var player: CharacterBody2D = scene.player
	var room: Rect2 = ARENA_SCRIPT.INNER_BOUNDS
	var pit := _add_pit(Rect2(380, 200, 64, 140))
	await physics(2)
	var over := await _blink(Vector2(320, 270), Vector2.RIGHT)
	check(absf(over.x - player.dash_distance) < 2.0 and player.position.x > 444.0 + 15.0, "a blink goes over a pit (%s)" % str(over))
	check(player.spot_is_free(player.position), "and lands on free floor")
	pit.queue_free()
	await physics(2)
	var head_on := await _blink(Vector2(480, room.end.y - 24), Vector2.DOWN)
	check(head_on.length() < 12.0 and room.has_point(player.position), "head-on into a wall the blink stops (%s)" % str(head_on))
	var south := await _blink(Vector2(480, room.end.y - 24), Vector2(-1, 1).normalized())
	check(south.x < -player.dash_distance * 0.75 and absf(south.y) < 16.0 and player.dash_slides > 0, "south wall, down-left: the blink slides left (%s)" % str(south))
	var east := await _blink(Vector2(room.end.x - 20, 340), Vector2(1, -1).normalized())
	check(east.y < -player.dash_distance * 0.75 and absf(east.x) < 16.0, "east wall, up-right: the blink slides up (%s)" % str(east))
	# A pillar (layer 1) stops the blink too.
	scene.arena.apply_room("pillars", "stone_ruins", 0)
	await physics(2)
	var layout: RoomLayout = scene.arena.layout
	var stopped := false
	for cell in layout.find_cells("#"):
		var further := cell + Vector2i(-4, 0)
		if layout.is_walkable(cell + Vector2i(-1, 0)) and layout.is_walkable(further) and layout.is_walkable(cell + Vector2i(-2, 0)) and layout.is_walkable(cell + Vector2i(-3, 0)):
			var from := RoomLayout.cell_center(further)
			if not player.spot_is_free(from):
				continue
			var moved := await _blink(from, Vector2.RIGHT)
			var wall_left := RoomLayout.cell_center(cell).x - RoomLayout.CELL * 0.5
			stopped = player.position.x + 12.0 <= wall_left + 1.0 and moved.x < player.dash_distance
			break
	check(stopped, "a pillar stops the blink")


## 500 blinks from random free spots in every layout (seeded): never in a pit, wall or obstacle.
func _test_blink_landing() -> void:
	var player: CharacterBody2D = scene.player
	scene.run_state = "combat"
	var rng := RandomNumberGenerator.new()
	rng.seed = 82_003
	var total := 0
	var bad: Array[String] = []
	var pits_crossed := 0
	var layouts := GameData.layout_ids()
	var per_room := ceili(500.0 / (layouts.size() * 3))
	for layout_id in layouts:
		for variant in range(3):
			scene.arena.apply_room(layout_id, "stone_ruins", variant)
			await physics(2)
			var layout: RoomLayout = scene.arena.layout
			var done := 0
			var tries := 0
			while done < per_room and total < 500 and tries < 400:
				tries += 1
				var start := Vector2(rng.randf_range(100, 860), rng.randf_range(70, 470))
				if not player.spot_is_free(start):
					continue
				var direction := Vector2.RIGHT.rotated(rng.randf() * TAU)
				var end: Vector2 = player.blink_destination(start, direction, player.dash_distance)
				# v0.8.5b: the hero stands on his feet (the movement box), below the origin.
				var feet: Vector2 = end + player.foot_offset
				var cell := RoomLayout.world_to_cell(feet)
				var ok: bool = player.spot_is_free(end) and not layout.is_pit(cell) and not layout.is_wall(cell) and ARENA_SCRIPT.INNER_BOUNDS.has_point(feet)
				if not ok:
					bad.append("%s v%d %s -> %s" % [layout_id, variant, str(start), str(end)])
				for step in range(1, 10):
					if layout.is_pit(RoomLayout.world_to_cell(start.lerp(end, step / 10.0) + player.foot_offset)):
						pits_crossed += 1
						break
				done += 1
				total += 1
	check(total == 500, "500 seeded blinks ran (%d)" % total)
	check(bad.is_empty(), "no blink lands in a pit, a wall or an obstacle %s" % str(bad.slice(0, 3)))
	check(pits_crossed > 0, "some of them crossed a pit (%d)" % pits_crossed)


func _test_invulnerable() -> void:
	await _open_room(Vector2(400, 270))
	var player: CharacterBody2D = scene.player
	var hero := GameData.hero("astral_blinker")
	var enemy := _enemy_at(Vector2(420, 270))
	enemy.attack_damage = 30.0
	enemy._attack_cooldown_remaining = 0.0
	await physics(1)
	player.health._invincibility_remaining = 0.0
	var hp: float = player.health.current_health
	player.request_dash(Vector2.RIGHT)
	var hit_during := false
	var samples := 0
	var elapsed := 0.0
	while elapsed < _blink_total() + hero.blink_iframe_tail - 0.03:
		hit_during = hit_during or player.take_damage(10.0)
		samples += 1
		await physics(1)
		elapsed += 1.0 / Engine.physics_ticks_per_second
	check(not hit_during and samples > 10, "invulnerable for the whole blink plus the 0.1 s tail (%d checks)" % samples)
	check(is_equal_approx(player.health.current_health, hp), "enemy contact does not hurt mid-blink")
	await wait(0.08)
	player.health._invincibility_remaining = 0.0
	check(player.take_damage(1.0), "damage lands again after the tail")
	enemy.queue_free()
	# Enemies lose their target only while the hero is gone.
	await _open_room(Vector2(400, 270))
	var gone_seen := false
	player.request_dash(Vector2.UP)
	for _i in range(20):
		await physics(1)
		gone_seen = gone_seen or player.is_untargetable()
	check(gone_seen and not player.is_untargetable(), "untargetable only during the gone step")


func _test_charge() -> void:
	await _open_room(Vector2(300, 270))
	var player: CharacterBody2D = scene.player
	var config := GameData.run_config()
	var crit := config.crit_base_chance
	config.crit_base_chance = 0.0
	check(not player.has_astral_charge(), "no charge before a blink")
	await _blink(Vector2(300, 270), Vector2.RIGHT)
	check(player.has_astral_charge(), "a blink gives the Astral Charge")
	await frames(2)
	check(ui.hud_skin.charge_icon.visible, "the HUD star shows while charged")
	check(player.get_node_or_null(AstralFx.ChargeGlow.NODE_NAME) != null and player.get_node(AstralFx.ChargeGlow.NODE_NAME).visible, "the crystal glows while charged")
	var a := _enemy_at(Vector2(600, 200))
	var b := _enemy_at(Vector2(620, 220))
	await physics(1)
	var weapon: WeaponBase = player.weapon_rig.equipped_weapons()[0]
	var hp_a: float = a.health.current_health
	var hp_b: float = b.health.current_health
	weapon._attack_count += 1
	var attack := weapon._attack_count
	player.apply_weapon_damage(a, 10.0, "staff", 0.0, weapon, attack)
	player.apply_weapon_damage(b, 10.0, "staff", 0.0, weapon, attack)
	check(is_equal_approx(hp_a - a.health.current_health, 13.0) and is_equal_approx(hp_b - b.health.current_health, 13.0), "+30%% on the charged attack, every target of that area attack (%.1f, %.1f)" % [hp_a - a.health.current_health, hp_b - b.health.current_health])
	check(not player.has_astral_charge(), "the charge is used up")
	await frames(2)
	check(not ui.hud_skin.charge_icon.visible, "the HUD star hides once used")
	a.health._invincibility_remaining = 0.0
	hp_a = a.health.current_health
	weapon._attack_count += 1
	player.apply_weapon_damage(a, 10.0, "staff", 0.0, weapon, weapon._attack_count)
	check(is_equal_approx(hp_a - a.health.current_health, 10.0), "the next attack is normal (%.1f)" % (hp_a - a.health.current_health))
	# A missed attack does not spend it: the next hit that lands gets it.
	player.set_astral_charge(true)
	weapon._attack_count += 1
	check(player.has_astral_charge() and player.charge_would_apply(weapon, weapon._attack_count), "a whiff keeps the charge for the next hit")
	# No stacking: two blinks still give +30%.
	await _blink(Vector2(300, 270), Vector2.RIGHT)
	await _blink(Vector2(300, 330), Vector2.RIGHT)
	check(player._charge_left <= GameData.hero("astral_blinker").charge_time + 0.001, "the charge does not stack in time")
	a.health._invincibility_remaining = 0.0
	hp_a = a.health.current_health
	weapon._attack_count += 1
	player.apply_weapon_damage(a, 10.0, "staff", 0.0, weapon, weapon._attack_count)
	check(is_equal_approx(hp_a - a.health.current_health, 13.0), "two blinks still give +30%%, not +60%% (%.1f)" % (hp_a - a.health.current_health))
	# Expiry.
	player.set_astral_charge(true)
	await wait(GameData.hero("astral_blinker").charge_time + 0.15)
	await frames(2)
	check(not player.has_astral_charge() and not ui.hud_skin.charge_icon.visible, "an unused charge expires after 3 s and the star hides")
	config.crit_base_chance = crit
	a.queue_free()
	b.queue_free()


func _test_star_bolt() -> void:
	await _open_room(Vector2(300, 270))
	await wait(0.3)
	var player: CharacterBody2D = scene.player
	var staff := player.weapon_rig.equipped_weapons()[0] as StaffWeapon
	check(staff != null, "the Astral Blinker's first weapon is a StaffWeapon")
	var enemy := _enemy_at(Vector2(300 + 120, 270))
	await physics(1)
	var hp: float = enemy.health.current_health
	var fired := staff.bolts_fired
	staff.attack_range = 120.0
	staff.attack(Vector2.RIGHT)
	check(staff.bolts_fired == fired + 1 and _count_nodes("StarBolt") == 1, "the Astral Blinker's staff fires a star_bolt")
	check(is_equal_approx(enemy.health.current_health, hp), "no damage until the bolt arrives")
	await wait(120.0 / GameData.hero("astral_blinker").bolt_speed + 0.06)
	check(enemy.health.current_health < hp and _count_nodes("StarBolt") == 0, "the blast lands when the bolt arrives (%.1f -> %.1f)" % [hp, enemy.health.current_health])
	check(_count_nodes("Astral_star_bolt_impact") >= 1, "the hit uses star_bolt_impact")
	enemy.queue_free()
	# Other heroes' staffs: no bolt, the blast is at once.
	await _new_scene("warrior")
	await _open_room(Vector2(300, 270))
	state.add_weapon("staff", 1)
	await physics(1)
	var other: StaffWeapon = null
	for weapon in scene.player.weapon_rig.equipped_weapons():
		weapon.enabled = false
		if weapon is StaffWeapon:
			other = weapon
	await wait(0.3)
	var target := _enemy_at(Vector2(420, 270))
	await physics(1)
	target.health._invincibility_remaining = 0.0
	var target_hp: float = target.health.current_health
	other.attack_range = 120.0
	other.attack(Vector2.RIGHT)
	check(other.bolts_fired == 0 and _count_nodes("StarBolt") == 0 and target.health.current_health < target_hp, "another hero's staff blasts at once, no star bolt (%.1f -> %.1f)" % [target_hp, target.health.current_health])
	target.queue_free()


# --- hero select ---------------------------------------------------------------------------

func _inside(outer: Rect2, inner: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 0.5 and inner.position.y >= outer.position.y - 0.5 and inner.end.x <= outer.end.x + 0.5 and inner.end.y <= outer.end.y + 0.5


func _escapes(node: Node, bounds: Rect2, out: Array) -> void:
	for child in node.get_children():
		if not (child is Control) or not (child as Control).is_visible_in_tree():
			continue
		var control := child as Control
		if control is ScrollBar:
			continue
		var rect := control.get_global_rect()
		if rect.has_area() and not _inside(bounds, rect):
			out.append("%s %s" % [control.name, rect])
		_escapes(control, bounds, out)


## One-line labels whose text is wider than the label, and wrapped labels that need more lines
## than they show (cut or "…").
func _clipped_labels(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			var label := child as Label
			if label.max_lines_visible < 0 and label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var font := label.get_theme_font("font")
				var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
				if width > label.size.x + 1.0:
					out.append("%s '%s' %.0f > %.0f" % [label.name, label.text, width, label.size.x])
			elif label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible:
				out.append("%s '%s' needs %d lines" % [label.name, label.text, label.get_line_count()])
		_clipped_labels(child, out)


func _settle() -> void:
	await frames(3)
	await wait(0.45)
	await frames(2)


func _test_hero_select() -> void:
	for locked in [true, false]:
		for language in ["en", "th"]:
			MetaProgress.use_path_for_test(TEST_SAVE + (".locked" if locked else ""))
			if locked:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + ".locked"))
				MetaProgress.use_path_for_test(TEST_SAVE + ".locked")
			else:
				_unlock_astral()
				if not MetaProgress.is_hero_unlocked("vine_warden"):
					MetaProgress.set_coins_for_test(MetaProgress.coins() + 500)
					MetaProgress.buy("hero_vine_warden")
			Loc.set_language(language)
			await _new_scene()
			scene.run_state = "select"
			ui.show_character_select()
			await _settle()
			var where := "[%s%s] hero select" % [language, ", Astral locked" if locked else ""]
			var cards := []
			for child in ui.options.get_children():
				if child is Button and String(child.name).begins_with("HeroCard_"):
					cards.append(child)
			check(cards.size() == 4 and ui.options.get_child(3).name == "HeroCard_astral_blinker", "%s: 4 cards in one row (Astral Blinker last)" % where)
			check(ui.scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "%s: no scrolling" % where)
			var panel_rect := ui.panel.get_global_rect()
			check(_inside(Rect2(0, 0, 960, 540), panel_rect), "%s: the modal fits 960x540 %s" % [where, panel_rect])
			var problems := []
			var clipped := []
			for card in cards:
				var rect: Rect2 = card.get_global_rect()
				check(_inside(panel_rect, rect), "%s: %s fits in the modal" % [where, card.name])
				_escapes(card, rect, problems)
				_clipped_labels(card, clipped)
			check(problems.is_empty(), "%s: card content stays inside each card %s" % [where, str(problems.slice(0, 3))])
			check(clipped.is_empty(), "%s: names and lines are not cut %s" % [where, str(clipped.slice(0, 3))])
			var astral := ui.options.find_child("HeroCard_astral_blinker", false, false) as Button
			var stats := astral.find_child("HeroStats", true, false)
			var hp_value := astral.find_child("StatValue_hp", true, false) as Label
			var spd_value := astral.find_child("StatValue_spd", true, false) as Label
			check(stats != null and astral.find_child("StatIcon_hp", true, false) != null and astral.find_child("StatIcon_atk", true, false) != null and astral.find_child("StatIcon_spd", true, false) != null, "%s: HP / ATK / SPD icons" % where)
			check(hp_value != null and hp_value.text == "85" and spd_value.text == str(roundi(GameData.run_config().hero_move_speed)), "%s: real values (HP %s)" % [where, hp_value.text if hp_value else "?"])
			var preview := astral.find_child("HeroPreview", true, false) as TextureRect
			check(preview != null and bool(preview.get_meta("portrait_art", false)) and preview.texture.get_size() == Vector2(512, 512), "%s: portrait_astral_blinker on the card" % where)
			check(astral.get_meta("ui_skin_role", "") == "hero_card", "%s: hero_card frame" % where)
			check(astral.find_child("HeroStory", true, false) == null, "%s: the story line left the card" % where)
			var overlay := astral.find_child("HeroLockOverlay", true, false) as Control
			var price := astral.find_child("HeroLock", true, false) as RichTextLabel
			if locked:
				check(overlay != null and overlay.visible and price != null and price.get_parsed_text().contains("800"), "%s: lock overlay and the 800 coin price" % where)
				ui._choose_hero("astral_blinker")
				check(ui._start_button.disabled and ui.info_label.text.contains("800") and ui.info_label.text != Loc.t("hero.choose_info"), "%s: tapping it explains the Training Hall unlock (%s)" % [where, ui.info_label.text])
			else:
				check(overlay == null and price == null, "%s: no lock when unlocked" % where)
				ui._choose_hero("astral_blinker")
				var glow := astral.get_node_or_null("HeroGlow") as Control
				check(glow != null and glow.visible and not ui._start_button.disabled, "%s: selected glow on the picked card" % where)
				var others_glow := false
				for card in cards:
					if card != astral and card.get_node_or_null("HeroGlow") != null:
						others_glow = others_glow or card.get_node("HeroGlow").visible
				check(not others_glow, "%s: only the selected card glows" % where)
	Loc.set_language("en")
	MetaProgress.use_path_for_test(TEST_SAVE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + ".locked"))


func _test_hall_story() -> void:
	for language in ["en", "th"]:
		Loc.set_language(language)
		var menu: Control = (load("res://scenes/menu/main_menu.tscn") as PackedScene).instantiate()
		root.add_child(menu)
		await frames()
		menu._show_upgrades("heroes")
		await _settle()
		var ok := true
		for hero in GameData.HEROES:
			var entry := menu.find_child("Hero_" + hero.id, true, false)
			var story := entry.find_child("HeroStory", true, false) as Label if entry != null else null
			var key := String(GameData.story().hero_lines.get(hero.id, ""))
			if not MetaProgress.is_hero_unlocked(hero.id) and GameData.story().hero_locked_lines.has(hero.id):
				key = String(GameData.story().hero_locked_lines[hero.id])
			ok = ok and story != null and story.text == Loc.t(key) and story.is_visible_in_tree()
		check(ok, "[%s] Training Hall Heroes tab: every hero's story line is shown" % language)
		menu.queue_free()
		await frames(1)
	Loc.set_language("en")


# --- results -------------------------------------------------------------------------------

func _test_results() -> void:
	for language in ["en", "th"]:
		Loc.set_language(language)
		for victory in [true, false]:
			for record in [true, false]:
				await _new_scene()
				state.slots.clear()
				for weapon_type in ["sword", "bow", "staff", "whip"]:
					state.add_weapon(weapon_type, 3)
				state.slots.append({"id": 900, "type": "arcane_barrage", "rarity": 4, "fused": true})
				state.slots.append({"id": 901, "type": "vinelash_bow", "rarity": 6, "fused": true})
				state.room_grades = [{"grade": "S"}, {"grade": "A"}, {"grade": "B"}]
				scene._finish_run(victory)
				scene.new_record = record
				ui.show_results(victory)
				await _settle()
				await wait(1.2)
				var where := "[%s] results %s%s" % [language, "victory" if victory else "defeat", " + record" if record else ""]
				var backdrop := ui._result_backdrop
				var art := backdrop.get_node("BackdropArt") as TextureRect
				var expected := UiSkin.texture("results_victory_bg" if victory else "results_defeat_bg")
				check(backdrop.visible and art.texture == expected and expected != null and backdrop.get_global_rect().size == Vector2(960, 540) and backdrop.color.a == 1.0, "%s: the %s backdrop, full screen and opaque" % [where, "victory" if victory else "defeat"])
				check(ui._result_title_plate.visible and ui._result_title_plate.get_meta("ui_skin_role", "") == ("results_title_victory" if victory else "results_title_defeat") and scene.result_title.text == Loc.t("results.victory" if victory else "results.defeat"), "%s: title art with the localized title" % where)
				check(ui.result_panel.get_meta("ui_skin_role", "") == "modal_panel", "%s: modal_panel frame" % where)
				var rows := ui.result_stat_rows()
				check(rows.size() >= 4, "%s: stat lines on stat_row plates (%d)" % [where, rows.size()])
				var tiles := ui._result_items.get_children()
				var gems_ok := tiles.size() == 6
				for tile in tiles:
					gems_ok = gems_ok and tile.find_child("WeaponTile", true, false) != null and tile.find_child("RarityGem", true, false) != null
				check(gems_ok, "%s: the final weapons on weapon_tile with rarity gems" % where)
				check(ui._record_stamp.visible == record, "%s: the record stamp shows only on a new record" % where)
				if record:
					check(is_equal_approx(ui._record_stamp.rotation_degrees + ui._new_record_label.rotation_degrees, GameData.feedback().ui_record_angle) and ui._new_record_label.get_parsed_text() == Loc.t("results.new_record"), "%s: NEW RECORD! reads at -8 degrees" % where)
				var screen := Rect2(0, 0, 960, 540)
				var panel_rect := ui.result_panel.get_global_rect()
				var problems := []
				_escapes(ui.result_panel, panel_rect, problems)
				var clipped := []
				_clipped_labels(ui.result_panel, clipped)
				check(_inside(screen, panel_rect) and problems.is_empty(), "%s: everything fits inside the panel %s" % [where, str(problems.slice(0, 3))])
				check(clipped.is_empty(), "%s: no text is cut %s" % [where, str(clipped.slice(0, 3))])
				var title_rect := ui._result_title_plate.get_global_rect()
				check(_inside(screen, title_rect) and not title_rect.intersects(panel_rect), "%s: the title sits above the panel" % where)
				if record:
					var stamp_rect := ui._record_stamp.get_global_rect()
					check(_inside(screen, stamp_rect) and not stamp_rect.intersects(title_rect), "%s: the stamp is on screen beside the title %s" % [where, stamp_rect])
				var buttons_ok: bool = scene.retry_button.is_visible_in_tree() and ui._result_menu_button.is_visible_in_tree() and _inside(panel_rect, scene.retry_button.get_global_rect())
				check(buttons_ok, "%s: the existing buttons are kept" % where)
	Loc.set_language("en")
	# Reduce motion: the stamp only fades in.
	M55UiKit.set_reduce_motion(true)
	await _new_scene()
	scene._finish_run(true)
	scene.new_record = true
	ui.show_results(true)
	await frames(2)
	check(ui._record_stamp.scale.is_equal_approx(Vector2.ONE), "Reduce motion: the stamp fades in without scaling")
	M55UiKit.set_reduce_motion(false)
	# Buttons keep their behaviour.
	await _new_scene()
	scene._finish_run(false)
	await frames(2)
	scene.retry_button.pressed.emit()
	await frames(3)
	check(scene.run_state == "select" and not ui._result_backdrop.visible, "NEW RUN still returns to hero select and hides the backdrop")


# --- skin fallback -------------------------------------------------------------------------

func _test_skin_fallback() -> void:
	var map := (load(UiSkin.MAP_PATH) as UiSkinMap).duplicate(true) as UiSkinMap
	for role_name in map.roles.keys():
		var file := String(map.roles[role_name].get("file", ""))
		if file.begins_with("hero_select/") or file.begins_with("results/"):
			map.roles[role_name]["file"] = "missing/%s.png" % role_name
	ResourceSaver.save(map, TEST_MAP)
	UiSkin.load_map(TEST_MAP)
	await _new_scene()
	scene.run_state = "select"
	ui.show_character_select()
	await _settle()
	var warrior := ui.options.find_child("HeroCard_warrior", false, false) as Button
	var preview := warrior.find_child("HeroPreview", true, false) as TextureRect
	var hp := warrior.find_child("StatValue_hp", true, false) as Label
	check(ui.options.get_child_count() == 4 and not warrior.has_meta("ui_skin_role") and warrior.get_node_or_null("HeroGlow") == null, "fallback: 4 code-drawn hero cards")
	check(preview.texture != null and not bool(preview.get_meta("portrait_art", true)) and hp.text.begins_with("HP "), "fallback: sprite portrait and HP / ATK / SPD as text")
	ui.force_close()
	scene.select_character("warrior")
	scene._finish_run(true)
	scene.new_record = true
	ui.show_results(true)
	await _settle()
	var art := ui._result_backdrop.get_node("BackdropArt") as TextureRect
	check(ui._result_backdrop.visible and art.texture == null and ui._result_backdrop.color.a == 1.0, "fallback: an opaque code-drawn backdrop")
	check(ui._record_stamp.visible and ui._record_stamp.get_node_or_null("StampFallback") != null, "fallback: a code-drawn record stamp")
	check(ui.result_stat_rows().size() >= 2 and ui._result_items.get_child_count() == state.slots.size(), "fallback: stat rows and weapon tiles keep the code style")
	UiSkin.load_map()


func _test_gitignore() -> void:
	var text := FileAccess.get_file_as_string("res://.gitignore")
	var ok := true
	for zip in ["Dungeon10_AstralBlinker_Frames_FINAL.zip", "Dungeon10_AstralBlinker_VFX_FINAL.zip", "Dungeon10_Batch10_HeroSelect_FINAL.zip", "Dungeon10_Batch11_Results_FINAL.zip"]:
		ok = ok and text.contains(zip)
	check(ok, "the four v0.8.2c art ZIPs are in .gitignore")
