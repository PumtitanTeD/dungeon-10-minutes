class_name RunWarmup
extends RefCounted
## v0.8.3b: removes the first-spawn hitch. Every actor frame set (heroes, enemies, bosses) and the
## boss / astral effect frames load in the background (ResourceLoader threaded loading), started
## from the main menu. Run start and room transitions wait only for what the next room needs,
## behind the black fade (the loading indicator shows after LOADING_DELAY seconds).

const LOADING_DELAY := 0.5
const BOSS_FX_THEMES := {"stone_ruins": "stone/", "arcane_ruins": "arcane/", "forged_remnants": "forged/", "rootbound": "root/"}

## Loaded effect textures are held here so the resource cache keeps them.
static var _held: Dictionary = {}
static var _requested: Dictionary = {}
static var started_msec := -1
## Headless runs (test suites) load what they need at once instead of waiting behind the fade.
static var wait_enabled := DisplayServer.get_name() != "headless"
## v0.8.4 map art (small PNGs): threaded loads like the actors, at most MAP_IN_FLIGHT at a time,
## the next room's theme first (pump). Finished files go into the MapKit cache. The main thread
## never loads a map texture while the warm-up runs (no double loads).
const MAP_IN_FLIGHT := 1
static var _map_themes: Array = []
static var _map_queue: Array[String] = []
static var _map_flight: Array[String] = []
static var _pump_node: Node


## Every actor the game can show, heroes first, then normal enemies, then bosses.
static func all_actors() -> Array[String]:
	var result: Array[String] = ["warrior", "archer", "vine_warden", "astral_blinker"]
	for theme in RoomTheme.IDS:
		for actor in RoomTheme.NORMAL_ENEMIES[String(theme)]:
			result.append(String(actor))
	for theme in RoomTheme.IDS:
		result.append(RoomTheme.boss(String(theme), false))
		result.append(RoomTheme.boss(String(theme), true))
	return result


## Effect frame paths per room theme (boss skills) or hero (astral effects).
static func effect_paths(key: String) -> Array[String]:
	var result: Array[String] = []
	if BOSS_FX_THEMES.has(key):
		var prefix: String = BOSS_FX_THEMES[key]
		for kind in BossFx.KINDS:
			if String(kind).begins_with(prefix):
				for index in range(int(BossFx.KINDS[kind][0])):
					result.append(BossFx.FOLDER + "%s/%02d.png" % [kind, index])
	elif key == "astral_blinker":
		for kind in AstralFx.KINDS:
			for index in range(int(AstralFx.KINDS[kind].count)):
				result.append(AstralFx.FOLDER + "%s_%02d.png" % [kind, index])
	return result


## Starts background loading of everything (safe to call many times).
static func start() -> void:
	if not wait_enabled:
		return
	if started_msec < 0:
		started_msec = Time.get_ticks_msec()
	PixelAnimator.request_preload(all_actors())
	for key in BOSS_FX_THEMES.keys() + ["astral_blinker"]:
		for path in effect_paths(String(key)):
			if _requested.has(path) or not ResourceLoader.exists(path):
				continue
			_requested[path] = true
			ResourceLoader.load_threaded_request(path, "", true)
	# v0.8.4 map art for every theme, a few files per frame (pump).
	if _map_themes.is_empty() and _map_queue.is_empty():
		_map_themes = theme_list()
	_ensure_pump()


## What a room needs before it is entered: the hero, its theme's enemies, the boss and its effects.
static func needs_for_room(room: Dictionary, hero_actor: String) -> Dictionary:
	var theme := String(room.get("theme", "stone_ruins"))
	var actors: Array[String] = [hero_actor]
	for actor in RoomTheme.NORMAL_ENEMIES.get(theme, []):
		actors.append(String(actor))
	var effects: Array[String] = []
	var type := String(room.get("type", ""))
	if type in DungeonGenerator.BOSS_ROOM_TYPES:
		actors.append(RoomTheme.boss(theme, type == DungeonGenerator.ROOM_FINAL_BOSS))
		effects = effect_paths(theme)
		# Bosses summon Sporelings (v0.8.3) in any theme.
		actors.append("sporeling")
	if hero_actor == "astral_blinker":
		effects.append_array(effect_paths(hero_actor))
	# v0.8.4: the room's map art (moved to the front of the load queue).
	var map_paths := MapKit.theme_paths(theme)
	if wait_enabled:
		_map_themes.erase(theme)
		_queue_map(map_paths, true)
	return {"actors": actors, "effects": effects, "map": map_paths}


## Theme ids as Strings (RoomTheme.IDS holds StringNames; erase() needs the same type).
static func theme_list() -> Array:
	var result: Array = []
	for theme in RoomTheme.IDS:
		result.append(String(theme))
	return result


static func _queue_map(paths: Array[String], first := false) -> void:
	var fresh: Array[String] = []
	for path in paths:
		if MapKit.is_loaded(path) or _map_flight.has(path):
			continue
		if first:
			_map_queue.erase(path)
		elif _map_queue.has(path):
			continue
		fresh.append(path)
	if first:
		fresh.append_array(_map_queue)
		_map_queue = fresh
	else:
		_map_queue.append_array(fresh)


## Collects finished map loads and starts new ones (at most MAP_IN_FLIGHT at a time).
static func pump() -> void:
	var still: Array[String] = []
	for path in _map_flight:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			still.append(path)
		else:
			MapKit.store(path, ResourceLoader.load_threaded_get(path) as Texture2D if status == ResourceLoader.THREAD_LOAD_LOADED else null)
	_map_flight = still
	if _map_queue.is_empty() and not _map_themes.is_empty():
		_queue_map(MapKit.theme_paths(String(_map_themes.pop_front())))
	while _map_flight.size() < MAP_IN_FLIGHT and not _map_queue.is_empty():
		var path: String = _map_queue.pop_front()
		if MapKit.is_loaded(path):
			continue
		if not ResourceLoader.exists(path):
			MapKit.store(path, null)
			continue
		_requested[path] = true
		ResourceLoader.load_threaded_request(path, "", false)
		_map_flight.append(path)


static func pump_done() -> bool:
	return _map_queue.is_empty() and _map_themes.is_empty() and _map_flight.is_empty()


## A map texture now: from the warm-up when it is loading there, else a plain load.
static func map_texture(path: String) -> Texture2D:
	if _map_flight.has(path):
		_map_flight.erase(path)
		return ResourceLoader.load_threaded_get(path) as Texture2D
	if _map_queue.has(path):
		_map_queue.erase(path)
	return load(path) as Texture2D


## A small node that calls pump() every frame until every map file is loaded.
static func _ensure_pump() -> void:
	if _pump_node != null and is_instance_valid(_pump_node):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_pump_node = WarmupPump.new()
	_pump_node.name = "RunWarmupPump"
	tree.root.add_child.call_deferred(_pump_node)


class WarmupPump:
	extends Node

	func _process(_delta: float) -> void:
		RunWarmup.pump()
		if RunWarmup.pump_done():
			queue_free()


## True when everything in `needs` is in memory. Never blocks; collects finished loads.
static func is_ready(needs: Dictionary) -> bool:
	var ready := true
	for actor in needs.get("actors", []):
		ready = PixelAnimator.is_preloaded(String(actor)) and ready
	for path in needs.get("effects", []):
		ready = _effect_ready(String(path)) and ready
	for path in needs.get("map", []):
		# Only files the warm-up is still loading are waited for; others load on demand.
		ready = ready and (MapKit.is_loaded(String(path)) or not (_map_queue.has(path) or _map_flight.has(path)))
	return ready


static func _effect_ready(path: String) -> bool:
	if _held.has(path) or not _requested.has(path):
		return true
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_held[path] = ResourceLoader.load_threaded_get(path)
	return true


## Loads one effect texture, taking it from the background load when one was started (a plain
## load() of a path that is still loading in the background can come back empty).
static func fetch(path: String) -> Resource:
	if _held.has(path):
		return _held[path]
	if _requested.has(path) and ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
		var resource := ResourceLoader.load_threaded_get(path)
		if resource != null:
			_held[path] = resource
			return resource
	return load(path)


## Finishes `needs` on the calling thread (blocking). Used where waiting is not possible.
static func finish_now(needs: Dictionary) -> void:
	for actor in needs.get("actors", []):
		var path := String(PixelAnimator.PRODUCTION_FRAMES.get(String(actor), ""))
		if path != "" and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)
		PixelAnimator.is_preloaded(String(actor))
	for path in needs.get("effects", []):
		if _requested.has(path) and not _held.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_held[path] = ResourceLoader.load_threaded_get(path)
	for path in needs.get("map", []):
		MapKit.tex(String(path))


## Pre-fills the enemy pool with fresh (never used) enemies and builds one boss once, so the first
## spawn of a room does not pay for the first instancing. Runs at hero select.
static func prefill(enemy_scene: PackedScene, boss_scene: PackedScene, count := 12) -> void:
	if enemy_scene != null:
		for index in range(maxi(0, count - NodePool.size("enemy"))):
			NodePool.give("enemy", enemy_scene.instantiate())
	if boss_scene != null:
		boss_scene.instantiate().free()


## Draws the additive material and the hit-flash shader once, almost invisible, so their GPU
## programs exist before combat. Frees itself after two frames.
static func warm_draw(parent: Node) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var holder := Node2D.new()
	holder.name = "WarmupDraw"
	holder.z_index = -4096
	parent.add_child(holder)
	var pixel := ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGBA8))
	for material in [CanvasItemMaterial.new(), CombatFeel.flash_material()]:
		if material is CanvasItemMaterial:
			(material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		var sprite := Sprite2D.new()
		sprite.texture = pixel
		sprite.material = material
		sprite.self_modulate = Color(1, 1, 1, 0.004)
		holder.add_child(sprite)
	var tree := parent.get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(holder):
		holder.queue_free()
