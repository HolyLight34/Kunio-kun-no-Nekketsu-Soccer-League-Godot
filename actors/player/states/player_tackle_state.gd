extends PlayerState


const TACKLE_SPEED: float = 100.0

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(cmd_ctx.input_direction.x), 0.0))
	play_anim(default_anim)
	if cmd_ctx.input_direction == Vector2.ZERO:
		h_move.set_move_velocity(TACKLE_SPEED, player.facing_direction)
	else :
		h_move.set_move_velocity(TACKLE_SPEED, cmd_ctx.input_direction)
	
	pass
func physics_step(delta: float) -> void:
	if h_move.horizontal_velocity.is_zero_approx() or is_anim_finished():
		request_state(Types.PlayerStateType.LAND)
		return
	h_move.decelerate(Types.PlayerDecelMode.MODE_1, delta)

func exit() -> void:
	pass
