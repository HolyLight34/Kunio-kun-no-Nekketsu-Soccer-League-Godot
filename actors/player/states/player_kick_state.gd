extends PlayerState

const AIR_KICK_JUMP_SPEED: float = 80.0
const GROUND_KICK_WINDOW_TIME: float = 0.20   # 原步 5 -> (5-1)*0.05
const GROUND_KICK_RELEASE_TIME: float = 0.30  # 原步 7 -> (7-1)*0.05
const AIR_KICK_WINDOW_TIME: float = 0.30      # 原步 7 -> (7-1)*0.05
const AIR_KICK_RELEASE_TIME: float = 0.40     # 原步 9 -> (9-1)*0.05
const AIR_HEADER_WINDOW_TIME: float = 0.25    # 原步 6 -> (6-1)*0.05
const AIR_HEADER_RELEASE_TIME: float = 0.40   # 原步 9 -> (9-1)*0.05

var _has_ball: bool = false
var _is_air: bool = false
var _window_time: float = GROUND_KICK_WINDOW_TIME
var _release_time: float = GROUND_KICK_RELEASE_TIME
var _action_triggered: bool = false


func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	_has_ball = player.carried_ball != null
	_is_air = player.is_in_air()
	_action_triggered = false

	if _is_air:
		h_move.halve_velocity()
		z_move.jump(AIR_KICK_JUMP_SPEED)
		if cmd_ctx.input_direction == Vector2.ZERO:
			_window_time = AIR_KICK_WINDOW_TIME
			_release_time = AIR_KICK_RELEASE_TIME
			play_anim(&"air_kick_with_ball" if _has_ball else &"air_kick")
		else:
			_window_time = AIR_HEADER_WINDOW_TIME
			_release_time = AIR_HEADER_RELEASE_TIME
			play_anim(&"air_header_with_ball" if _has_ball else &"air_header")
	else:
		_window_time = GROUND_KICK_WINDOW_TIME
		_release_time = GROUND_KICK_RELEASE_TIME
		h_move.clear_y_velocity()
		play_anim(&"kick_with_ball" if _has_ball else &"kick")


func physics_step(delta: float) -> void:
	if _is_air:
		h_move.apply_air_steering(cmd_ctx.input_direction, delta)
		if not player.is_in_air():
			request_state(PlayerState.State.LAND)
			return
	else:
		# 地面踢球按原版 $07/$09 做 MODE_3 惯性减速
		h_move.decelerate(Types.PlayerDecelMode.MODE_3, delta)

	# 按时间点触发一次出球 / 开窗
	if not _action_triggered:
		if _has_ball:
			if state_time >= _release_time:
				_action_triggered = true
				if player.carried_ball != null:
					player.carried_ball.receive_kick(_create_kick_data())
		else:
			if state_time >= _window_time:
				_action_triggered = true
				player.set_pending_ball_launch(_create_kick_data())

	# 动作结束退出
	if is_anim_finished():
		var next_state := PlayerState.State.AIR_RECOVER if player.is_in_air() else PlayerState.State.IDLE
		request_state(next_state)


func _create_kick_data() -> BallKickData:
	var data := BallKickData.new()
	data.kick_direction = player.facing_direction
	data.endurance = player.endurance
	data.kicker = player
	return data


func exit() -> void:
	player.clear_pending_ball_launch()
