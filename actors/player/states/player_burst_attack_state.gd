extends PlayerState
const BURST_SPEED: float = 140.0
const BURST_JUMP_SPEED: float = 40.0
const BURST_HANG_TIME: float = 0.2
const BURST_FALL_GRAVITY: float = 600.0

var dir: Vector2
var _fall_triggered := false
func enter(_data) -> void:
	_fall_triggered = false
	#player.fc_logic_clock.pause()
	dir = cmd_ctx.input_direction
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0.0:
			player.set_facing_direction(Vector2(signf(dir.x), 0.0))
	player.player_z_movement.jump(BURST_JUMP_SPEED, BURST_HANG_TIME)
	play_anim(default_anim)
	if cmd_ctx.input_direction != Vector2.ZERO:
		player.player_horizontal_movement.set_move_velocity(BURST_SPEED, dir)
	else :
		player.player_horizontal_movement.set_move_velocity(BURST_SPEED, player.facing_direction)

func physics_step(delta: float) -> void:
	h_move.apply_air_steering(cmd_ctx.input_direction, delta)
	if not _fall_triggered and z_move.is_falling():
		_fall_triggered = true
		z_move.set_gravity(BURST_FALL_GRAVITY)
		h_move.halve_velocity()
	if not player.is_in_air():
		request_state(Types.PlayerStateType.LAND)
func exit() -> void:
	pass
