extends PlayerState

func enter(_data) -> void:
	step_anim.play(default_anim)
	pass

func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_4)
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.IDLE)
		return
func exit() -> void:
	
	pass
