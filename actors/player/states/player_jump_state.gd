extends PlayerState


func enter(_data):
	#player.fc_logic_clock.pause()
	z_move.set_gravity(200)
	play_anim(default_anim)
	if not player.is_in_air():
		z_move.jump(80)
		h_move.halve_y_velocity()
	await z_move.landed
	request_state(Types.PlayerStateType.LAND)
func exit():
	pass
#func physics_step(delta: float) -> void:
#	h_move.apply_air_steering(cmd_ctx.input_direction, delta)
#	pass



func _is_reverse_direction_pressed() -> bool:
	var move_dir := cmd_ctx.input_direction
	var facing_dir := player.facing_direction

	return (
		move_dir.x != 0.0
		and signf(move_dir.x) == -signf(facing_dir.x)
	)
