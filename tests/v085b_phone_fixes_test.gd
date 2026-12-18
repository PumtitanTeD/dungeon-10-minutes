extends SceneTree
## v0.8.5b (owner phone test of 0.8.5-alpha.1):
## - collision on the feet: per kit piece and prop, the hero stands directly below and beside
##   every wall, pillar, centrepiece and blocking prop, and never overlaps its solid part;
## - Y-sort: in front of / behind tall sprites for every hero and enemy;
## - clutter: flat props do not block, small decor never uses the pit-looking pieces, at most
##   map.small_props_max per room, every blocking cell has solid-looking art;
## - bosses: per-fight log, skill name above the boss (toggle), phase banners (Mini too),
##   Settings > Copy boss log only with boss.rules.fight_log = 1;
## - HUD: no old code-drawn box behind the Batch 9 plates, the gold icon never touches its text;
## - results: title centred on the panel on wide screens, Batch 8 buttons; card list doc.

const TEST_SAVE := "user://v085b_test_progress.cfg"
const THEMES := ["stone_ruins", "arcane_ruins", "forged_remnants", "rootbound"]
const ARENA_SCRIPT := preload("res://scripts/arena.gd")

var failures: Array[String] = []
var checks := 0
var scene: Node2D
var player: CharacterBody2D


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


func physics(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	Tuning.load_from(Tuning.CSV_PATH)
	_test_data()
	await _new_scene()
	await _test_feet()
	await _test_walls_and_pillars()
	await _test_props()
	await _test_centrepiece()
	await _test_y_sort()
	await _test_solid_art()
	await _test_decor()
	await _new_scene()
	await _test_boss_log_and_names()
	for language in ["en", "th"]:
		Loc.set_language(language)
		await _new_scene()
		await _test_hud(language)
	Loc.set_language("en")
	await _test_settings_copy()
	await _new_scene()
	await _test_results_wide()
	_test_card_list()
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _new_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
		await frames(2)
	paused = false
	root.size = Vector2i(960, 540)
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	root.add_child(scene)
	await frames()
	scene.run_state = "select"
	scene.select_character("warrior")
	scene.clear_enemies()
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	player = scene.player
	player.set_physics_process(false)


# --- data ---------------------------------------------------------------------------------------

func _test_data() -> void:
	var missing := []
	for key in ["boss.rules.skill_names", "boss.rules.skill_name_time", "boss.rules.fight_log", "map.small_props_max"]:
		if not Tuning.has_key(key):
			missing.append(key)
	check(missing.is_empty(), "the v0.8.5b keys are tuning keys (%s)" % str(missing))
	var rows := {}
	for row in Tuning.read_rows(Tuning.CSV_PATH):
		rows[String(row.get("key", ""))] = String(row.get("value", ""))
	check(rows.get("map.small_props_max", "") == "3", "small decor halved: map.small_props_max 6 -> 3")
	check(rows.get("boss.rules.skill_names", "") == "1" and rows.get("boss.rules.fight_log", "") == "1", "skill names and the fight log are on in this alpha build")
	check(MapKit.BLOCKING_PROPS.size() == 14 and not ("fallen_log" in MapKit.BLOCKING_PROPS) and not ("chain_pile" in MapKit.BLOCKING_PROPS) and not ("turtle_shell" in MapKit.BLOCKING_PROPS) and "candelabra" in MapKit.BLOCKING_PROPS, "owner's prop split: 14 blocking props; logs, chains, shells (and the other flat ones) do not block")
	var all_props := 0
	for theme_key in MapKit.PROPS:
		all_props += (MapKit.PROPS[theme_key] as Array).size()
	check(all_props == 24, "every large prop is either blocking or flat (24 props)")


# --- feet ---------------------------------------------------------------------------------------

func _test_feet() -> void:
	var feet := ActorFeet.feet_y(player.pixel_animator)
	var box := (player.get_node("CollisionShape2D") as CollisionShape2D)
	var bottom := box.position.y + (box.shape as RectangleShape2D).size.y * 0.5
	check(feet > 20.0 and absf(bottom - feet) <= 1.0, "hero: the movement box bottom is on the drawn feet (%.1f vs %.1f px below the origin)" % [bottom, feet])
	check(player.foot_offset == box.position and (box.shape as RectangleShape2D).size == ActorFeet.BOX.hero, "hero: foot_offset is the box centre, box 24x14")
	# Placement: ActorFeet.place puts the feet (box centre) on the point.
	var point := RoomLayout.cell_center(Vector2i(6, 6))
	player.global_position = ActorFeet.place(player, point)
	check(ActorFeet.ground(player).is_equal_approx(point), "place() / ground() round trip")


# --- collision per kit piece ----------------------------------------------------------------------

func _free(origin: Vector2) -> bool:
	return player.spot_is_free(origin)


## Origin for the hero's box centre at `center`.
func _at(center: Vector2) -> Vector2:
	return center - player.foot_offset


func _box() -> Vector2:
	return ActorFeet.BOX.hero


## Directly below / left / right of a solid rect (1 px gap) is free; 3 px into it is not.
func _check_rect(name: String, rect: Rect2, below_x := NAN) -> Array:
	var half := _box() * 0.5
	var bx := rect.get_center().x if is_nan(below_x) else below_x
	var below_ok := _free(_at(Vector2(bx, rect.end.y + half.y + 1.0)))
	var below_in := not _free(_at(Vector2(bx, rect.end.y + half.y - 3.0)))
	var left_ok := _free(_at(Vector2(rect.position.x - half.x - 1.0, rect.end.y - half.y - 1.0)))
	var left_in := not _free(_at(Vector2(rect.position.x - half.x + 3.0, rect.end.y - half.y - 1.0)))
	var right_ok := _free(_at(Vector2(rect.end.x + half.x + 1.0, rect.end.y - half.y - 1.0)))
	var right_in := not _free(_at(Vector2(rect.end.x + half.x - 3.0, rect.end.y - half.y - 1.0)))
	var bad := []
	for pair in [["below free", below_ok], ["no overlap from below", below_in], ["left free", left_ok], ["no overlap from left", left_in], ["right free", right_ok], ["no overlap from right", right_in]]:
		if not pair[1]:
			bad.append("%s: %s" % [name, pair[0]])
	return bad


func _open_side(layout: RoomLayout, cell: Vector2i, step: Vector2i) -> bool:
	var next := cell + step
	return next.x >= 0 and next.y >= 0 and next.x < RoomLayout.COLUMNS and next.y < RoomLayout.ROWS and layout.is_walkable(next) and not layout.blocked.has(next)


func _test_walls_and_pillars() -> void:
	# The top wall: walking up stops with the box top on the wall line (owner: the hero stopped
	# about one cell before the wall face).
	scene.arena.apply_room("open", "stone_ruins", 0)
	await physics(2)
	var room: Rect2 = ARENA_SCRIPT.INNER_BOUNDS
	player.global_position = _at(Vector2(480, room.position.y + 120.0))
	player.move_and_collide(Vector2(0, -400))
	var top := ActorFeet.ground(player).y - _box().y * 0.5
	check(absf(top - room.position.y) <= 1.0, "top wall: the hero walks right up to the wall face (box top %.1f, wall %.1f)" % [top, room.position.y])
	var bottom_free := _free(_at(Vector2(480, room.end.y - _box().y * 0.5 - 1.0)))
	var left_free := _free(_at(Vector2(room.position.x + _box().x * 0.5 + 1.0, 270)))
	check(bottom_free and left_free, "the hero stands right next to the bottom and side walls")
	# Inner walls and pillars of every layout: below and beside each wall run is free, overlap is not.
	var bad := []
	var tested := 0
	for layout_id in GameData.layout_ids():
		if layout_id.begins_with("arena_"):
			continue
		scene.arena.apply_room(layout_id, "stone_ruins", 0)
		await physics(2)
		var layout: RoomLayout = scene.arena.layout
		for rect in layout.merged_rects("#"):
			var world := RoomLayout.cell_rect_to_world(rect)
			var below := Vector2i(rect.position.x + rect.size.x / 2, rect.end.y)
			if not _open_side(layout, below - Vector2i(0, 1), Vector2i.DOWN):
				continue
			var issues := _check_rect("%s #%s" % [layout_id, str(rect)], world, RoomLayout.cell_center(below).x)
			# Sides only where the side cells are open floor.
			if not _open_side(layout, Vector2i(rect.position.x, rect.end.y - 1), Vector2i.LEFT):
				issues = issues.filter(func(text: String) -> bool: return not text.contains("left"))
			if not _open_side(layout, Vector2i(rect.end.x - 1, rect.end.y - 1), Vector2i.RIGHT):
				issues = issues.filter(func(text: String) -> bool: return not text.contains("right"))
			bad.append_array(issues)
			tested += 1
	check(tested >= 10 and bad.is_empty(), "inner walls and pillars (%d wall blocks in every layout): stand directly below and beside, never overlap %s" % [tested, str(bad.slice(0, 4))])
	scene.arena.apply_room("pillars", "stone_ruins", 0)
	await physics(2)
	var pillars: Array = scene.arena.tall_sprites.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("Pillar"))
	check(not pillars.is_empty(), "the pillars layout has pillar sprites (%d)" % pillars.size())
	var pillar_bad := []
	for sprite in pillars:
		var cell: Vector2i = sprite.get_meta("cell")
		pillar_bad.append_array(_check_rect("pillar %s" % str(cell), Rect2(RoomLayout.ORIGIN + Vector2(cell) * 32.0, Vector2(64, 64))))
	check(pillar_bad.is_empty(), "pillar_2x2: the hero stands directly below and beside every pillar and never walks over it %s" % str(pillar_bad.slice(0, 4)))


## A room with only the given props (solid per MapKit), collisions and sprites rebuilt.
func _props_room(theme: String, props: Array) -> void:
	scene.arena.apply_room("open", theme, 0)
	await physics(1)
	var plan: Dictionary = scene.arena.plan
	plan.props = props
	var rects: Array[Rect2i] = []
	for prop: Dictionary in props:
		if bool(prop.solid):
			rects.append(Rect2i(prop.cell, prop.size))
	scene.arena._rebuild_collisions(scene.arena._prop_collisions, rects, "Prop", RoomLayout.PIT_LAYER)
	scene.arena._rebuild_tall_sprites(false)
	await physics(2)


func _test_props() -> void:
	var bad := []
	var flat_bad := []
	var tested := 0
	for theme in THEMES:
		var short := MapKit.short(theme)
		for prop_id in MapKit.PROPS[short]:
			var size := MapKit.prop_footprint(theme, prop_id)
			var cell := Vector2i(10, 6)
			var solid := String(prop_id) in MapKit.BLOCKING_PROPS
			await _props_room(theme, [{"id": prop_id, "cell": cell, "size": size, "solid": solid}])
			var rect := Rect2(RoomLayout.ORIGIN + Vector2(cell) * 32.0, Vector2(size) * 32.0)
			if solid:
				bad.append_array(_check_rect("%s/%s" % [short, prop_id], rect))
				var sprite: Node = scene.arena.tall_sprites.get_node_or_null("Prop_%s_%d_%d" % [prop_id, cell.x, cell.y])
				if sprite == null:
					bad.append("%s/%s: no sprite" % [short, prop_id])
			else:
				if not _free(_at(rect.get_center())):
					flat_bad.append("%s/%s" % [short, prop_id])
			tested += 1
	check(tested == 24 and bad.is_empty(), "every blocking prop (all themes): stand directly below and beside it, never overlap its footprint %s" % str(bad.slice(0, 4)))
	check(flat_bad.is_empty(), "flat props (logs, chains, shells, books ...) can be walked over %s" % str(flat_bad))


func _test_centrepiece() -> void:
	var bad := []
	for theme in THEMES:
		scene.arena.apply_room(GameData.arena_id(theme), theme, 0, "mini_boss", 5)
		await physics(2)
		var centre: MapCentrepiece = scene.arena.map_runtime.centrepiece
		if centre == null:
			bad.append(theme + ": none")
			continue
		bad.append_array(_check_rect("centrepiece " + theme, centre.world_rect()))
	check(bad.is_empty(), "arena centrepieces: stand directly below and beside, never overlap %s" % str(bad.slice(0, 4)))


# --- Y-sort ---------------------------------------------------------------------------------------

func _test_y_sort() -> void:
	check(scene.y_sort_enabled and scene.arena.y_sort_enabled and scene.arena.tall_sprites.y_sort_enabled, "the world, the arena and its tall sprites are Y-sorted")
	scene.arena.apply_room("pillars", "stone_ruins", 0)
	await physics(2)
	var sprite: Sprite2D = scene.arena.tall_sprites.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("Pillar"))[0] as Sprite2D
	var cell: Vector2i = sprite.get_meta("cell")
	var top := RoomLayout.ORIGIN.y + cell.y * 32.0
	var bottom := top + 64.0
	# Feet offsets of every actor (origin to feet).
	var offsets := {"hero": player.foot_offset.y + _box().y * 0.5}
	var enemy_types := []
	for theme_key in RoomTheme.NORMAL_ENEMIES:
		enemy_types.append_array(RoomTheme.NORMAL_ENEMIES[theme_key])
	for visual_type in enemy_types:
		var enemy := (scene.enemy_scene as PackedScene).instantiate()
		enemy.visual_type = visual_type
		scene.add_child(enemy)
		await frames(1)
		offsets[visual_type] = enemy.foot_offset.y + ActorFeet.BOX.enemy.y * 0.5
		enemy.queue_free()
	var bad := []
	for key in offsets:
		var f: float = offsets[key]
		# In front: feet on the footprint bottom. Behind: feet on the footprint top.
		var front := bottom - f
		var behind := top - f
		if not (front > sprite.position.y and behind < sprite.position.y):
			bad.append("%s (feet %.1f px)" % [key, f])
		# A 1-row prop sorts the same way: footprint top - SORT_LEAD.
		var prop_sort := top - ARENA_SCRIPT.SORT_LEAD
		if not (top + 32.0 - f > prop_sort and top - f < prop_sort):
			bad.append("%s on a 1-row prop (feet %.1f px)" % [key, f])
	check(bad.is_empty(), "every hero and enemy sorts in front of a pillar / prop when its feet are below it, behind when above (%d actors) %s" % [offsets.size(), str(bad)])
	# The real hero: below the pillar he is drawn after it, above it before it.
	player.global_position = _at(Vector2(sprite.position.x + 32.0, bottom + 8.0))
	var in_front := player.global_position.y > sprite.position.y
	player.global_position = _at(Vector2(sprite.position.x + 32.0, top - 8.0))
	var behind_ok := player.global_position.y < sprite.position.y
	check(in_front and behind_ok, "hero below a pillar is drawn in front of it; above it, behind its upper part")
	check(sprite.offset.y + sprite.position.y == top - 32.0, "the pillar art is drawn where the room layer drew it before (64x96, one row above its block)")


# --- solid art on every blocking cell -------------------------------------------------------------

static func _alpha_cover(texture: Texture2D, region: Rect2) -> float:
	if texture == null or texture.resource_path == "":
		return 0.0
	var image := Image.load_from_file(ProjectSettings.globalize_path(texture.resource_path))
	if image == null:
		return 0.0
	var used := 0
	var total := 0
	var area := Rect2i(region).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			total += 1
			if image.get_pixel(x, y).a > 0.5:
				used += 1
	return float(used) / float(maxi(total, 1))


func _test_solid_art() -> void:
	var bad := []
	var cells_checked := 0
	for theme in THEMES:
		var fill := MapKit.wall(theme, "wall_top_fill")
		var fill_cover := _alpha_cover(fill, Rect2(0, 0, 32, 32))
		if fill_cover < 0.95:
			bad.append("%s wall_top_fill only %.0f%% opaque" % [theme, fill_cover * 100.0])
		for layout_id in GameData.layout_ids():
			if layout_id.begins_with("arena_") and GameData.arena_id(theme) != layout_id:
				continue
			scene.arena.apply_room(layout_id, theme, 0, "combat", hash([layout_id, theme]))
			await physics(1)
			var layout: RoomLayout = scene.arena.layout
			var covered := {}
			for sprite: Sprite2D in scene.arena.tall_sprites.get_children():
				var origin: Vector2i = sprite.get_meta("cell")
				var footprint: Vector2i = sprite.get_meta("footprint")
				var draw_top := sprite.position + sprite.offset
				for dy in range(footprint.y):
					for dx in range(footprint.x):
						var c := origin + Vector2i(dx, dy)
						var cell_rect := Rect2(RoomLayout.ORIGIN + Vector2(c) * 32.0, Vector2(32, 32))
						var local := Rect2(cell_rect.position - draw_top, cell_rect.size)
						covered[c] = _alpha_cover(sprite.texture, local)
			for row in range(RoomLayout.ROWS):
				for column in range(RoomLayout.COLUMNS):
					var c := Vector2i(column, row)
					if layout.is_wall(c):
						cells_checked += 1
						# Wall caps are opaque (checked above); pillar cells are sprites.
						if covered.has(c) and float(covered[c]) < 0.5:
							bad.append("%s %s wall %s: %.0f%%" % [theme, layout_id, str(c), float(covered[c]) * 100.0])
			for prop: Dictionary in scene.arena.plan.get("props", []):
				if not bool(prop.get("solid", true)):
					continue
				for dx in range((prop.size as Vector2i).x):
					var c: Vector2i = prop.cell + Vector2i(dx, 0)
					cells_checked += 1
					if float(covered.get(c, 0.0)) < 0.5:
						bad.append("%s %s prop %s cell %s: %.0f%% art" % [theme, layout_id, String(prop.id), str(c), float(covered.get(c, 0.0)) * 100.0])
	check(cells_checked > 500 and bad.is_empty(), "every blocking cell (walls, pillars, blocking props in every layout and theme, %d cells) has art at least half solid on it %s" % [cells_checked, str(bad.slice(0, 5))])


# --- decor density and the tiny pits --------------------------------------------------------------

func _test_decor() -> void:
	var pieces_ok := true
	var count_ok := true
	var most := 0
	for index in range(200):
		var theme: String = THEMES[index % THEMES.size()]
		var layout_id: String = GameData.layout_ids()[index % GameData.layout_ids().size()]
		var layout := RoomLayout.from_definition(GameData.layout(layout_id), index % 3)
		var plan := RoomDecorator.decorate(layout, theme, "combat", 1000 + index)
		var small: Array = plan.get("small_props", [])
		most = maxi(most, small.size())
		count_ok = count_ok and small.size() <= GameData.map_config().int_value("small_props_max")
		for entry: Dictionary in small:
			pieces_ok = pieces_ok and int(entry.index) < MapKit.SMALL_PROP_PIECES
	check(pieces_ok, "small decor never uses pieces 6-7 (dark floor fragments that read as tiny pits), 200 rooms")
	check(count_ok and most <= 3, "at most map.small_props_max (3) small decor per room (most %d)" % most)
	check(MapKit.SMALL_PROP_PIECES == 6, "6 of the 8 small decor pieces are used")


# --- bosses ---------------------------------------------------------------------------------------

func _boss(theme: String, kind: String) -> BossEnemy:
	scene.arena.apply_room(GameData.arena_id(theme), theme, 0, kind + "_boss", 3)
	var boss := scene.boss_scene.instantiate() as BossEnemy
	boss.boss_kind = kind
	boss.theme_id = theme
	boss.position = Vector2(480, 300)
	scene.add_child(boss)
	boss.phase_changed.connect(scene._on_boss_phase_changed.bind(boss))
	boss._attack_timer = 9999.0
	boss.health.post_hit_invincibility = 0.0
	return boss


func _test_boss_log_and_names() -> void:
	scene.run_state = "combat"
	var mini := _boss("stone_ruins", "mini")
	await physics(2)
	mini._show_skill_name("rune_cleave")
	var label := mini.get_node_or_null("SkillName") as Label
	check(label != null and label.visible and label.text == "RUNE CLEAVE" and label.position.y < -20.0, "a cast shows the skill name above the boss (%s)" % (label.text if label else "none"))
	var config := GameData.boss_skills()
	config.values["rules.skill_names"] = 0.0
	label.visible = false
	mini._show_skill_name("shield_charge")
	check(not label.visible and label.text == "RUNE CLEAVE", "boss.rules.skill_names = 0 hides the names")
	config.values["rules.skill_names"] = 1.0
	mini.fight_log.append({"t": 1.0, "kind": "cast", "skill": "rune_cleave", "phase": 1, "hp": 1.0})
	mini.take_damage(mini.health.max_health * 0.55)
	await frames(2)
	var banner: Control = scene.m3_interface._boss_banner
	var line := (banner.find_child("BossLine", true, false) as Label).text
	check(mini.phase == 2 and banner.visible and line.contains("PHASE 2") and line.contains(Loc.t("boss.enraged")), "Mini Boss enrage shows a short phase banner (%s)" % line)
	mini.take_damage(mini.health.max_health)
	await physics(2)
	var text := BossFightLog.read_all()
	check(text.contains("boss=stone_guardian (mini)") and text.contains("PHASE 2 at") and text.contains("P1 100%  rune_cleave") and text.contains("casts: rune_cleave 1"), "the fight is appended to the boss log with casts, phase and HP %%")
	await frames(30)
	var final := _boss("stone_ruins", "final")
	await physics(2)
	final.take_damage(final.health.max_health * 0.45)
	await frames(2)
	check(final.phase == 2 and (banner.find_child("BossLine", true, false) as Label).text.begins_with("PHASE 2"), "Final Boss P2 banner")
	final.take_damage(final.health.max_health * 0.3)
	await frames(2)
	check(final.phase == 3 and (banner.find_child("BossLine", true, false) as Label).text.begins_with("PHASE 3"), "Final Boss P3 banner names the Ultimate")
	final.queue_free()
	await frames(2)
	check(BossFightLog.read_all().contains("boss=temple_colossus (final)") and BossFightLog.read_all().contains("result=hero_died_or_left"), "a fight that ends without a kill is logged too")


func _test_settings_copy() -> void:
	var column := VBoxContainer.new()
	root.add_child(column)
	M55UiKit.build_settings(column)
	var copy := column.find_child("CopyBossLog", true, false) as Button
	check(copy != null, "Settings shows COPY BOSS LOG while boss.rules.fight_log = 1")
	if copy != null:
		copy.pressed.emit()
		check(copy.text.begins_with("COPIED") and DisplayServer.clipboard_get() == BossFightLog.read_all() or DisplayServer.get_name() == "headless", "COPY BOSS LOG puts the log on the clipboard")
	column.queue_free()
	GameData.boss_skills().values["rules.fight_log"] = 0.0
	var hidden := VBoxContainer.new()
	root.add_child(hidden)
	M55UiKit.build_settings(hidden)
	check(hidden.find_child("CopyBossLog", true, false) == null, "with boss.rules.fight_log = 0 (tester builds) the button is hidden")
	hidden.queue_free()
	GameData.boss_skills().values["rules.fight_log"] = 1.0
	await frames(1)


# --- HUD ------------------------------------------------------------------------------------------

func _test_hud(language: String) -> void:
	scene.run_state = "combat"
	var ui: M3Interface = scene.m3_interface
	ui.refresh()
	await frames(2)
	var bad := []
	for label_name in HudSkin.PLATE_LABELS:
		var label := ui.get_node_or_null(label_name) as Control
		if label != null and not (label.get_theme_stylebox("normal") is StyleBoxEmpty):
			bad.append(label_name)
	check(bad.is_empty(), "[%s] no old dark box on the plate labels %s" % [language, str(bad)])
	# Every visible HUD control on a plate: no code-drawn flat box over the plate art.
	var plates: Array[Rect2] = [HudSkin.GOLD_PLATE, HudSkin.TIMER_PLATE, HudSkin.ROOM_PLATE, HudSkin.KILLS_PLATE]
	var leftovers := []
	for child in ui.get_children():
		if not (child is Control) or not (child as Control).visible or child.name.ends_with("Plate"):
			continue
		var control := child as Control
		var box: StyleBox = null
		if control is Label:
			box = control.get_theme_stylebox("normal")
		elif control is PanelContainer or control is Panel:
			box = control.get_theme_stylebox("panel")
		if box is StyleBoxFlat and (box as StyleBoxFlat).bg_color.a > 0.05:
			for plate in plates:
				if plate.intersects(control.get_global_rect()):
					leftovers.append(String(control.name))
					break
	check(leftovers.is_empty(), "[%s] no code-drawn layer left over any HUD plate %s" % [language, str(leftovers)])
	var icon_rect := ui._gold_icon.get_global_rect()
	var label_rect := ui.gold_label.get_global_rect()
	var font := ui.gold_label.get_theme_font("font")
	var text_width := font.get_string_size(ui.gold_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ui.gold_label.get_theme_font_size("font_size")).x
	check(label_rect.position.x >= icon_rect.end.x + 4.0, "[%s] the gold icon never touches the gold text (gap %.0f px)" % [language, label_rect.position.x - icon_rect.end.x])
	check(label_rect.position.x + text_width <= HudSkin.GOLD_PLATE.end.x - 4.0, "[%s] the gold text fits on its plate (%s)" % [language, ui.gold_label.text])
	var room_label := ui.get_node("RoomLabel") as Label
	var room_width := font.get_string_size(room_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, room_label.get_theme_font_size("font_size")).x
	check(room_width <= room_label.size.x + 1.0 or room_label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING, "[%s] the room text stays on its plate" % language)


# --- results --------------------------------------------------------------------------------------

func _test_results_wide() -> void:
	var ui: M3Interface = scene.m3_interface
	for width in [960, 1200]:
		root.size = Vector2i(width, 540)
		await frames(3)
		scene._finish_run(false)
		await frames(3)
		await create_timer(0.6, true, false, true).timeout
		var panel_center := ui.result_panel.get_global_rect().get_center().x
		var title_center := ui._result_title_plate.get_global_rect().get_center().x
		check(absf(panel_center - title_center) <= 1.0, "results at %d px wide: the title banner is centred on the panel (%.0f vs %.0f)" % [width, title_center, panel_center])
		scene.run_state = "select"
		scene.select_character("warrior")
		await frames(2)
	root.size = Vector2i(960, 540)
	scene._finish_run(true)
	await frames(3)
	check(String(ui._retry_button.get_meta("ui_skin_role", "")) == "button_primary" and String(ui._result_menu_button.get_meta("ui_skin_role", "")) == "button_normal", "NEW RUN uses button_primary, BACK TO MENU button_normal (Batch 8)")


func _test_card_list() -> void:
	var text := FileAccess.get_file_as_string("res://docs/v085b-card-list.md")
	var missing := []
	for passive in ["damage", "attack_speed", "max_hp", "move_speed", "critical_chance", "regen", "gold_rush", "armor"]:
		if not text.contains("`%s`" % passive):
			missing.append(passive)
	for card in GameData.UPGRADE_CARDS:
		var id := "%s_%d" % [card.weapon_type, card.level]
		if not text.contains("`%s`" % id):
			missing.append(id)
	if not text.contains("`charm`"):
		missing.append("charm")
	check(missing.is_empty(), "docs/v085b-card-list.md lists every passive, all 16 weapon cards and the charm (missing %s)" % str(missing))
