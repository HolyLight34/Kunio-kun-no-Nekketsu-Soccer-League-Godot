extends PlayerState


func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(cmd_ctx.input_direction.x), 0.0))
	step_anim.play(default_anim)
	if cmd_ctx.input_direction == Vector2.ZERO:
		h_move.set_move_velocity(5.0, player.facing_direction)
	else :
		h_move.set_move_velocity(5.0, cmd_ctx.input_direction)
	
	pass
func logic_tick() -> void:
	if h_move.horizontal_velocity_raw == Vector2i.ZERO or step_anim.is_finished():
		request_state(Types.PlayerStateType.LAND)
		return
	h_move.decelerate(Types.PlayerDecelMode.MODE_1)

func exit() -> void:
	pass
