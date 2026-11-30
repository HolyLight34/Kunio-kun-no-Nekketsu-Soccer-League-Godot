extends PlayerState

func enter(attack_direction: Vector2) -> void:
	#player.fc_logic_clock.pause()
	if player.facing_direction != attack_direction:
		step_anim.play("down_front")
	else :
		step_anim.play("down_back")
	step_anim.play(default_anim)

func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_4)
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.IDLE)

func exit() -> void:
	
	pass
