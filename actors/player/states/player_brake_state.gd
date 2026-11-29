extends PlayerState


func enter(_data):
	step_anim.play(default_anim)
	pass
func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_1)
	if h_move.horizontal_velocity_raw == Vector2i.ZERO:
		request_state(Types.PlayerStateType.IDLE)
func exit() -> void:
	pass
