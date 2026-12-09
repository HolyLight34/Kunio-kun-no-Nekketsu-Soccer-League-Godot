@icon("res://shared/state_machine/state.svg")
class_name EntityState
extends Node

## 状态切换请求信号：任何处于激活链上的状态（叶状态或父状态）都可以发出
signal transition_requested(
	from: EntityState,
	to: int,
	data: Variant
)

var actor: CharacterBody2D
## 【HFSM】指向父状态；顶层状态的 parent_state 为 null（由 StateMachine.initialize 自动填充）
var parent_state: EntityState = null

@export var default_anim: StringName = &""
## 当前状态已执行的逻辑帧数（enter 时为 0，第 1 个 logic_tick 时为 1）。
var state_tick: int = 0

var step_anim: StepAnimationComponent:
	get: return actor.step_animation_component


## 获取状态编号，由具体叶状态实现；纯分组用的父状态保持返回 -1 即可
func get_state_id() -> int:
	return -1


## 【HFSM】判断当前节点是否包含子状态（容器/父状态）
func has_substates() -> bool:
	for child in get_children():
		if child is EntityState:
			return true
	return false


func enter(_data) -> void:
	pass


func exit() -> void:
	pass


func logic_tick() -> void:
	pass


## 【HFSM 事件冒泡钩子】
## StateMachine.dispatch_command(ctx) 会从最底层的叶状态开始，逐级向上调用此方法：
## - 返回 true  -> 表示“这个指令我已接管处理”，停止向上冒泡；
## - 返回 false -> 表示“我不管这个指令”，自动交给 parent_state 继续处理。
func handle_command(_ctx: Variant) -> bool:
	return false


## 请求切换到指定状态
func request_state(
	target_state_id: int,
	data: Variant = null
) -> void:
	transition_requested.emit(
		self,
		target_state_id,
		data
	)
