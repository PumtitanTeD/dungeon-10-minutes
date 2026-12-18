class_name TreasureGoblin
extends CharacterBody2D
## v0.8.2b Gold Goblin twist (spec F): appears when the room starts and runs away from the
## hero at twist.goblin_speed_mult x the hero's base speed, so a dash catches it. After
## twist.goblin_escape_time seconds it escapes (vanishes). Killing it gives
## twist.goblin_gold_min..max gold. It is not part of the room count (the room can clear
## while it is alive; it then escapes at once).
## Placeholder look (code-drawn) until the goblin sprite set arrives:
## assets/pixel/goblin/goblin_frames.tres (SpriteFrames with "run"; drop-in).

signal caught(goblin: TreasureGoblin, gold: int)
signal escaped(goblin: TreasureGoblin)

const FRAMES_PATH := "res://assets/pixel/goblin/goblin_frames.tres"
const GROUP := "treasure_goblins"
const BODY := Color("6fae4a")
const SACK := Color("e8b93a")

var health: HealthComponent
var hurtbox: DamageHurtbox
var escape_left := 12.0
var gold_reward := 60
var _dead := false
var _gone := false
var _wander := Vector2.RIGHT
var _wander_left := 0.0
var _bob := 0.0
var _hit_flash := 0.0
var _sprite: AnimatedSprite2D
var _rng := RandomNumberGenerator.new()


## seed_value: room seed (the reward and wandering are repeatable).
func setup(seed_value: int) -> void:
	var config := GameData.feedback()
	_rng.seed = seed_value
	escape_left = config.goblin_escape_time
	gold_reward = _rng.randi_range(mini(config.goblin_gold_min, config.goblin_gold_max), maxi(config.goblin_gold_min, config.goblin_gold_max))


func _init() -> void:
	name = "TreasureGoblin"
	collision_layer = 0
	collision_mask = 1 | RoomLayout.PIT_LAYER
	var shape_node := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 10.0
	shape_node.shape = shape
	add_child(shape_node)
	health = HealthComponent.new()
	health.name = "Health"
	health.post_hit_invincibility = 0.0
	add_child(health)
	hurtbox = DamageHurtbox.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = CombatQuery.HURTBOX_MASK
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var box_shape := CollisionShape2D.new()
	box_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 32)
	box_shape.shape = rect
	hurtbox.add_child(box_shape)
	add_child(hurtbox)


func _ready() -> void:
	add_to_group("enemies")
	add_to_group(GROUP)
	health.max_health = GameData.feedback().goblin_hp
	health.reset_health()
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	if ResourceLoader.exists(FRAMES_PATH):
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = load(FRAMES_PATH) as SpriteFrames
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
		if _sprite.sprite_frames.has_animation("run"):
			_sprite.play("run")


func speed() -> float:
	return GameData.run_config().hero_move_speed * GameData.feedback().goblin_speed_mult


func is_dead() -> bool:
	return _dead or _gone


func take_damage(amount: float) -> bool:
	return not is_dead() and health.take_damage(amount)


func take_effect_damage(amount: float) -> bool:
	return not is_dead() and health.take_effect_damage(amount)


func _physics_process(delta: float) -> void:
	if is_dead():
		velocity = Vector2.ZERO
		return
	escape_left -= delta
	_bob += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	if escape_left <= 0.0:
		escape()
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var away := Vector2.ZERO
	if player != null:
		var offset := global_position - player.global_position
		if offset.length() < 260.0:
			away = offset.normalized()
	_wander_left -= delta
	if _wander_left <= 0.0:
		_wander_left = _rng.randf_range(0.6, 1.2)
		_wander = Vector2.RIGHT.rotated(_rng.randf() * TAU)
	var direction := (away * 1.4 + _wander * 0.5).normalized()
	velocity = direction * speed()
	move_and_slide()
	# Along walls it slides; in a corner it turns away from the wall it hit.
	if get_slide_collision_count() > 0:
		_wander = get_slide_collision(0).get_normal().rotated(_rng.randf_range(-0.8, 0.8))
		_wander_left = 0.5
	queue_redraw()


## Runs away (no reward). Also called when the room clears.
func escape() -> void:
	if is_dead():
		return
	_gone = true
	PixelVFX.spawn(get_parent(), "hit", global_position)
	escaped.emit(self)
	queue_free()


func _on_damaged(amount: float) -> void:
	_hit_flash = 0.1
	CombatNumbers.report(self, amount)
	queue_redraw()


func _on_died() -> void:
	_dead = true
	caught.emit(self, gold_reward)
	PixelVFX.spawn(get_parent(), "crit", global_position)
	queue_free()


func _draw() -> void:
	if is_dead():
		return
	if _sprite != null:
		return
	var hop := 0.0 if UiAnim.reduce_motion else absf(sin(_bob * 12.0)) * -3.0
	var flash := _hit_flash > 0.0
	draw_ellipse_shadow()
	var body := Color.WHITE if flash else BODY
	draw_circle(Vector2(0, 2 + hop), 9.0, body)
	draw_circle(Vector2(-3, -2 + hop), 1.6, Color("1a1a1a"))
	draw_circle(Vector2(3, -2 + hop), 1.6, Color("1a1a1a"))
	# Gold sack on its back, with a glint.
	draw_circle(Vector2(-9, -4 + hop), 8.0, Color.WHITE if flash else SACK)
	draw_rect(Rect2(-12, -13 + hop, 6, 3), Color("8a5a1e"))
	draw_circle(Vector2(-11, -7 + hop), 2.0, Color("fff6c8"))
	# Escape timer ring.
	var left := clampf(escape_left / maxf(0.01, GameData.feedback().goblin_escape_time), 0.0, 1.0)
	draw_arc(Vector2(0, 0), 16.0, -PI / 2.0, -PI / 2.0 + TAU * left, 24, Color(SACK, 0.8), 2.0)


func draw_ellipse_shadow() -> void:
	draw_rect(Rect2(-9, 11, 18, 3), Color(0.02, 0.03, 0.05, 0.7))
