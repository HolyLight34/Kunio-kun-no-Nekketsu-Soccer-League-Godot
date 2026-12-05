
class_name BallPlayerContactHandler
extends Node


# ==============================================================================
# 依赖与接触状态
# ==============================================================================

## 负责组装本组件的角色。
var ball: Ball

var _target_player: Player = null


# ==============================================================================
# 初始化
# ==============================================================================

## 由 Player 统一初始化。
func initialize(owner_ball: Ball) -> void:
	ball = owner_ball


# ==============================================================================
# 接触状态
# ==============================================================================

## 由 Player 的 HitBox 信号连接调用。
func _on_contact_started(target: Node) -> void:
	if target is not Player:
		return

	_target_player = target as Player
	
func _on_contact_ended(target: Node) -> void:
	if target != _target_player:
		return

	_target_player = null


# ==============================================================================
# 逻辑步
# ==============================================================================

## 由统一逻辑步调度器调用。
##
## 接触持续期间反复尝试处理。
## 条件不满足时等待；成功响应后不重复执行。
func logic_tick() -> void:
	if _target_player == null:
		return
	_handle_player_contact()


# ==============================================================================
# 足球接触处理
# ==============================================================================
func _handle_player_contact() -> void:
	var receive_type := ball.get_receive_type()
	match receive_type:
		Ball.ReceiveType.NONE:
			return

		Ball.ReceiveType.SHOT_HIT:
			if _target_player.can_be_hit():
				_target_player.on_ball_hit(_create_strike_data(5))

		Ball.ReceiveType.GROUND_FREE:
			if not _target_player.can_receive_ball(receive_type):
				return
			if _target_player.can_stomp_ball():
				ball.receive_stomp(_target_player)
				_target_player.on_stomp_ball()
				return
			ball.receive_ground_pickup(_target_player)

		Ball.ReceiveType.STATIONARY_FLICK, Ball.ReceiveType.AIR_FREE:
			if not _target_player.can_receive_ball(receive_type):
				return
			if _target_player.can_juggle():
				ball.receive_juggle(_target_player)
				_target_player.on_juggle()
				return
			ball.receive_air_catch(_target_player)
			if _target_player.can_chest_trap():
				_target_player.on_chest_trap()
			
			


func _handle_stationary_flick_contact() -> void:
	if _target_player.state_machine.is_in_state(Types.PlayerStateType.RUN):
		ball.receive_juggle(_target_player)
		_target_player.on_juggle()
		return

	if _target_player.can_chest_trap():
		ball.receive_air_control(_target_player) # 只调这一次，不再重复调用！
		_target_player.on_chest_trap()
func _create_strike_data(
	damage: int
) -> StrikeData:
	var data := StrikeData.new()

	data.attacker = ball.carrier
	data.attack_direction = Vector2.RIGHT
	data.endurance = 255
	data.damage = damage

	return data
