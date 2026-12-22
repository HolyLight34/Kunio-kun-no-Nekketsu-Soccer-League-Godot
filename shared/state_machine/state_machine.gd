class_name StateMachine
extends Node

## ============================================================================
## 分层状态机（HFSM）实现，同时 100% 兼容原有的扁平状态机（如 Ball）
## 核心概念：
##   1. active_chain：当前激活路径，例如 [GroundControl, Run]（父子同时激活）
##   2. LCA 切换：同父切换（Idle -> Walk）不会退出/重进父状态；
##                跨父切换（Run -> Jump）先自底向上退出旧分支，再自顶向下进入新分支
##   3. 事件冒泡：dispatch_command(ctx) 从叶状态逐级向上问父状态，谁返回 true 就停止
## ============================================================================

@export var initial_state: EntityState

## 当前最底层的激活叶状态（保持与旧代码 100% 兼容）
var current_state: EntityState
## 【HFSM】完整的当前激活链：从顶层父状态到当前叶状态，例如 [GroundControl, Idle]
var active_chain: Array[EntityState] = []

var _states: Dictionary = {}
var _actor: CharacterBody2D


## 初始化状态机（递归扫描所有后代 EntityState，支持任意层级嵌套）
func initialize(actor_node: CharacterBody2D) -> void:
	_actor = actor_node
	_states.clear()
	active_chain.clear()
	current_state = null

	_register_children_recursive(self, null)

	# 进入初始状态（自动沿路径进入其所有父状态）
	if initial_state:
		var initial_state_id := initial_state.get_state_id()
		if _states.get(initial_state_id) != initial_state:
			push_error("StateMachine: 初始状态 %s 没有正确注册" % initial_state.name)
			return
		change_state(initial_state_id, null)


## 递归注册状态树
func _register_children_recursive(container: Node, parent: EntityState) -> void:
	for child in container.get_children():
		if not child is EntityState:
			continue

		var state_node := child as EntityState
		state_node.actor = _actor
		state_node.parent_state = parent

		# 所有状态（包括父状态和叶状态）都可以发出 transition_requested
		if not state_node.transition_requested.is_connected(_on_transition_requested):
			state_node.transition_requested.connect(_on_transition_requested)

		var state_id := state_node.get_state_id()
		if state_id >= 0:
			if _states.has(state_id):
				push_error("StateMachine: 重复的状态编号 %d (%s)" % [state_id, state_node.name])
			else:
				_states[state_id] = state_node
		elif not state_node.has_substates():
			# 既没有编号、又不是父容器的叶节点，才需要报错提醒
			push_error("StateMachine: 叶状态 %s 没有设置有效的状态编号" % state_node.name)

		# 继续递归扫描它的子状态
		_register_children_recursive(state_node, state_node)


## 【HFSM】按“从父到子”的顺序驱动整条激活链的物理帧更新（60Hz）
func physics_step(delta: float) -> void:
	if active_chain.is_empty():
		return

	# 拷贝一份快照：如果父状态触发了 change_state，避免继续推进已退出的旧子状态
	var chain_snapshot := active_chain.duplicate()
	for state_node in chain_snapshot:
		if not active_chain.has(state_node):
			break
		state_node.state_time += delta
		state_node.physics_step(delta)


## 【HFSM 事件冒泡】把指令上下文从最底层叶状态开始，逐级向上抛给父状态处理
## 返回 true 表示有某一层消费了该指令
func dispatch_command(ctx: Variant) -> bool:
	for i in range(active_chain.size() - 1, -1, -1):
		if active_chain[i].handle_command(ctx):
			return true
	return false


## 【HFSM 核心：基于 LCA（最近公共祖先）的状态切换】
## 例 1（同父）：[GroundControl, Idle] -> [GroundControl, Walk]
##      LCA 在索引 1：只执行 Idle.exit() -> Walk.enter()，GroundControl 保持激活！
## 例 2（跨父）：[GroundControl, Run]  -> [AirControl, Jump]
##      LCA 在索引 0：执行 Run.exit() -> GroundControl.exit() -> AirControl.enter() -> Jump.enter()
func change_state(
	target_state_id: int,
	data: Variant = null
) -> void:
	var target_state := get_state(target_state_id)
	assert(target_state != null, "StateMachine: 找不到状态编号 %d" % target_state_id)
	if not target_state:
		return

	if target_state == current_state:
		return

	var old_chain := active_chain.duplicate()
	var new_chain := _build_chain(target_state)

	# 1. 计算最近公共祖先分叉点（lca_index 之前的所有父状态都无需退出）
	var lca_index := 0
	var min_len := mini(old_chain.size(), new_chain.size())
	while lca_index < min_len and old_chain[lca_index] == new_chain[lca_index]:
		lca_index += 1

	var old_path := _format_chain(old_chain)
	var new_path := _format_chain(new_chain)

	# 2. 自底向上退出旧分支（只退出分叉点之下的状态）
	for i in range(old_chain.size() - 1, lca_index - 1, -1):
		old_chain[i].exit()

	# 3. 更新激活链与 current_state
	active_chain = new_chain
	current_state = target_state

	# 4. 自顶向下进入新分支（只进入分叉点之下的状态）
	for i in range(lca_index, new_chain.size()):
		new_chain[i].state_time = 0.0
		new_chain[i].enter(data)

	if not old_chain.is_empty():
		Log.info(
			Log.Cat.STATE,
			"%s 状态切换: %s -> %s" % [_actor.name, old_path, new_path]
		)
	else:
		Log.info(
			Log.Cat.STATE,
			"%s 状态进入: %s" % [_actor.name, new_path]
		)


## 判断当前是否处于指定叶状态
func is_in_state(target_state_id: int) -> bool:
	return current_state != null \
		and current_state.get_state_id() == target_state_id


## 【HFSM】判断当前激活链中是否包含指定名称的父/子状态（例如 is_in_branch(&"GroundControl")）
func is_in_branch(state_name: StringName) -> bool:
	for state_node in active_chain:
		if state_node.name == state_name:
			return true
	return false


## 获取当前叶状态编号
func get_current_state_id() -> int:
	if not current_state:
		return -1
	return current_state.get_state_id()


## 根据编号获取状态节点
func get_state(target_state_id: int) -> EntityState:
	var target_state := _states.get(target_state_id) as EntityState
	if not target_state:
		push_warning("StateMachine: 找不到状态编号 %d" % target_state_id)
	return target_state


## 构造从顶层父状态到目标叶状态的完整路径
func _build_chain(leaf_state: EntityState) -> Array[EntityState]:
	var chain: Array[EntityState] = []
	var cursor: EntityState = leaf_state
	while cursor != null:
		chain.push_front(cursor)
		cursor = cursor.parent_state
	return chain


func _format_chain(chain: Array[EntityState]) -> String:
	var names: PackedStringArray = []
	for s in chain:
		names.append(s.name)
	return "/".join(names)


## 接收激活链上任意状态（父状态或叶状态）发出的切换请求
func _on_transition_requested(
	from: EntityState,
	to: int,
	data: Variant
) -> void:
	if not active_chain.has(from):
		return
	change_state(to, data)
