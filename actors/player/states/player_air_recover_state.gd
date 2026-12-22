extends PlayerState

func enter(_data) -> void:
	play_anim(default_anim)
	pass


func logic_tick() -> void:
	if not z_move.is_in_air:
		request_state(Types.PlayerStateType.LAND)
	pass


func exit() -> void:
	pass
