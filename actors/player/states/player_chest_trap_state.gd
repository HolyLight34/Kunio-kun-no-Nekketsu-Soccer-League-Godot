extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	var dz_int = player.carried_ball.get_z_height_integer() - player.get_z_height_integer() 
	if dz_int < 0 or dz_int >= 16:
		play_anim("chest_trap_a")
	else :
		play_anim("chest_trap_b")
	pass


func exit() -> void:
	pass


func physics_step(delta: float) -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_3, delta)
	if player.carried_ball.get_z_height_integer() == 0:
		request_state(Types.PlayerStateType.IDLE)
	pass
