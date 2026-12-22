extends PlayerState

const ELBOW_SPEED: float = 80.0

func enter(_data) -> void:
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(cmd_ctx.input_direction.x), 0.0))
		h_move.set_move_velocity(ELBOW_SPEED, cmd_ctx.input_direction)
	play_anim(default_anim)
func physics_step(delta: float) -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_1, delta)
	if is_anim_finished():
		var next_state := Types.PlayerStateType.AIR_RECOVER if player.is_in_air() else Types.PlayerStateType.IDLE
		request_state(next_state)
func exit() -> void:
	pass
