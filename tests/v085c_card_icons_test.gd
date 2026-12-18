extends SceneTree
## v0.8.5c Batch 14 card icons: every passive, weapon upgrade card, the charm and the flask
## resolve to their new icon (assets/ui/skin/cards) on the level-up cards, the shop, the Shrine
## and the Boss Rush pick; the old icons stay as the fallback; nearest filtering.

const TEST_SAVE := "user://v085c_test_progress.cfg"
const PASSIVES := ["damage", "attack_speed", "max_hp", "move_speed", "critical_chance", "regen", "gold_rush", "armor"]
const WEAPONS := ["sword", "bow", "staff", "whip"]

var failures: Array[String] = []
var checks := 0
var scene: Node2D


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


func card_file(icon_name: String) -> String:
	return UiIcons.CARD_DIR + icon_name + ".png"


func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	MetaProgress.use_path_for_test(TEST_SAVE)
	MetaProgress.mark_intro_seen()
	Loc.set_language("en")
	_test_files()
	_test_lookup()
	scene = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	scene.auto_spawn = false
	scene._skip_room_fade = true
	root.add_child(scene)
	await frames(3)
	scene.run_state = "select"
	scene.select_character("warrior")
	await frames(3)
	scene.clear_enemies()
	await _test_level_up()
	await _test_shop()
	await _test_shrine_and_rush()
	await _test_fallback()
	UiIcons.card_dir = UiIcons.CARD_DIR
	UiIcons.clear_cache()
	scene.queue_free()
	await frames(2)
	print("RESULT: ", checks - failures.size(), " passed, ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)


func _test_files() -> void:
	var names: Array[String] = []
	for passive_id in PASSIVES:
		names.append(UiIcons.passive_name(passive_id))
	for weapon in WEAPONS:
		for level in range(2, 6):
			names.append(UiIcons.card_name(weapon, level))
	names.append_array([UiIcons.CHARM, UiIcons.FLASK])
	var bad: Array[String] = []
	for icon_name in names:
		var texture := load(card_file(icon_name)) as Texture2D
		if texture == null or texture.get_size() != Vector2(96, 96):
			bad.append(icon_name)
	check(names.size() == 26 and bad.is_empty(), "26 Batch 14 icons load at 96x96 from assets/ui/skin/cards %s" % str(bad))


func _test_lookup() -> void:
	var bad: Array[String] = []
	for passive_id in PASSIVES:
		var icon_name := UiIcons.passive_name(passive_id)
		if UiIcons.path(icon_name) != card_file(icon_name) or UiIcons.texture(icon_name).resource_path != card_file(icon_name):
			bad.append(passive_id)
	check(bad.is_empty(), "all 8 passive ids resolve to their Batch 14 icon %s" % str(bad))
	bad.clear()
	for weapon in WEAPONS:
		for level in range(2, 6):
			var texture := UiIcons.card_texture(weapon, level)
			if texture == null or texture.resource_path != card_file("card_%s_%d" % [weapon, level]):
				bad.append("%s_%d" % [weapon, level])
	check(bad.is_empty(), "all 16 weapon upgrade cards resolve to card_<weapon>_<n> %s" % str(bad))
	check(UiIcons.texture(UiIcons.CHARM).resource_path == card_file("charm") and UiIcons.texture(UiIcons.FLASK).resource_path == card_file("flask"), "charm and flask resolve to their Batch 14 icons")
	check(UiIcons.card_texture("sword", 1) == null and UiIcons.card_texture("vinelash_bow", 2) == null, "no card icon for Lv1 or fused weapons (weapon icon is used)")
	check(UiIcons.path(UiIcons.GOLD) == UiIcons.DIR + "reward_gold.png" and UiIcons.path(UiIcons.HEAL) == UiIcons.DIR + "reward_heal.png", "icons without a Batch 14 file keep their old path")
	check(UiIcons.bb(UiIcons.passive_name("damage")).contains(card_file("passive_damage")), "inline text icons use the same lookup")


func _level_up_choices() -> void:
	var state: M3RunState = scene.progression
	state.card_choices.clear()
	state.card_choices.append({"kind": "upgrade", "type": "bow", "level": 3})
	state.card_choices.append({"kind": "passive", "type": "critical_chance", "level": 0})
	state.card_choices.append({"kind": "upgrade", "type": "whip", "level": 5})
	state.card_picks = 1
	state.pending_levels = 0
	scene.m3_interface.show_card_choices()
	await frames(2)


func _card_texture(index: int, node_name: String) -> TextureRect:
	var card: Node = scene.m3_interface.find_child("Card_%d" % index, true, false)
	return card.find_child(node_name, true, false) as TextureRect if card != null else null


func _test_level_up() -> void:
	await _level_up_choices()
	var bow := _card_texture(0, "WeaponIcon")
	var passive := _card_texture(1, "PassiveIcon")
	var whip := _card_texture(2, "WeaponIcon")
	check(bow != null and bow.texture.resource_path == card_file("card_bow_3"), "Bow Lv3 upgrade card shows card_bow_3")
	check(whip != null and whip.texture.resource_path == card_file("card_whip_5"), "Vine Whip Lv5 upgrade card shows card_whip_5")
	check(passive != null and passive.texture.resource_path == card_file("passive_critical"), "Critical chance level-up card shows the Batch 14 passive icon")
	check(bow != null and bow.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and passive.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "card icons use nearest filtering")
	scene.m3_interface.force_close()
	await frames(1)


func _test_shop() -> void:
	var state: M3RunState = scene.progression
	state.gold = 999
	state.shop_offers.clear()
	state.shop_offers.append({"id": 901, "kind": "upgrade", "type": "sword", "price": 10, "sold": false})
	state.shop_offers.append({"id": 902, "kind": "passive", "type": "armor", "price": 10, "sold": false})
	state.shop_offers.append({"id": 903, "kind": "flask", "type": "flask", "price": 10, "sold": false})
	state.shop_offers.append({"id": 904, "kind": "special", "type": "charm", "price": 10, "sold": false})
	scene.run_state = "cleared"
	state.pending_interaction = "shop"
	scene.m3_interface.show_shop()
	await frames(2)
	var expected := {901: "card_sword_%d" % (state.weapon_level("sword") + 1), 902: "passive_armor", 903: "flask", 904: "charm"}
	var bad: Array[String] = []
	for offer_id: int in expected:
		var card: Node = scene.m3_interface.find_child("ShopCard_%d" % offer_id, true, false)
		var icon := card.find_child("OfferIcon", true, false) as TextureRect if card != null else null
		if icon == null or icon.texture == null or icon.texture.resource_path != card_file(String(expected[offer_id])) or icon.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			bad.append(String(expected[offer_id]))
	check(bad.is_empty(), "shop: upgrade card, passive, flask and Fortune Charm show their Batch 14 icons %s" % str(bad))
	scene.m3_interface.force_close()
	await frames(1)


func _test_shrine_and_rush() -> void:
	scene.progression.shrine_pending = true
	scene.m3_interface.show_shrine()
	await frames(2)
	var bad: Array[String] = []
	for blessing_id in FeedbackConfig.BLESSINGS:
		var card: Node = scene.m3_interface.find_child("Blessing_" + blessing_id, true, false)
		var icon := card.find_child("Icon_" + UiIcons.passive_name(blessing_id), true, false) as TextureRect if card != null else null
		if icon == null or icon.texture.resource_path != card_file(UiIcons.passive_name(blessing_id)):
			bad.append(blessing_id)
	check(bad.is_empty(), "Shrine blessings show the Batch 14 passive icons %s" % str(bad))
	scene.m3_interface.force_close()
	await frames(1)
	scene.m3_interface.show_rush_pick()
	await frames(2)
	var heal := scene.m3_interface.find_child("RushHealButton", true, false) as Button
	check(heal != null and heal.icon != null and heal.icon.resource_path == card_file("flask") and heal.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Boss Rush heal pick shows the flask icon")
	scene.m3_interface.force_close()
	await frames(1)
	scene.m3_interface.show_rest()
	await frames(2)
	var rest_heal := scene.m3_interface.find_child("RestHealButton", true, false) as Button
	check(rest_heal != null and rest_heal.icon != null and rest_heal.icon.resource_path == card_file("flask"), "Rest heal button shows the flask icon (owner, alpha.3)")
	scene.m3_interface.force_close()
	await frames(1)


func _test_fallback() -> void:
	UiIcons.card_dir = "res://assets/ui/skin/missing_cards/"
	UiIcons.clear_cache()
	check(UiIcons.texture(UiIcons.passive_name("damage")).resource_path == UiIcons.DIR + "passive_damage.png", "fallback: passive icon uses the old Batch 4 file")
	check(UiIcons.texture(UiIcons.passive_name("armor")).resource_path == UiIcons.DIR + "passive_armor.png", "fallback: Training Hall passive uses the old Batch 6 file")
	check(UiIcons.texture(UiIcons.CHARM).resource_path == UiIcons.DIR + "reward_gold.png" and UiIcons.texture(UiIcons.FLASK).resource_path == UiIcons.DIR + "reward_heal.png", "fallback: charm uses reward_gold, flask uses reward_heal")
	check(UiIcons.card_texture("bow", 3) == null, "fallback: no card icon without the Batch 14 file")
	await _level_up_choices()
	var bow := _card_texture(0, "WeaponIcon")
	check(bow != null and bow.texture == scene.m3_interface._icon_for("bow") and not bow.has_meta("card_icon"), "fallback: upgrade card shows the plain weapon icon")
	scene.m3_interface.force_close()
	await frames(1)
