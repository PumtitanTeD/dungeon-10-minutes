class_name BossObstacle
extends StaticBody2D
## v0.8.3 temporary obstacle (Falling Pillars, thorn bushes). Physics layer 1 like walls and
## pillars, so it blocks the hero, enemies, enemy shots, boss charges and the Astral Blinker's
## blink. It is not added to the shared flow field (enemies slide around it). contact_damage:
## the hero touching it takes this (at most every 0.6 s).

var radius := 22.0
var duration := 4.0
var left := 4.0
var contact_damage := 0.0
## "stone/pillar_fall" (last frame) or "root/thorn_bush".
var look := "stone/pillar_fall"
var break_look := "stone/pillar_dust"
var art_width := 48.0
var _contact_left := 0.0
var _sprite: Node2D


func _ready() -> void:
	name = "BossObstacle"
	add_to_group("room_effects")
	add_to_group("boss_spawned")
	add_to_group("boss_obstacles")
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	left = duration
	if look == "root/thorn_bush":
		_sprite = BossFx.spawn(self, look, global_position, art_width, 0.0, 1.0, 0.0, 1)
		if _sprite != null:
			_sprite.position = Vector2(0, -art_width * 0.25)
	elif look != "":
		var still := Sprite2D.new()
		still.texture = BossFx.texture(look, 4)
		still.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		still.scale = Vector2.ONE * (art_width / maxf(1.0, still.texture.get_width()))
		still.offset = Vector2(0.0, -still.texture.get_height() * 0.5)
		still.z_index = 1
		add_child(still)
		_sprite = still


func _physics_process(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		if break_look != "":
			BossFx.spawn(get_parent(), break_look, global_position, art_width * 1.6)
		queue_free()
		return
	_contact_left = maxf(0.0, _contact_left - delta)
	if contact_damage > 0.0 and _contact_left <= 0.0:
		var player := BossHazard.hero(self)
		if player != null and player.global_position.distance_to(global_position) <= radius + 18.0:
			if BossHazard.hurt(player, contact_damage):
				_contact_left = 0.6
