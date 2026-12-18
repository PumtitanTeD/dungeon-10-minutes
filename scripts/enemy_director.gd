class_name EnemyDirector
extends Node
## v0.8.2 shared enemy brain, one per run scene (group "enemy_director"):
## - the flow field toward the player (one BFS for every enemy, replaces per-enemy A*);
## - attack tokens: at most ai.attack_tokens enemies attack (wind up or fire) at once;
## - soft separation: nearby enemies push apart (no enemy-enemy physics collision);
## - live trap counts per trapper.
## All values come from DifficultyConfig (config/tuning.csv spawn.*, ai.*).

const GROUP := "enemy_director"

var flow := FlowField.new()
var _token_holders: Dictionary = {}
## Highest number of tokens in use at the same time (tests).
var max_tokens_seen := 0
var _player: Node2D
var _layout_ref: RoomLayout
var _layout_revision := -1


static func find(tree: SceneTree) -> EnemyDirector:
	return tree.get_first_node_in_group(GROUP) as EnemyDirector if tree != null else null


func _ready() -> void:
	add_to_group(GROUP)


func config() -> DifficultyConfig:
	return GameData.difficulty()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var arena := get_tree().get_first_node_in_group("arena")
	var layout: RoomLayout = arena.layout if arena != null and "layout" in arena else null
	var revision := layout.revision if layout != null else -1
	if layout != _layout_ref:
		_layout_ref = layout
		_layout_revision = revision
		flow.layout = layout
		flow.distance.clear()
	elif revision != _layout_revision:
		# v0.8.4: a map object was placed or broken; rebuild in the background (frame budget).
		_layout_revision = revision
		flow.layout = layout
		flow.invalidate()
	if _player != null and layout != null:
		# v0.8.3b: rebuilt only when the player changes cell (v0.8.4: spawn.flow_interval removed).
		flow.update(ActorFeet.ground(_player))
	_update_separation()
	_clean_tokens()


# --- movement ------------------------------------------------------------------------------

## Unit direction toward the player: straight when close, otherwise the flow field.
func steer(body: Node2D) -> Vector2:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		return Vector2.ZERO
	var to_player := _player.global_position - body.global_position
	var steps := flow.cell_distance(ActorFeet.ground(body))
	if steps >= 0 and steps <= 1 or flow.distance.is_empty():
		return to_player.normalized() if to_player.length_squared() > 0.01 else Vector2.ZERO
	var direction := flow.direction_at(ActorFeet.ground(body))
	return direction if direction != Vector2.ZERO else to_player.normalized()


## Soft separation: every enemy gets a push away from neighbours closer than the radius,
## using a coarse spatial hash (cheap for 40-50 enemies).
func _update_separation() -> void:
	var radius := config().spawn_separation_radius
	if radius <= 0.0:
		return
	var buckets := {}
	var enemies := get_tree().get_nodes_in_group("enemies")
	for node in enemies:
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var key := Vector2i(floori(enemy.global_position.x / radius), floori(enemy.global_position.y / radius))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(enemy)
	for node in enemies:
		var enemy := node as Node2D
		if enemy == null or not is_instance_valid(enemy) or not "separation" in enemy:
			continue
		var key := Vector2i(floori(enemy.global_position.x / radius), floori(enemy.global_position.y / radius))
		var push := Vector2.ZERO
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for other in buckets.get(key + Vector2i(dx, dy), []):
					if other == enemy:
						continue
					var away: Vector2 = enemy.global_position - other.global_position
					var gap := away.length()
					if gap >= radius:
						continue
					if gap < 0.01:
						away = Vector2.RIGHT.rotated(float(enemy.get_instance_id() % 628) / 100.0)
						gap = 0.01
					push += away.normalized() * (1.0 - gap / radius)
		enemy.separation = push.limit_length(1.0) * config().spawn_separation_strength


# --- attack tokens ---------------------------------------------------------------------------

## True when `enemy` holds (or just got) a token.
func request_token(enemy: Node) -> bool:
	_clean_tokens()
	var id := enemy.get_instance_id()
	if _token_holders.has(id):
		return true
	if _token_holders.size() >= config().ai_attack_tokens:
		return false
	_token_holders[id] = enemy
	max_tokens_seen = maxi(max_tokens_seen, _token_holders.size())
	return true


func release_token(enemy: Node) -> void:
	if enemy != null:
		_token_holders.erase(enemy.get_instance_id())


func has_token(enemy: Node) -> bool:
	return enemy != null and _token_holders.has(enemy.get_instance_id())


func tokens_in_use() -> int:
	_clean_tokens()
	return _token_holders.size()


func _clean_tokens() -> void:
	for id in _token_holders.keys():
		var holder: Variant = _token_holders[id]
		if not is_instance_valid(holder) or (holder.has_method("is_dead") and holder.is_dead()):
			_token_holders.erase(id)


func reset() -> void:
	_token_holders.clear()
	max_tokens_seen = 0
	flow.distance.clear()


# --- traps ----------------------------------------------------------------------------------

func traps_of(owner_id: int) -> int:
	var count := 0
	for trap in get_tree().get_nodes_in_group("enemy_traps"):
		if is_instance_valid(trap) and int(trap.get_meta("owner_id", 0)) == owner_id and not trap.is_queued_for_deletion():
			count += 1
	return count
