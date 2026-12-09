extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	step_anim.play(default_anim)
	
func logic_tick() -> void:
	if step_anim.is_finished():
		var next_state := Types.PlayerStateType.AIR_RECOVER if player.is_in_air() else Types.PlayerStateType.IDLE
		request_state(next_state)
func exit() -> void:
	pass
