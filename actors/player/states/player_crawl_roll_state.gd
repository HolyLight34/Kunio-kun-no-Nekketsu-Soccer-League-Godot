extends PlayerState

const ROLL_SPEED: float = 60.0

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	play_anim(default_anim)
	player.player_horizontal_movement.set_horizontal_velocity(
		Vector2(0.0, ROLL_SPEED * cmd_ctx.input_direction.y)
	)
	

func exit() -> void:
	pass


func physics_step(delta: float) -> void:
	if is_anim_finished():
		if cmd_ctx.input_direction.y != 0:
			player.player_horizontal_movement.set_horizontal_velocity(
				Vector2(0.0, ROLL_SPEED * cmd_ctx.input_direction.y)
			)
			play_anim(default_anim)
			return
		request_state(Types.PlayerStateType.CRAWL)
		
