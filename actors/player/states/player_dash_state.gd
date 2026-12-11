extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(cmd_ctx.input_direction.x), 0.0))
	step_anim.play(default_anim)

func logic_tick() -> void:
	z_move.update_ground_sink(0.125)
	h_move.set_move_velocity(
		5,
		Vector2(player.facing_direction.x,cmd_ctx.input_direction.y
		).sign())
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.RUN)

func exit() -> void:
	
	pass
