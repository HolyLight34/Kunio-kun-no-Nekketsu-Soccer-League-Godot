extends BallState

func enter(_data) -> void:
	
	pass
	


func exit() -> void:
	ball.ball_horizontal_movement.clear_position_sync()
	ball.carrier.on_stomp_ball_ended()

func logic_tick() -> void:
		# --------------------------------------------------------------------------
	if ball.carrier.is_in_air():
		
		request_state(State.FREE)
		return
	var player_position: Vector2i = (
		ball.carrier.get_horizontal_position_integer()
	)

	# --------------------------------------------------------------------------
	# 计算携带位置
	#
	# X：
	#     角色面朝方向前方 12 像素
	#
	# Y：
	#     角色逻辑 Y + 控球偏移
	# --------------------------------------------------------------------------


	# --------------------------------------------------------------------------
	# 同步足球水平位置
	#
	# 携带期间足球保持在角色对应的控球位置。
	# --------------------------------------------------------------------------
	ball.ball_horizontal_movement.set_horizontal_velocity(ball.carrier.get_horizontal_velocity())
	ball.ball_horizontal_movement.sync_position(
		player_position + Vector2i(0, DEFAULT_SYNC_Y_OFFSET)
	)
	
		
