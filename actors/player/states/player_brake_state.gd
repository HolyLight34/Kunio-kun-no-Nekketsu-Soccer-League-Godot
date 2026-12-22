extends PlayerState


func enter(_data):
	play_anim(default_anim)
	pass
func physics_step(delta: float) -> void:
	if h_move.horizontal_velocity.is_zero_approx():
		request_state(Types.PlayerStateType.IDLE)
		return
	h_move.decelerate(Types.PlayerDecelMode.MODE_2, delta)
func exit() -> void:
	pass
