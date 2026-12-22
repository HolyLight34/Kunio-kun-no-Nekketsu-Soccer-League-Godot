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
## 当前状态已运行的时间（秒，enter 时归 0）。
var state_time: float = 0.0
## 当前逻辑步数（兼容动画碰撞盒步数表：每 0.05 秒对应 1 步，从 1 开始）。
var anim_step: int:
	get: return maxi(1, int(floorf(state_time / 0.05)) + 1)

var anim_player: AnimationPlayer:
	get: return actor.animation_player


## 播放动画（原生 AnimationPlayer，切动画前自动执行 RESET 防止轨道残留）。
func play_anim(anim_name: StringName) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		push_warning("EntityState: 未找到动画 ", anim_name)
		return
	if anim_player.current_animation == String(anim_name) and anim_player.is_playing():
		return
	if anim_player.has_animation(&"RESET"):
		anim_player.play(&"RESET")
		anim_player.advance(0.0)
	anim_player.play(anim_name)


## 当前非循环动画是否已经播放完毕。
func is_anim_finished() -> bool:
	return anim_player == null or not anim_player.is_playing()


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


func physics_step(_delta: float) -> void:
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
