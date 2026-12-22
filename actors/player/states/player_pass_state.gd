extends PlayerState

const AIR_PASS_JUMP_SPEED: float = 80.0
const GROUND_PASS_WINDOW_TICK := 5       # 地面无球传球：0.20s 开启触球传球窗口
const GROUND_PASS_RELEASE_TICK := 5      # 地面持球传球：0.20s 出球
const AIR_PASS_WINDOW_TICK := 2          # 空中无球头传 $35：步 2 开启 shape 8
const AIR_PASS_RELEASE_TICK := 4         # 空中持球脚传 $39：步 4 出球
const AIR_HEADER_RELEASE_TICK := 9       # 空中持球高位头传 $3A：步 9 出球
const AIR_HEADER_MIN_DZ := 16            # 原版 $8A02：ball_z - player_z >= 16 走高位头传

var _has_ball: bool = false
var _is_air: bool = false
var _release_tick: int = GROUND_PASS_RELEASE_TICK


func enter(_data) -> void:
	_has_ball = player.carried_ball != null
	_is_air = player.is_in_air()

	if _is_air:
		h_move.halve_velocity()
		z_move.jump(AIR_PASS_JUMP_SPEED)
		if _has_ball:
			var dz := player.carried_ball.get_z_height_integer() - player.get_z_height_integer()
			if dz >= AIR_HEADER_MIN_DZ:
				_release_tick = AIR_HEADER_RELEASE_TICK
				play_anim(&"air_header_with_ball")
			else:
				_release_tick = AIR_PASS_RELEASE_TICK
				play_anim(&"air_pass_with_ball")
		else:
			play_anim(&"air_header")
	else:
		_release_tick = GROUND_PASS_RELEASE_TICK
		h_move.clear_y_velocity()
		play_anim(&"pass")


func logic_tick() -> void:
	if _is_air:
		h_move.apply_air_steering(cmd_ctx.input_direction)
		if not player.is_in_air():
			request_state(Types.PlayerStateType.LAND)
			return
	else:
		h_move.decelerate(Types.PlayerDecelMode.MODE_3)

	# 按逻辑帧触发出球 / 开窗
	if _has_ball:
		if state_tick == _release_tick and player.carried_ball != null:
			player.carried_ball.receive_pass(_create_pass_data())
	else:
		var window_tick := AIR_PASS_WINDOW_TICK if _is_air else GROUND_PASS_WINDOW_TICK
		if state_tick == window_tick:
			player.set_pending_ball_launch(_create_pass_data())

	# 动作结束退出
	if is_anim_finished():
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
