extends BallState

func enter(_data) -> void:
	ball.stomper = ball.carrier


func exit() -> void:
	ball.ball_horizontal_movement.clear_position_sync()
	ball.stomper = null

func physics_step(delta: float) -> void:
	if ball.carrier == null or ball.carrier.is_in_air():
		request_state(State.FREE)
		return
	var player_position: Vector2i = (
		ball.carrier.get_horizontal_position_integer()
	)

	ball.ball_horizontal_movement.set_horizontal_velocity(ball.carrier.get_horizontal_velocity()*20)
	ball.ball_horizontal_movement.sync_position(Vector2(player_position + Vector2i(0, DEFAULT_SYNC_Y_OFFSET)))
	
		
