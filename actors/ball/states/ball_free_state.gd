extends BallState

func enter(_data) -> void:
	z_move.bounce_enabled = true
	ball.ball_horizontal_movement.clear_position_sync()
	play_anim(default_anim)
	z_move.gravity_enabled = true
	ball.release_from_carrier()
	


func exit() -> void:
	pass

func physics_step(delta: float) -> void:
	if ball.player_interaction_enabled:
		return
	if z_move.is_falling():
		ball.player_interaction_enabled = true
