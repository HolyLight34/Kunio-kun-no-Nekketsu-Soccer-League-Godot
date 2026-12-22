extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(cmd_ctx.input_direction.x), 0.0))
	play_anim(default_anim)

func physics_step(delta: float) -> void:
	z_move.update_ground_sink(2.5, delta)
	h_move.set_move_velocity(
		100,
		Vector2(player.facing_direction.x,cmd_ctx.input_direction.y
		).sign())
	if is_anim_finished():
		request_state(Types.PlayerStateType.RUN)

func exit() -> void:
	
	pass
