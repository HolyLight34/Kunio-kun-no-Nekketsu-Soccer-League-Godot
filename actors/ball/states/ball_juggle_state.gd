extends BallState


const TARGET_X_OFFSET := 8.0
const X_CORRECTION_SPEED := 3.75 # 原 0.1875 × 20 (px/s)
const INITIAL_Z_VELOCITY := 60.0
const MAX_DURATION: float = 0.8  # 原 16 步 = 0.8 秒

var player: Player


func enter(_data) -> void:
	#ball.fc_logic_clock.pause()
	player = ball.carrier

	ball.ball_z_movement.launch(
		INITIAL_Z_VELOCITY
	)

		

func physics_step(_delta: float) -> void:
	if ball.carrier == null:
		request_state(State.FREE)
		return

	if state_time >= MAX_DURATION:
		request_state(State.FREE)
		return
	if ball.ball_z_movement.get_z_height() <= 0.0:
		request_state(State.CARRIED)
		return
	var player_position := player.get_logical_position()
	var player_velocity := player.get_horizontal_velocity()
	var facing_direction := player.get_facing_direction()

	# --------------------------------------------------------------------------
	# X 目标位置
	#
	# 颠球时足球目标位于角色面朝方向前方 8 像素。
	# --------------------------------------------------------------------------

	var target_x := (
		player_position.x
		+ facing_direction.x * TARGET_X_OFFSET
	)

	var target_x_int := floori(
		target_x
	)

	var ball_x_int := floori(
		ball.get_logical_position().x
	)

	# --------------------------------------------------------------------------
	# X 速度
	#
	# 每个逻辑 Tick 重新读取角色当前 X 速度，
	# 然后根据足球与目标位置的关系修正 ±0.1875。
	# --------------------------------------------------------------------------

	var x_velocity := player_velocity.x

	if ball_x_int < target_x_int:
		x_velocity += X_CORRECTION_SPEED

	elif ball_x_int > target_x_int:
		x_velocity -= X_CORRECTION_SPEED

	ball.ball_horizontal_movement.set_horizontal_velocity(
		Vector2(
			x_velocity,
			player_velocity.y
		)
	)

	# --------------------------------------------------------------------------
	# Y
	#
	# 与其他角色控球状态相同：
	#
	#     Ball Y = Player Y + 1
	# --------------------------------------------------------------------------

	ball.ball_horizontal_movement.sync_y_position(
		player_position.y + DEFAULT_SYNC_Y_OFFSET
	)
	

func exit() -> void:
	player = null
	ball.ball_horizontal_movement.clear_position_sync()
