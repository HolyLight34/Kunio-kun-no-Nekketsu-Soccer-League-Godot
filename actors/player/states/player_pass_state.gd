extends PlayerState

const PASS_WINDOW_TICK := 5             # 无球传球：0.20s 开启触球传球窗口
const PASS_WITH_BALL_RELEASE_TICK := 5  # 持球传球：0.20s 出球

## 无球传球：逻辑帧 -> BallContactBox shape_id
const PASS_BALL_SHAPES := {
	1: 22, # 0.00s
	5: 23, # 0.20s
}

## 持球传球：逻辑帧 -> BallContactBox shape_id
const PASS_WITH_BALL_SHAPES := {
	1: -1, # 0.00s（原版 $0A 持球传球起脚期间不触发球接触）
	5: 23, # 0.20s
}

## 角色-角色 受击shape_id
const PASS_PLAYER_SHAPE_ID := 1

var _has_ball: bool = false


func enter(_data) -> void:
	if player.is_in_air():
		h_move.stop_immediately()
	else:
		h_move.clear_y_velocity()
	_has_ball = player.carried_ball != null

	player.player_contact_box.shape_id = PASS_PLAYER_SHAPE_ID
	var shape_table := PASS_WITH_BALL_SHAPES if _has_ball else PASS_BALL_SHAPES
	player.ball_contact_box.shape_id = shape_table[1]

	step_anim.play(default_anim)


func logic_tick() -> void:
	if not player.is_in_air():
		h_move.decelerate(Types.PlayerDecelMode.MODE_3)

	# 1. 按逻辑帧切换 BallContactBox shape_id
	var shape_table := PASS_WITH_BALL_SHAPES if _has_ball else PASS_BALL_SHAPES
	if shape_table.has(state_tick):
		player.ball_contact_box.shape_id = shape_table[state_tick]

	# 2. 按逻辑帧触发出球 / 开窗
	if _has_ball:
		if state_tick == PASS_WITH_BALL_RELEASE_TICK and player.carried_ball != null:
			player.carried_ball.receive_pass(_create_pass_data())
	else:
		if state_tick == PASS_WINDOW_TICK:
			player.set_pending_ball_launch(_create_pass_data())

	# 3. 动作结束退出
	if step_anim.is_finished():
		var next_state := Types.PlayerStateType.AIR_RECOVER if player.is_in_air() else Types.PlayerStateType.IDLE
		request_state(next_state)


func exit() -> void:
	player.clear_pending_ball_launch()


func _create_pass_data() -> BallPassData:
	var target := (
		player.pass_target_detector.find_best_target()
	)

	if target != null:
		return BallPassData.from_position(
			target.get_logical_position()
		)

	return BallPassData.from_offset(
		player.pass_target_detector
			.get_default_target_offset()
	)
