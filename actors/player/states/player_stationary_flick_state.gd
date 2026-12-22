extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	h_move.clear_y_velocity()
	player.carried_ball.receive_stationary_flick()
	play_anim(default_anim)
	


func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_3)
	if is_anim_finished():
		request_state(Types.PlayerStateType.IDLE)

func exit() -> void:
	pass
