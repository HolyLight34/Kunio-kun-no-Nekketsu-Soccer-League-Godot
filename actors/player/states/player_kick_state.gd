extends PlayerState

const AIR_KICK_JUMP_SPEED: float = 80.0
const GROUND_KICK_WINDOW_TICK := 5
const GROUND_KICK_RELEASE_TICK := 7
const AIR_KICK_WINDOW_TICK := 7         # 空中脚踢 $33：多 2 步起跳前摇
const AIR_KICK_RELEASE_TICK := 9        # 空中持球脚踢 $37：步 9 出球
const AIR_HEADER_WINDOW_TICK := 6       # 空中无球头球射门 $34：步 2 开启 shape 8（想顶出帧再击球可改 9）
const AIR_HEADER_RELEASE_TICK := 9      # 空中持球头球射门 $38：步 9 出球

var _has_ball: bool = false
var _is_air: bool = false
var _window_tick: int = GROUND_KICK_WINDOW_TICK
var _release_tick: int = GROUND_KICK_RELEASE_TICK


func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	_has_ball = player.carried_ball != null
	_is_air = player.is_in_air()

	if _is_air:
		h_move.halve_velocity()
		z_move.jump(AIR_KICK_JUMP_SPEED)
		if cmd_ctx.input_direction == Vector2.ZERO:
			_window_tick = AIR_KICK_WINDOW_TICK
			_release_tick = AIR_KICK_RELEASE_TICK
			play_anim(&"air_kick_with_ball" if _has_ball else &"air_kick")
		else:
			_window_tick = AIR_HEADER_WINDOW_TICK
			_release_tick = AIR_HEADER_RELEASE_TICK
			play_anim(&"air_header_with_ball" if _has_ball else &"air_header")
	else:
		_window_tick = GROUND_KICK_WINDOW_TICK
		_release_tick = GROUND_KICK_RELEASE_TICK
		h_move.clear_y_velocity()
		play_anim(&"kick_with_ball" if _has_ball else &"kick")


func logic_tick() -> void:
	if _is_air:
		h_move.apply_air_steering(cmd_ctx.input_direction)
		if not player.is_in_air():
			request_state(Types.PlayerStateType.LAND)
			return
	else:
		# 地面踢球按原版 $07/$09 做 MODE_3 惯性减速
		h_move.decelerate(Types.PlayerDecelMode.MODE_3)

	# 按逻辑帧触发出球 / 开窗
	if _has_ball:
		if state_tick == _release_tick and player.carried_ball != null:
			player.carried_ball.receive_kick(_create_kick_data())
	else:
		if state_tick == _window_tick:
			player.set_pending_ball_launch(_create_kick_data())

	# 动作结束退出
	if is_anim_finished():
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
