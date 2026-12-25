extends PlayerState

const AIR_PASS_JUMP_SPEED: float = 80.0
const GROUND_PASS_WINDOW_TIME: float = 0.20   # 原步 5 -> (5-1)*0.05
const GROUND_PASS_RELEASE_TIME: float = 0.20  # 原步 5 -> (5-1)*0.05
const AIR_PASS_WINDOW_TIME: float = 0.05      # 原步 2 -> (2-1)*0.05
const AIR_PASS_RELEASE_TIME: float = 0.15     # 原步 4 -> (4-1)*0.05
const AIR_HEADER_RELEASE_TIME: float = 0.40   # 原步 9 -> (9-1)*0.05
const AIR_HEADER_MIN_DZ := 16                 # 原版 $8A02：ball_z - player_z >= 16 走高位头传

var _has_ball: bool = false
var _is_air: bool = false
var _release_time: float = GROUND_PASS_RELEASE_TIME
var _action_triggered: bool = false


func enter(_data) -> void:
	_has_ball = player.carried_ball != null
	_is_air = player.is_in_air()
	_action_triggered = false

	if _is_air:
		h_move.halve_velocity()
		z_move.jump(AIR_PASS_JUMP_SPEED)
		if _has_ball:
			var dz := player.carried_ball.get_z_height() - player.get_z_height()
			if dz >= AIR_HEADER_MIN_DZ:
				_release_time = AIR_HEADER_RELEASE_TIME
				play_anim(&"air_header_with_ball")
			else:
				_release_time = AIR_PASS_RELEASE_TIME
				play_anim(&"air_pass_with_ball")
		else:
			play_anim(&"air_header")
	else:
		_release_time = GROUND_PASS_RELEASE_TIME
		h_move.clear_y_velocity()
		play_anim(&"pass")


func physics_step(delta: float) -> void:
	if _is_air:
		h_move.apply_air_steering(cmd_ctx.input_direction, delta)
		if not player.is_in_air():
			request_state(PlayerState.State.LAND)
			return
	else:
		h_move.decelerate(Types.PlayerDecelMode.MODE_3, delta)

	# 按时间点触发一次出球 / 开窗
	if not _action_triggered:
		if _has_ball:
			if state_time >= _release_time:
				_action_triggered = true
				if player.carried_ball != null:
					player.carried_ball.receive_pass(_create_pass_data())
		else:
			var window_time := AIR_PASS_WINDOW_TIME if _is_air else GROUND_PASS_WINDOW_TIME
			if state_time >= window_time:
				_action_triggered = true
				player.set_pending_ball_launch(_create_pass_data())

	# 动作结束退出
	if is_anim_finished():
		var next_state := PlayerState.State.AIR_RECOVER if player.is_in_air() else PlayerState.State.IDLE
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
