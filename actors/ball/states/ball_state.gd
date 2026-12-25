@icon("res://shared/state.svg")
class_name BallState
extends Node

signal transition_requested(from: BallState, to: State, data: Variant)

enum State {
	FREE,
	CARRIED,
	SHOT,
	CATCH_ALIGNING,
	JUGGLE,
	BICYCLE_KICK_FLICK,
	STOMPED,
}

const DEFAULT_SYNC_Y_OFFSET := 1

@export var ball_state_id: State
@export var default_anim: StringName = &""

var ball: Ball
var state_time: float = 0.0

## 兼容动画步数表（每 0.05 秒对应 1 步，从 1 开始，方便后续必杀球碰撞盒使用）
var anim_step: int:
	get: return maxi(1, int(floorf(state_time / 0.05)) + 1)

var h_move: BallHorizontalMovement:
	get: return ball.ball_horizontal_movement

var z_move: BallZMovement:
	get: return ball.ball_z_movement

var anim_player: AnimationPlayer:
	get: return ball.animation_player


func enter(_data) -> void:
	pass


func exit() -> void:
	pass


func physics_step(_delta: float) -> void:
	pass


func play_anim(anim_name: StringName) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		push_warning("BallState: 未找到动画 ", anim_name)
		return
	if anim_player.current_animation == String(anim_name) and anim_player.is_playing():
		return
	if anim_player.has_animation(&"RESET"):
		anim_player.play(&"RESET")
		anim_player.advance(0.0)
	anim_player.play(anim_name)
	anim_player.advance(0.0) # 立刻把新动画第 0 帧刷到画面上，0 帧延迟！


func is_anim_finished() -> bool:
	return anim_player == null or not anim_player.is_playing()


func request_state(target_state_id: State, data: Variant = null) -> void:
	transition_requested.emit(self, target_state_id, data)
