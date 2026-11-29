extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	player.carried_ball.receive_stationary_flick()
	step_anim.play(default_anim)
	


func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_4)
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.IDLE)

func exit() -> void:
	pass
