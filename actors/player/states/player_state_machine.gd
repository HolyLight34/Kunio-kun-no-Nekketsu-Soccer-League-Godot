class_name PlayerStateMachine
extends Node

@export var initial_state: PlayerState

var current_state: PlayerState
var active_chain: Array[PlayerState] = []

var _states: Dictionary = {}
var _player: Player


func initialize(player_node: Player) -> void:
	_player = player_node
	_states.clear()
	active_chain.clear()
	current_state = null

	_register_children_recursive(self, null)

	if initial_state:
		var initial_state_id := initial_state.get_state_id()
		if _states.get(initial_state_id) != initial_state:
			push_error("PlayerStateMachine: 初始状态 %s 没有正确注册" % initial_state.name)
			return
		change_state(initial_state_id, null)


func _register_children_recursive(container: Node, parent: PlayerState) -> void:
	for child in container.get_children():
		if not child is PlayerState:
			continue

		var state_node := child as PlayerState
		state_node.player = _player
		state_node.parent_state = parent

		if not state_node.transition_requested.is_connected(_on_transition_requested):
			state_node.transition_requested.connect(_on_transition_requested)

		var state_id := state_node.get_state_id()
		if state_id >= 0:
			if _states.has(state_id):
				push_error("PlayerStateMachine: 重复的状态编号 %d (%s)" % [state_id, state_node.name])
			else:
				_states[state_id] = state_node
		elif not state_node.has_substates():
			push_error("PlayerStateMachine: 叶状态 %s 没有设置有效的状态编号" % state_node.name)

		_register_children_recursive(state_node, state_node)


func physics_step(delta: float) -> void:
	if active_chain.is_empty():
		return

	var chain_snapshot := active_chain.duplicate()
	for state_node in chain_snapshot:
		if not active_chain.has(state_node):
			break
		state_node.state_time += delta
		state_node.physics_step(delta)


func dispatch_command(ctx: PlayerCommandContext) -> bool:
	for i in range(active_chain.size() - 1, -1, -1):
		if active_chain[i].handle_command(ctx):
			return true
	return false


func change_state(target_state_id: int, data: Variant = null) -> void:
	var target_state := get_state(target_state_id)
	assert(target_state != null, "PlayerStateMachine: 找不到状态编号 %d" % target_state_id)
	if not target_state or target_state == current_state:
		return

	var old_chain := active_chain.duplicate()
	var new_chain := _build_chain(target_state)

	var lca_index := 0
	var min_len := mini(old_chain.size(), new_chain.size())
	while lca_index < min_len and old_chain[lca_index] == new_chain[lca_index]:
		lca_index += 1

	var old_path := _format_chain(old_chain)
	var new_path := _format_chain(new_chain)

	for i in range(old_chain.size() - 1, lca_index - 1, -1):
		old_chain[i].exit()

	active_chain = new_chain
	current_state = target_state

	for i in range(lca_index, new_chain.size()):
		new_chain[i].state_time = 0.0
		new_chain[i].enter(data)

	if not old_chain.is_empty():
		Log.info(Log.Cat.STATE, "%s 状态切换: %s -> %s" % [_player.name, old_path, new_path])
	else:
		Log.info(Log.Cat.STATE, "%s 状态进入: %s" % [_player.name, new_path])


func is_in_state(target_state_id: int) -> bool:
	return current_state != null and current_state.get_state_id() == target_state_id


func is_in_branch(state_name: StringName) -> bool:
	for state_node in active_chain:
		if state_node.name == state_name:
			return true
	return false


func get_current_state_id() -> int:
	return current_state.get_state_id() if current_state else -1


func get_state(target_state_id: int) -> PlayerState:
	var target_state := _states.get(target_state_id) as PlayerState
	if not target_state:
		push_warning("PlayerStateMachine: 找不到状态编号 %d" % target_state_id)
	return target_state


func _build_chain(leaf_state: PlayerState) -> Array[PlayerState]:
	var chain: Array[PlayerState] = []
	var cursor: PlayerState = leaf_state
	while cursor != null:
		chain.push_front(cursor)
		cursor = cursor.parent_state
	return chain


func _format_chain(chain: Array[PlayerState]) -> String:
	var names: PackedStringArray = []
	for s in chain:
		names.append(s.name)
	return "/".join(names)


func _on_transition_requested(from: PlayerState, to: int, data: Variant) -> void:
	if not active_chain.has(from):
		return
	change_state(to, data)
