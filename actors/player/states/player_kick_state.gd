extends PlayerState

const KICK_WINDOW_TICK := 5             # 无球踢：0.20s 开启击球窗口
const KICK_WITH_BALL_RELEASE_TICK := 7  # 持球踢：0.30s 出球

var _has_ball: bool = false


func enter(_data) -> void:
	if player.is_in_air():
		h_move.stop_immediately()
		step_anim.play(&"jump", 2)
		z_move.jump(4)
		return

	h_move.clear_y_velocity()
	_play_kick_anim()


func _play_kick_anim() -> void:
	_has_ball = player.carried_ball != null
	step_anim.play(&"kick_with_ball" if _has_ball else &"kick")


func logic_tick() -> void:
	# 空中起脚前的过渡跳帧
	if step_anim.current_anim == &"jump":
		if step_anim.is_finished():
			state_tick = 1
			_play_kick_anim()
		return

	# 地面踢球按原版 $07/$09 做 MODE_3 惯性减速（空中不减速）
	if not player.is_in_air():
		h_move.decelerate(Types.PlayerDecelMode.MODE_3)

	# 按逻辑帧触发出球 / 开窗
	if _has_ball:
		if state_tick == KICK_WITH_BALL_RELEASE_TICK and player.carried_ball != null:
			player.carried_ball.receive_kick(_create_kick_data())
	else:
		if state_tick == KICK_WINDOW_TICK:
			player.set_pending_ball_launch(_create_kick_data())

	# 动作结束退出
	if step_anim.is_finished():
		var next_state := Types.PlayerStateType.AIR_RECOVER if player.is_in_air() else Types.PlayerStateType.IDLE
		request_state(next_state)


func _create_kick_data() -> BallKickData:
	var data := BallKickData.new()
	data.kick_direction = player.facing_direction
	data.endurance = player.endurance
	data.kicker = player
	return data


func exit() -> void:
	player.clear_pending_ball_launch()
