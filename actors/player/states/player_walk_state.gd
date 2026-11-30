extends PlayerState

func enter(_data) -> void:
	step_anim.play(default_anim)
	pass


func exit() -> void:
	pass

func logic_tick() -> void:
	z_move.update_ground_sink(0.25)
	player.player_horizontal_movement.set_move_velocity(2.375,player.input_component.input_direction)
	pass
