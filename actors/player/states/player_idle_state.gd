extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	step_anim.play(default_anim)
func exit() -> void:
	pass

func logic_tick() -> void:
	z_move.update_ground_sink()
	h_move.decelerate(Types.PlayerDecelMode.MODE_4)
