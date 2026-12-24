extends BallState

func enter(_data) -> void:
	ball.stomper = ball.carrier


func exit() -> void:
	ball.ball_horizontal_movement.clear_position_sync()
	ball.stomper = null

func physics_step(_delta: float) -> void:
	if ball.carrier == null or ball.carrier.is_in_air():
		request_state(State.FREE)
		return
	var player_position := ball.carrier.get_logical_position()

	ball.ball_horizontal_movement.set_horizontal_velocity(ball.carrier.get_horizontal_velocity())
	ball.ball_horizontal_movement.sync_position(player_position + Vector2(0.0, DEFAULT_SYNC_Y_OFFSET))
	
		
