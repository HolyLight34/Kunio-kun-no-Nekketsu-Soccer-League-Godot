extends PlayerState

const FLICK_PREPARE_TIME: float = 0.15 # 原步 4 -> (4-1)*0.05
const FLICK_RELEASE_TIME: float = 0.20 # 原步 5 -> (5-1)*0.05
const STOMP_FLICK_START_OFFSET := Vector3i(0, 1, -6)
const FLICK_PREPARE_OFFSET := Vector3i(-12, -1, 10)

var _prepared: bool = false
var _released: bool = false


func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	_prepared = false
	_released = false
	h_move.clear_y_velocity()
	if player.is_stomping_ball and player.carried_ball != null:
		player.carried_ball.set_carry_offset(STOMP_FLICK_START_OFFSET)
	play_anim(default_anim)


func physics_step(delta: float) -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_3, delta)

	if not _prepared and state_time >= FLICK_PREPARE_TIME:
		_prepared = true
		if player.carried_ball != null:
			player.carried_ball.set_carry_offset(FLICK_PREPARE_OFFSET)
	if not _released and state_time >= FLICK_RELEASE_TIME:
		_released = true
		if player.carried_ball != null:
			player.carried_ball.receive_moving_flick(player)

	if is_anim_finished():
		request_state(PlayerState.State.IDLE)


func exit() -> void:
	pass
