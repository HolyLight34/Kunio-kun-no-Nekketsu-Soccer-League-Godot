extends PlayerState

func enter(attack_direction: Vector2) -> void:
	#player.fc_logic_clock.pause()
	if player.facing_direction != attack_direction:
		play_anim("down_front")
	else :
		play_anim("down_back")
	play_anim(default_anim)

func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_6)
	if is_anim_finished():
		request_state(Types.PlayerStateType.IDLE)

func exit() -> void:
	
	pass
