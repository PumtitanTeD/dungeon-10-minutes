class_name BossWave
extends Node2D
## v0.8.3 travelling boss hazard, launched after its telegraph has filled:
## - "ring": a band expanding from `center` (Shockwave Rings, fire waves, vine rings), with
##   optional safe gaps [[angle, arc], ...];
## - "line": a front running along a strip (Earthsplitter, Root Wave), leaving spikes.
## Each wave hits the hero at most once. dash_pass: a dashing hero passes through unharmed
## (Shockwave Rings: "Dash through them").

signal launched

var mode := "ring"
var center := Vector2.ZERO
var direction := Vector2.RIGHT
var speed := 260.0
var band := 18.0
var max_distance := 380.0
var width := 40.0
var gaps: Array = []
var damage := 0.0
var dash_pass := false
## "stone/shockwave_ring", "forged/fire_wave", "vine", "stone/stone_spike", "root/root_spike".
var look := "stone/shockwave_ring"
var distance := 0.0
var hit_done := false
var _spike_next := 0.0
var _time := 0.0
var _ring_art: AnimatedSprite2D
## fire_wave tiles around the ring (Sprite2D; custom texture draws rendered white).
var _tiles: Array[Sprite2D] = []


func _ready() -> void:
	name = "BossWave_" + mode
	add_to_group("room_effects")
	add_to_group("boss_spawned")
	add_to_group("boss_waves")
	z_index = 2
	top_level = true
	global_position = Vector2.ZERO
	if mode == "ring" and look == "stone/shockwave_ring":
		_ring_art = AnimatedSprite2D.new()
		_ring_art.sprite_frames = BossFx.frames(look)
		_ring_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ring_art.position = center
		_ring_art.scale = Vector2.ZERO
		add_child(_ring_art)
		_ring_art.play("default")
	launched.emit()


func _physics_process(delta: float) -> void:
	_time += delta
	distance += speed * delta
	var player := BossHazard.hero(self)
	if player != null and not hit_done and _touches(player.global_position):
		var dashing: bool = player.has_method("is_dashing") and player.is_dashing()
		if not (dash_pass and dashing):
			hit_done = BossHazard.hurt(player, damage)
	if mode == "line":
		while _spike_next <= minf(distance, max_distance):
			BossFx.spawn(get_parent(), look, center + direction * _spike_next, width * 1.1, 0.0, 1.0, 0.0, 2)
			_spike_next += 30.0
	if mode == "ring" and look == "forged/fire_wave":
		_place_fire_tiles()
	if _ring_art != null:
		# The art ring is ~0.9 of its frame wide: match the hit band's outer edge.
		_ring_art.scale = Vector2.ONE * ((distance + band * 0.5) * 2.0 / (0.9 * float(_ring_art.sprite_frames.get_frame_texture("default", 0).get_width())))
	queue_redraw()
	if distance >= max_distance + band:
		queue_free()


## fire_wave tiles left-right along the ring: one tile per step, tangent to the ring.
func _place_fire_tiles() -> void:
	var info: Array = BossFx.KINDS[look]
	var tex := BossFx.texture(look, int(_time * float(info[1])) % int(info[0]))
	var scale_value := band * 1.6 / maxf(1.0, tex.get_height())
	var tile := tex.get_width() * scale_value
	var steps := maxi(6, int(TAU * maxf(distance, 1.0) / tile))
	var used := 0
	for index in range(steps):
		var angle := TAU * index / steps
		if BossHazard.in_gap(angle, gaps):
			continue
		if used >= _tiles.size():
			var sprite := Sprite2D.new()
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(sprite)
			_tiles.append(sprite)
		var piece := _tiles[used]
		piece.visible = true
		piece.texture = tex
		piece.scale = Vector2.ONE * scale_value
		piece.position = center + Vector2.RIGHT.rotated(angle) * distance
		piece.rotation = angle + PI * 0.5
		used += 1
	for index in range(used, _tiles.size()):
		_tiles[index].visible = false


func _touches(point: Vector2) -> bool:
	if mode == "ring":
		var offset := point - center
		if absf(offset.length() - distance) > band * 0.5 + 8.0:
			return false
		return not BossHazard.in_gap(offset.angle(), gaps)
	var along := (point - center).dot(direction)
	var side := absf((point - center).dot(direction.orthogonal()))
	return side <= width * 0.5 and along >= distance - 40.0 and along <= distance and along <= max_distance


func _draw() -> void:
	if mode != "ring" or distance <= 1.0:
		return
	var inner := maxf(0.0, distance - band * 0.5)
	var outer := distance + band * 0.5
	if look == "stone/shockwave_ring":
		for shape in BossHazard.ring(center, inner, outer, gaps):
			draw_colored_polygon(shape, Color(1.0, 0.55, 0.25, 0.35))
		return
	var base := Color(1.0, 0.45, 0.12, 0.75) if look == "forged/fire_wave" else Color(0.22, 0.55, 0.2, 0.85)
	for shape in BossHazard.ring(center, inner, outer, gaps):
		draw_colored_polygon(shape, base)
	if look != "forged/fire_wave":
		# Thorny vine band (code-drawn, the vine_ring art pulses at the boss on launch).
		var steps := maxi(8, int(TAU * distance / 14.0))
		for index in range(steps):
			var angle := TAU * index / steps
			if BossHazard.in_gap(angle, gaps):
				continue
			var at := center + Vector2.RIGHT.rotated(angle) * outer
			draw_line(at, at + Vector2.RIGHT.rotated(angle) * 6.0, Color(0.6, 0.85, 0.3), 2.0)
	for shape in BossHazard.ring_gaps(center, inner, outer, gaps):
		draw_polyline(BossHazard.closed(shape), BossHazard.GOLD, 2.0)
