class_name MapLighting
extends Node2D
## v0.8.4 lighting and ambient (spec A2, A3).
## Lighting on (Settings -> Lighting): CanvasModulate darkens the room to map.dark.<theme> and
## PointLight2D lights (light_glow texture) sit on lit torches, the exit gate, glowing props,
## lava, crystals and mushrooms, plus a soft hero light; at most map.lights_cap lights in a room
## (the hero light counts). Lighting off: a flat, lighter modulate and no lights.
## Ambient: one particle layer per theme (dust, sparkle, ember, firefly) and a slow fog. Both are
## hidden with Combat effects off; with Reduce motion the particles hide and the fog stops.

const PARTICLE := {"stone": "dust", "arcane": "sparkle", "forged": "ember", "root": "firefly"}
const OFF_LIGHTEN := 0.6

## Settings -> Lighting (user://menu_settings.cfg [visuals] lighting). Weak phones turn it off.
static var lighting_enabled := true
## Readability: these stay at full brightness under the room darkening (unshaded material):
## boss telegraphs, enemy shots and traps, spawn markers, pickups, damage numbers.
const BRIGHT_GROUPS := ["boss_hazards", "enemy_projectiles", "enemy_traps", "spawn_markers", "room_pickups", "combat_numbers"]
static var _bright: CanvasItemMaterial


static func bright_material() -> CanvasItemMaterial:
	if _bright == null:
		_bright = CanvasItemMaterial.new()
		_bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _bright


## Keeps a warning or telegraph at full brightness (on) or back to the room light (off).
static func keep_bright(item: CanvasItem, on := true) -> void:
	if item == null:
		return
	if on and item.material == null:
		item.material = bright_material()
	elif not on and item.material == _bright:
		item.material = null

var theme_id := "stone_ruins"
var lights: Array[PointLight2D] = []
var hero_light: PointLight2D
var modulate_node: CanvasModulate
var _torch_lights: Dictionary = {}
var _particles: Array[Dictionary] = []
var _particle_frames: Array[Texture2D] = []
var _fog: Sprite2D
var _time := 0.0
var _bright_check := 0.0
var _rng := RandomNumberGenerator.new()
var _hero: Node2D
## Cost of the last _process and the worst one (usec), for the 4 ms map budget check.
var last_process_usec := 0
var max_process_usec := 0


func _ready() -> void:
	add_to_group("map_lighting")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 40


static func room_brightness(theme_value: String, lit: bool) -> float:
	var dark := GameData.map_config().value("dark." + MapKit.short(theme_value))
	return dark if lit else lerpf(dark, 1.0, OFF_LIGHTEN)


## Rebuilds lights and ambient for a room. sources: [{"pos", "kind", "torch_index"?}] in
## priority order; torches with torch_index start unlit in arenas (set_torch_lit).
func build(theme_value: String, sources: Array, seed_value: int, arena := false) -> void:
	clear()
	theme_id = theme_value
	_rng.seed = seed_value
	var map := GameData.map_config()
	var tint := RoomTheme.light(theme_id)
	modulate_node = CanvasModulate.new()
	modulate_node.name = "RoomModulate"
	var brightness := room_brightness(theme_id, lighting_enabled)
	modulate_node.color = Color(brightness, brightness, brightness).lerp(Color(tint.r, tint.g, tint.b) * brightness, 0.18)
	add_child(modulate_node)
	if lighting_enabled:
		var cap := map.int_value("lights_cap")
		hero_light = _make_light(Vector2.ZERO, tint.lerp(Color.WHITE, 0.6), map.value("hero_light_energy"), map.value("hero_light_scale"))
		hero_light.name = "HeroLight"
		for source: Dictionary in sources:
			if lights.size() >= cap:
				break
			var light := _make_light(source.pos, _source_color(String(source.kind), tint), map.value("light_energy"), map.value("light_scale") * float(source.get("scale", 1.0)))
			light.name = "Light_%s_%d" % [source.kind, lights.size()]
			if source.has("torch_index"):
				_torch_lights[int(source.torch_index)] = light
				light.enabled = not arena
	_build_ambient()


func clear() -> void:
	max_process_usec = 0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	lights.clear()
	_torch_lights.clear()
	_particles.clear()
	hero_light = null
	modulate_node = null
	_fog = null


func _source_color(kind: String, tint: Color) -> Color:
	match kind:
		"lava":
			return Color(1.0, 0.55, 0.25)
		"crystal":
			return Color(0.55, 0.9, 1.0)
		"mushroom":
			return Color(0.65, 1.0, 0.6)
		"exit":
			return tint.lerp(Color.WHITE, 0.3)
	return tint.lerp(Color(1.0, 0.75, 0.45), 0.4)


func _make_light(at: Vector2, color: Color, energy: float, scale_value: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = MapKit.light_glow()
	light.position = at
	light.color = color
	light.energy = energy
	light.texture_scale = scale_value
	light.shadow_enabled = false
	add_child(light)
	lights.append(light)
	return light


func lights_on() -> int:
	var count := 0
	for light in lights:
		count += int(is_instance_valid(light) and light.enabled)
	return count


func set_torch_lit(index: int, value: bool) -> void:
	if _torch_lights.has(index):
		_torch_lights[index].enabled = value


func _build_ambient() -> void:
	var map := GameData.map_config()
	_particle_frames = MapKit.particle(String(PARTICLE.get(MapKit.short(theme_id), "dust")))
	var bounds := Rect2(80, 50, 800, 440)
	for index in range(map.int_value("particles")):
		_particles.append({
			"pos": Vector2(_rng.randf_range(bounds.position.x, bounds.end.x), _rng.randf_range(bounds.position.y, bounds.end.y)),
			"vel": Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-10, 4)),
			"phase": _rng.randf() * TAU,
		})
	var fog_texture := MapKit.fog()
	if fog_texture != null and map.value("fog_alpha") > 0.0:
		_fog = Sprite2D.new()
		_fog.name = "Fog"
		_fog.texture = fog_texture
		_fog.centered = false
		_fog.position = bounds.position
		_fog.region_enabled = true
		_fog.region_rect = Rect2(Vector2.ZERO, bounds.size)
		_fog.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_fog.modulate = Color(RoomTheme.light(theme_id), map.value("fog_alpha"))
		_fog.show_behind_parent = true
		add_child(_fog)
	_apply_visibility()


func ambient_visible() -> bool:
	return PixelVFX.effects_enabled


func particles_moving() -> bool:
	return PixelVFX.effects_enabled and not UiAnim.reduce_motion


func _apply_visibility() -> void:
	if _fog != null:
		_fog.visible = ambient_visible()


func _process(delta: float) -> void:
	var start := Time.get_ticks_usec()
	_update(delta)
	last_process_usec = Time.get_ticks_usec() - start
	max_process_usec = maxi(max_process_usec, last_process_usec)


func _update(delta: float) -> void:
	_time += delta
	_bright_check -= delta
	if _bright_check <= 0.0:
		_bright_check = 0.1
		for group in BRIGHT_GROUPS:
			for node in get_tree().get_nodes_in_group(group):
				if node is CanvasItem and (node as CanvasItem).material == null:
					(node as CanvasItem).material = bright_material()
	if hero_light != null:
		if _hero == null or not is_instance_valid(_hero):
			_hero = get_tree().get_first_node_in_group("player") as Node2D
		if _hero != null:
			hero_light.global_position = _hero.global_position
			hero_light.enabled = _hero.visible
	_apply_visibility()
	if _fog != null and _fog.visible and not UiAnim.reduce_motion:
		var speed := GameData.map_config().value("fog_speed")
		_fog.region_rect.position = Vector2(fmod(_time * speed, 512.0), fmod(_time * speed * 0.35, 512.0))
	if particles_moving():
		for particle in _particles:
			var pos: Vector2 = particle.pos + particle.vel * delta
			pos.x = wrapf(pos.x, 80.0, 880.0)
			pos.y = wrapf(pos.y, 50.0, 490.0)
			particle.pos = pos
		queue_redraw()
	elif not _particles.is_empty():
		queue_redraw()


func _draw() -> void:
	if not particles_moving() or _particle_frames.is_empty():
		return
	for particle in _particles:
		var frame := int(_time * 6.0 + float(particle.phase) * 2.0) % _particle_frames.size()
		var alpha := 0.55 + 0.35 * sin(_time * 1.7 + float(particle.phase))
		draw_texture(_particle_frames[frame], Vector2(particle.pos) - Vector2(8, 8), Color(1, 1, 1, alpha))
