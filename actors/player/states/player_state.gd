@icon("res://shared/state.svg")
class_name PlayerState
extends Node

signal transition_requested(from: PlayerState, to: int, data: Variant)

enum State {
	IDLE,
	WALK,
	RUN,
	BRAKE,
	JUMP,
	HURT,
	LAND,
	KICK,
	ELBOW_STRIKE,
	PASS,
	TACKLE,
	STATIONARY_FLICK,
	CHEST_TRAP,
	MOVING_FLICK,
	BICYCLE_KICK,
	REBOUND,
	KNOCKBACK,
	JUGGLE,
	FLYING_KICK,
	DIVING_HEADER,
	CRAWL,
	CRAWL_HORIZONTAL,
	CRAWL_ROLL,
	SPECIAL_DRIBBLE,
	BURST_ATTACK,
	ORDER,
	DASH,
	DOWNED,
	AIR_RECOVER,
}

enum FacingMode {
	FOLLOW_INPUT, # 自动跟随玩家输入的方向转向（如 Walk, Idle）
	LOCK,         # 完全锁定方向，拒绝任何转向（如 Attack 前摇、Shoot、Dash）
}

@export var player_state_id: State
@export var default_anim: StringName = &""
@export var player_contact_action: Types.PlayerContactAction = Types.PlayerContactAction.NONE

@export_group("Facing Control")
@export var facing_mode: FacingMode = FacingMode.FOLLOW_INPUT

var player: Player
var parent_state: PlayerState = null
var state_time: float = 0.0

## 当前动画已播放到的真实进度（秒，与画面帧严格同步；+0.0001 抵消 1/60 浮点累计误差）。
var anim_time: float:
	get:
		if anim_player != null and not anim_player.assigned_animation.is_empty():
			return anim_player.current_animation_position + 0.0001
		return state_time

## 兼容动画碰撞盒步数表（每 0.05 秒对应 1 步，从 1 开始，与动画帧同步）。
var anim_step: int:
	get: return maxi(1, int(floorf(anim_time / 0.05)) + 1)

var h_move: PlayerHorizontalMovement:
	get: return player.player_horizontal_movement

var z_move: PlayerZMovement:
	get: return player.player_z_movement

var cmd_ctx: PlayerCommandContext:
	get: return player.current_command_ctx

var anim_player: AnimationPlayer:
	get: return player.animation_player


func get_state_id() -> int:
	return player_state_id


func has_substates() -> bool:
	for child in get_children():
		if child is PlayerState:
			return true
	return false


func enter(_data) -> void:
	pass


func exit() -> void:
	pass


func physics_step(_delta: float) -> void:
	pass


func handle_command(_ctx: Variant) -> bool:
	return false


func play_anim(anim_name: StringName) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		push_warning("PlayerState: 未找到动画 ", anim_name)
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


func request_state(target_state_id: int, data: Variant = null) -> void:
	transition_requested.emit(self, target_state_id, data)
