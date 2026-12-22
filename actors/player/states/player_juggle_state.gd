extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	var dz_int = player.carried_ball.get_z_height_integer() - player.get_z_height_integer() 
	if dz_int < 0 or dz_int >= 16:
		play_anim("juggle_a")
	else :
		play_anim("juggle_b")
	pass

func physics_step(delta: float) -> void:
	if is_anim_finished():
		request_state(Types.PlayerStateType.RUN)
func exit() -> void:
	
	pass
