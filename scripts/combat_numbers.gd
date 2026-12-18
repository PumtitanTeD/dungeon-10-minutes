class_name CombatNumbers
extends Node2D
## v0.8.2b damage numbers (spec B4): small numbers above the enemy that was hit; they rise
## numbers_rise px and fade over numbers_time s. Hits on the same enemy within numbers_merge s
## merge into one number. At most numbers_max on screen (the oldest goes first). Drawn in one
## _draw call (no nodes per number). The "Combat numbers" setting turns them off (and the heal
## numbers at the HP bar, M3Interface.show_heal_number).

const GROUP := "combat_numbers"
const COLOR := Color("fff1d6")
const CRIT_COLOR := Color("ffd35e")
const OUTLINE := Color(0.05, 0.03, 0.02, 0.9)
## Above the darkness mask (DarknessOverlay.Z) so numbers stay readable in a dark room.
const Z := 70

## Setting (Settings > Combat numbers, default on).
static var enabled := true

## {"id": enemy instance id, "pos": Vector2 (world), "amount": float, "age": float, "crit": bool}
var numbers: Array[Dictionary] = []


static func find(tree: SceneTree) -> CombatNumbers:
	return tree.get_first_node_in_group(GROUP) as CombatNumbers if tree != null else null


## Damage on `target` (world node). Called by enemies when their health drops.
static func report(target: Node2D, amount: float, critical := false) -> void:
	if not enabled or target == null or not target.is_inside_tree() or amount <= 0.0:
		return
	var numbers_node := find(target.get_tree())
	if numbers_node != null:
		numbers_node.add_damage(target, amount, critical)


func _ready() -> void:
	add_to_group(GROUP)
	z_index = Z
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func add_damage(target: Node2D, amount: float, critical := false) -> void:
	if not enabled:
		return
	var config := GameData.feedback()
	var target_id := target.get_instance_id()
	for entry in numbers:
		if int(entry.id) == target_id and float(entry.age) < config.numbers_merge:
			entry.amount = float(entry.amount) + amount
			entry.crit = bool(entry.crit) or critical
			queue_redraw()
			return
	while numbers.size() >= maxi(1, config.numbers_max):
		numbers.pop_front()
	var anchor := target.global_position + Vector2(randf_range(-6.0, 6.0), -40.0)
	numbers.append({"id": target_id, "pos": anchor, "amount": amount, "age": 0.0, "crit": critical})
	queue_redraw()


func clear() -> void:
	numbers.clear()
	queue_redraw()


func count() -> int:
	return numbers.size()


func _process(delta: float) -> void:
	if numbers.is_empty():
		return
	var life := GameData.feedback().numbers_time
	for index in range(numbers.size() - 1, -1, -1):
		numbers[index].age = float(numbers[index].age) + delta
		if float(numbers[index].age) >= life:
			numbers.remove_at(index)
	queue_redraw()


func _draw() -> void:
	if numbers.is_empty():
		return
	var config := GameData.feedback()
	var font := ThemeDB.fallback_font
	var size := config.numbers_font
	for entry in numbers:
		var t := clampf(float(entry.age) / maxf(0.01, config.numbers_time), 0.0, 1.0)
		var rise := 0.0 if UiAnim.reduce_motion else config.numbers_rise * (1.0 - (1.0 - t) * (1.0 - t))
		var alpha := 1.0 if t < 0.4 else 1.0 - (t - 0.4) / 0.6
		var text := str(maxi(1, roundi(float(entry.amount))))
		var font_size := size + (2 if bool(entry.crit) else 0)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at: Vector2 = to_local(entry.pos) + Vector2(-width * 0.5, -rise)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(OUTLINE, OUTLINE.a * alpha))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(CRIT_COLOR if bool(entry.crit) else COLOR, alpha))
