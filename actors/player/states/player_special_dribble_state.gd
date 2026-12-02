extends PlayerState

var dir: Vector2
var init_speed: Vector2
var _tick: int = 0

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	_tick = 0
	var input_y := player.input_component.input_direction.y
	dir = Vector2(player.facing_direction.x, -input_y)
	player.player_horizontal_movement.set_move_velocity(4, dir)
	init_speed = player.player_horizontal_movement.get_horizontal_velocity()

	if dir.y < 0:
		step_anim.play(&"special_dribble2")
	else:
		step_anim.play(&"special_dribble1")

func logic_tick() -> void:
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.RUN)
		return

	_tick += 1
	if _tick == 4:
		# Tick 4~6：原地急停 3 步
		player.player_horizontal_movement.stop_immediately()
	elif _tick == 7:
		# Tick 7~8：正向 4 倍速突进 2 步
		var burst := Vector2(init_speed.x, -init_speed.y) * 4.0
		player.player_horizontal_movement.set_horizontal_velocity(burst)

func exit() -> void:
	player.close_player_contact_window()
