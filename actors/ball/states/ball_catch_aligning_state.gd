extends BallState


const TARGET_X_OFFSET := 10.0
const X_CORRECTION_SPEED := 10.0 # 原 0.5 × 20 (px/s)
const CATCH_Z_BOOST := 10.0      # 原 0.5 × 20 (px/s)


var player: Player
var _last_player_vz: float = 0.0


func enter(_data) -> void:
	#ball.fc_logic_clock.pause()
	player = ball.carrier
	if player == null:
		return

	_last_player_vz = player.get_z_velocity()
	ball.ball_z_movement.launch(_last_player_vz + CATCH_Z_BOOST)

	# 进入当帧立刻把 XY 速度和同步对齐，绝不残留旧速度
	_sync_horizontal_to_player()


func physics_step(delta: float) -> void:
	if ball.carrier == null or player == null:
		request_state(State.FREE)
		return

	var player_z := player.get_z_height_integer()
	if ball.get_z_height_integer() <= player_z:
		request_state(State.CARRIED)
		return

	# 角色在空中再次被托起（如空中传球/踢球调用 jump）时，同步球的上升 Z 速度
	var player_vz := player.get_z_velocity()
	if player_vz > 0.0 and player_vz > _last_player_vz:
		ball.ball_z_movement.launch(player_vz + CATCH_Z_BOOST)
	_last_player_vz = player_vz

	_sync_horizontal_to_player()


func exit() -> void:
	ball.ball_horizontal_movement.clear_position_sync()
	player = null
	_last_player_vz = 0.0


## 纯对齐函数：根据角色当前位置和速度，设置球的 XY 修正速度与同步。
func _sync_horizontal_to_player() -> void:
	var player_position :Vector2i= player.get_horizontal_position_integer()
	var player_velocity := player.get_horizontal_velocity()
	var facing_direction := player.get_facing_direction()

	var target_x := player_position.x + facing_direction.x * TARGET_X_OFFSET
	var ball_x := ball.get_horizontal_position_integer().x

	var x_velocity := player_velocity.x
	if ball_x < target_x:
		x_velocity += X_CORRECTION_SPEED
	elif ball_x > target_x:
		x_velocity -= X_CORRECTION_SPEED

	ball.ball_horizontal_movement.set_horizontal_velocity(
		Vector2(x_velocity, player_velocity.y)
	)
	ball.ball_horizontal_movement.sync_y_position(
		player_position.y + DEFAULT_SYNC_Y_OFFSET
	)
