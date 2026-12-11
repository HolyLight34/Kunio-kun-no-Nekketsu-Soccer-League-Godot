extends PlayerState
var dir: Vector2
var _fall_triggered := false
func enter(_data) -> void:
	_fall_triggered = false
	player.fc_logic_clock.pause()
	dir = cmd_ctx.input_direction
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(dir.x), 0.0))
	if cmd_ctx.input_direction != Vector2.ZERO:
		player.player_horizontal_movement.set_move_velocity(6,dir)
	else :
		player.player_horizontal_movement.set_move_velocity(6,player.facing_direction)
	
	player.player_z_movement.jump(2,4)
	step_anim.play(default_anim)
	if cmd_ctx.input_direction != Vector2.ZERO:
		player.player_horizontal_movement.set_move_velocity(6,dir)
	else :
		player.player_horizontal_movement.set_move_velocity(6,player.facing_direction)

func logic_tick() -> void:
	if not _fall_triggered and z_move.is_falling():
		_fall_triggered = true
		z_move.set_gravity(1.5)
		h_move.set_horizontal_velocity(h_move.get_horizontal_velocity() * 0.5)
	if not player.is_in_air():
		request_state(Types.PlayerStateType.LAND)
func exit() -> void:
	pass
