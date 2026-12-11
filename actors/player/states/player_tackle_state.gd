extends PlayerState


func enter(_data) -> void:
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(cmd_ctx.input_direction.x), 0.0))
	step_anim.play(default_anim)
	if cmd_ctx.input_direction == Vector2.ZERO:
		player.player_horizontal_movement.set_horizontal_velocity(5*player.facing_direction)
	else :
		player.player_horizontal_movement.set_horizontal_velocity(5*cmd_ctx.input_direction)
	
	pass
func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_1)
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.LAND)
	pass
func exit() -> void:
	pass
