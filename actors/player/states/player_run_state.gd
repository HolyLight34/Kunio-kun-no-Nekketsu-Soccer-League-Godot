extends PlayerState

func enter(_data) -> void:
	h_move.set_move_velocity(
		3,
		Vector2(player.facing_direction.x,player.input_component.input_direction.y
		).sign())
	if player.input_component.input_direction.x != 0 and player.input_component.input_direction.y == 0:
		player.set_facing_direction(player.input_component.input_direction)
	step_anim.play(default_anim)

func logic_tick() -> void:
	z_move.update_ground_sink(0.125)
	h_move.set_move_velocity(
		3,
		Vector2(player.facing_direction.x,player.input_component.input_direction.y
		).sign())

func exit() -> void:
	
	pass
