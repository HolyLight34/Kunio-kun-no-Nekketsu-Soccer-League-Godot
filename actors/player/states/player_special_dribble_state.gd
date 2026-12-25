extends PlayerState

const DRIBBLE_INIT_SPEED: float = 80.0
const STOP_TIME: float = 0.15  # 原步 4 -> (4-1)*0.05：原地急停
const BURST_TIME: float = 0.30 # 原步 7 -> (7-1)*0.05：正向 4 倍速突进

var dir: Vector2
var init_speed: Vector2
var _stopped: bool = false
var _bursted: bool = false

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	_stopped = false
	_bursted = false
	var input_y := cmd_ctx.input_direction.y
	dir = Vector2(player.facing_direction.x, -input_y)
	player.player_horizontal_movement.set_move_velocity(DRIBBLE_INIT_SPEED, dir)
	init_speed = player.player_horizontal_movement.get_horizontal_velocity()

	if dir.y < 0:
		play_anim(&"special_dribble2")
	else:
		play_anim(&"special_dribble1")

func physics_step(_delta: float) -> void:
	if is_anim_finished():
		request_state(PlayerState.State.RUN)
		return

	if not _stopped and state_time >= STOP_TIME:
		_stopped = true
		player.player_horizontal_movement.stop_immediately()
	if not _bursted and state_time >= BURST_TIME:
		_bursted = true
		var burst := Vector2(init_speed.x, -init_speed.y) * 4.0
		player.player_horizontal_movement.set_horizontal_velocity(burst)

func exit() -> void:
	pass
