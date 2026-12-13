extends PlayerState


func enter(_data):
	step_anim.play(default_anim)
	pass
func logic_tick() -> void:
	if h_move.horizontal_velocity_raw == Vector2i.ZERO:
		request_state(Types.PlayerStateType.IDLE)
		return
	h_move.decelerate(Types.PlayerDecelMode.MODE_2)
func exit() -> void:
	pass
