class_name FlowField
extends RefCounted
## v0.8.2: one flow field for all enemies (replaces per-enemy A*). A breadth-first search
## from the player's cell over the room grid (RoomLayout, 25x14, 8 directions, no corner
## cutting); every reachable cell stores the step toward the player.
## v0.8.3b: rebuilt only when the player changes cell or the layout changes (invalidate() for
## future blockers); no timed rebuilds. The search runs on integer arrays with a cached
## walkable mask, into a back buffer, at most BUDGET_USEC per frame; enemies keep the previous
## field until the new one is finished and swapped in.

const NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const UNREACHED := -1
const TOTAL := RoomLayout.COLUMNS * RoomLayout.ROWS
## Search time per frame before the rest waits for the next frame (desktop finishes in one).
const BUDGET_USEC := 1000

var layout: RoomLayout:
	set(value):
		layout = value
		_open = PackedByteArray()
		_open.resize(TOTAL)
		_open.fill(0)
		if value != null:
			for index in range(TOTAL):
				_open[index] = 1 if value.is_walkable(Vector2i(index % RoomLayout.COLUMNS, index / RoomLayout.COLUMNS)) else 0
		_job_active = false
var target_cell := Vector2i(-1, -1)
## Per cell: steps to the target (UNREACHED when it cannot be reached).
var distance := PackedInt32Array()
## Per cell: the neighbour offset that moves one step closer.
var next_step: Array[Vector2i] = []
var builds := 0
## Longest single update() in microseconds (perf test and log).
var max_update_usec := 0
var last_update_usec := 0

var _open := PackedByteArray()
var _job_active := false
var _job_cell := Vector2i(-1, -1)
var _work_distance := PackedInt32Array()
var _work_step: Array[Vector2i] = []
var _queue := PackedInt32Array()
var _head := 0
var _tail := 0


func _index(cell: Vector2i) -> int:
	return cell.y * RoomLayout.COLUMNS + cell.x


func in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < RoomLayout.COLUMNS and cell.y < RoomLayout.ROWS


func walkable(cell: Vector2i) -> bool:
	return in_grid(cell) and layout != null and _open.size() == TOTAL and _open[_index(cell)] == 1


## Forces a rebuild on the next update (for example when a blocker appears or disappears).
func invalidate() -> void:
	target_cell = Vector2i(-1, -1)


## Rebuilds when the target moved to another cell (or after invalidate()). The first field of a
## room is built at once; later ones run in the background buffer within the frame budget.
## True while a rebuild ran this call. `_delta` and `_interval` are kept for old callers.
func update(target_position: Vector2, _delta := 0.0, _interval := 0.0) -> bool:
	var start := Time.get_ticks_usec()
	var cell := RoomLayout.world_to_cell(target_position)
	var worked := false
	if _job_active:
		if cell != _job_cell:
			_start_job(cell)
		_step_job()
		worked = true
	elif cell != target_cell or distance.is_empty():
		if distance.is_empty():
			build(cell)
		else:
			_start_job(cell)
			_step_job()
		worked = true
	last_update_usec = Time.get_ticks_usec() - start
	max_update_usec = maxi(max_update_usec, last_update_usec)
	return worked


## Full build at once (first field of a room, tests).
func build(cell: Vector2i) -> void:
	_start_job(cell)
	while _job_active:
		_step_job(1 << 30)


func _start_job(cell: Vector2i) -> void:
	_job_cell = cell
	_job_active = true
	_work_distance = PackedInt32Array()
	_work_distance.resize(TOTAL)
	_work_distance.fill(UNREACHED)
	_work_step = []
	_work_step.resize(TOTAL)
	_work_step.fill(Vector2i.ZERO)
	_queue.resize(TOTAL)
	_head = 0
	_tail = 0
	if layout != null and in_grid(cell):
		var origin := _index(cell)
		_work_distance[origin] = 0
		_queue[0] = origin
		_tail = 1


func _step_job(budget_usec := BUDGET_USEC) -> void:
	var start := Time.get_ticks_usec()
	var columns := RoomLayout.COLUMNS
	var rows := RoomLayout.ROWS
	var processed := 0
	while _head < _tail:
		var current := _queue[_head]
		_head += 1
		var x := current % columns
		var y := current / columns
		var next_distance := _work_distance[current] + 1
		for offset: Vector2i in NEIGHBOURS:
			var nx := x + offset.x
			var ny := y + offset.y
			if nx < 0 or ny < 0 or nx >= columns or ny >= rows:
				continue
			var next := ny * columns + nx
			if _open[next] == 0 or _work_distance[next] != UNREACHED:
				continue
			# Diagonals only when both side cells are open (no corner cutting).
			if offset.x != 0 and offset.y != 0 and (_open[y * columns + nx] == 0 or _open[ny * columns + x] == 0):
				continue
			_work_distance[next] = next_distance
			_work_step[next] = -offset
			_queue[_tail] = next
			_tail += 1
		processed += 1
		if processed % 32 == 0 and Time.get_ticks_usec() - start >= budget_usec:
			return
	# Finished: swap the new field in.
	_job_active = false
	distance = _work_distance
	next_step = _work_step
	target_cell = _job_cell
	builds += 1


## Unit direction toward the player for a body at `point` (zero when unreachable).
func direction_at(point: Vector2) -> Vector2:
	var cell := RoomLayout.world_to_cell(point)
	if not in_grid(cell) or distance.is_empty():
		return Vector2.ZERO
	var index := _index(cell)
	if distance[index] == UNREACHED:
		return _toward_open_neighbour(cell, point)
	if distance[index] == 0:
		return Vector2.ZERO
	var step := next_step[index]
	# Aim at the next cell's centre so bodies slide around corners instead of scraping.
	var goal := RoomLayout.cell_center(cell + step)
	var direction := goal - point
	return direction.normalized() if direction.length_squared() > 0.01 else Vector2(step).normalized()


## A body standing on a blocked cell (pushed into a wall edge) heads to the nearest reached cell.
func _toward_open_neighbour(cell: Vector2i, point: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_distance := 1 << 30
	for offset: Vector2i in NEIGHBOURS:
		var next := cell + offset
		if not in_grid(next):
			continue
		var value := distance[_index(next)]
		if value != UNREACHED and value < best_distance:
			best_distance = value
			best = (RoomLayout.cell_center(next) - point).normalized()
	return best


func cell_distance(point: Vector2) -> int:
	var cell := RoomLayout.world_to_cell(point)
	return distance[_index(cell)] if in_grid(cell) and not distance.is_empty() else UNREACHED
