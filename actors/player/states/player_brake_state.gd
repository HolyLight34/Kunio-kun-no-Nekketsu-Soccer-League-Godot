extends PlayerState


func enter(_data):
	play_anim(default_anim)
	pass
func logic_tick() -> void:
	if h_move.horizontal_velocity.is_zero_approx():
		request_state(Types.PlayerStateType.IDLE)
		return
	h_move.decelerate(Types.PlayerDecelMode.MODE_2)
func exit() -> void:
	pass
