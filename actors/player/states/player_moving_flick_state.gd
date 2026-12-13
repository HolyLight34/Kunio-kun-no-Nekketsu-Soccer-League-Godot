extends PlayerState

const FLICK_PREPARE_TICK := 4
const FLICK_RELEASE_TICK := 5
const STOMP_FLICK_START_OFFSET := Vector3i(0, 1, -6)
const FLICK_PREPARE_OFFSET := Vector3i(-12, -1, 10)


func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	h_move.clear_y_velocity()
	if player.is_stomping_ball and player.carried_ball != null:
		player.carried_ball.set_carry_offset(STOMP_FLICK_START_OFFSET)
	step_anim.play(default_anim)


func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_3)

	if state_tick == FLICK_PREPARE_TICK and player.carried_ball != null:
		player.carried_ball.set_carry_offset(FLICK_PREPARE_OFFSET)
	elif state_tick == FLICK_RELEASE_TICK and player.carried_ball != null:
		player.carried_ball.receive_moving_flick(player)

	if step_anim.is_finished():
		request_state(Types.PlayerStateType.IDLE)


func exit() -> void:
	pass
