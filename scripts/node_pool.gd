class_name NodePool
extends RefCounted
## v0.8.2 object pooling (enemies, enemy bolts, hit VFX). A finished node leaves the tree and
## waits here; take() hands it out again instead of creating a new one. Pools are capped, and
## clear_all() frees everything when the run scene exits (no leaked nodes).

const CAP := 64

static var _pools: Dictionary = {}
## Reuse counter (tests and the performance log).
static var reused := 0


## A pooled node for `key` that is out of the tree, or null.
static func take(key: String) -> Node:
	var pool: Array = _pools.get(key, [])
	for index in range(pool.size() - 1, -1, -1):
		var entry: Variant = pool[index]
		if not is_instance_valid(entry):
			pool.remove_at(index)
			continue
		var node := entry as Node
		if node.is_inside_tree() or node.is_queued_for_deletion():
			continue
		pool.remove_at(index)
		reused += 1
		return node
	return null


## Takes `node` out of the tree (deferred, safe during physics) and keeps it for reuse.
static func give(key: String, node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var pool: Array = _pools.get(key, [])
	if pool.size() >= CAP or pool.has(node):
		if not pool.has(node):
			node.queue_free()
		return
	if node.is_inside_tree():
		node.get_parent().remove_child.call_deferred(node)
	pool.append(node)
	_pools[key] = pool


static func size(key: String) -> int:
	return (_pools.get(key, []) as Array).size()


static func clear_all() -> void:
	for key in _pools.keys():
		for node in _pools[key]:
			if is_instance_valid(node):
				if node.is_inside_tree():
					node.queue_free()
				else:
					node.free()
	_pools.clear()
