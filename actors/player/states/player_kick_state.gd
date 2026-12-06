extends PlayerState

const KICK_WINDOW_TICK := 5             # 无球踢：0.20s 开启击球窗口
const KICK_WITH_BALL_RELEASE_TICK := 7  # 持球踢：0.30s 出球

## 无球踢：逻辑帧 -> BallContactDetector shape_id
const KICK_BALL_SHAPES := {
	1: 5,  # 0.00s
	4: 6,  # 0.15s
	5: 7,  # 0.20s
}

## 持球踢：逻辑帧 -> BallContactDetector shape_id
const KICK_WITH_BALL_SHAPES := {
	1: -1, # 0.00s
	5: 6,  # 0.20s
	7: 7,  # 0.30s
}
## 角色-角色 受击shape_id
const KICK_PLAYER_SHAPE_ID := 1

var _has_ball: bool = false


func enter(_data) -> void:
	h_move.stop_immediately()
	player.player_contact_detector.shape_id = KICK_PLAYER_SHAPE_ID

	if player.is_in_air():
		step_anim.play(&"jump", 2)
		z_move.jump(4)
		return

	_play_kick_anim()


func _play_kick_anim() -> void:
	state_tick = 0
	_has_ball = player.carried_ball != null
	var kick_anim := &"kick_with_ball" if _has_ball else &"kick"
	step_anim.play(kick_anim)

	var shape_table := KICK_WITH_BALL_SHAPES if _has_ball else KICK_BALL_SHAPES
	player.ball_contact_detector.shape_id = shape_table[1]


func logic_tick() -> void:
	# 空中起脚前的过渡跳帧
	if step_anim.current_anim == &"jump":
		if step_anim.is_finished():
			_play_kick_anim()
		return

	# 1. 按逻辑帧切换 BallContactDetector shape_id
	var shape_table := KICK_WITH_BALL_SHAPES if _has_ball else KICK_BALL_SHAPES
	if shape_table.has(state_tick):
		player.ball_contact_detector.shape_id = shape_table[state_tick]

	# 2. 按逻辑帧触发出球 / 开窗
	if _has_ball:
		if state_tick == KICK_WITH_BALL_RELEASE_TICK and player.carried_ball != null:
			player.carried_ball.receive_kick(_create_kick_data())
	else:
		if state_tick == KICK_WINDOW_TICK:
			player.set_pending_ball_launch(_create_kick_data())

	# 3. 动作结束退出
	if step_anim.is_finished():
		var next_state := Types.PlayerStateType.JUMP if player.is_in_air() else Types.PlayerStateType.IDLE
		request_state(next_state)


func _create_kick_data() -> BallKickData:
	var data := BallKickData.new()
	data.kick_direction = player.facing_direction
	data.endurance = player.endurance
	data.kicker = player
	return data


func exit() -> void:
	player.clear_pending_ball_launch()
