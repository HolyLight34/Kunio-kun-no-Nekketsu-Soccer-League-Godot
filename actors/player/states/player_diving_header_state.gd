extends PlayerState

const HEADER_SPEED: float = 80.0
const HEADER_JUMP_SPEED: float = 60.0

func enter(_data):
	#player.fc_logic_clock.pause()
	player.player_horizontal_movement.set_horizontal_velocity(HEADER_SPEED * player.facing_direction)
	player.player_z_movement.jump(HEADER_JUMP_SPEED)
	play_anim(default_anim)
	await player.player_z_movement.landed
	request_state(Types.PlayerStateType.CRAWL)
	pass

func exit() -> void:
	player.clear_pending_ball_launch()


func physics_step(delta: float) -> void:
	player.player_horizontal_movement.apply_air_steering(cmd_ctx.input_direction, delta)
	pass
