extends PlayerState
func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	play_anim(default_anim)
	

func exit() -> void:
	pass


func physics_step(delta: float) -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_1, delta)
	if cmd_ctx.input_direction != Vector2.ZERO:
		if cmd_ctx.input_direction.x != 0:
			request_state(PlayerState.State.CRAWL_HORIZONTAL)
		else :
			request_state(PlayerState.State.CRAWL_ROLL)
		return
	if is_anim_finished():
		request_state(PlayerState.State.LAND)
		

const CRAWL_SPEED: float = 80.0

func on_set_move_velocity() -> void:
	player.player_horizontal_movement.set_move_velocity(CRAWL_SPEED, player.input_component.move_dir)
	pass
