extends BallState


const DEFAULT_CARRY_OFFSET := Vector3i(12, DEFAULT_SYNC_Y_OFFSET, 0)

var carry_offset: Vector3i = DEFAULT_CARRY_OFFSET


func enter(_data) -> void:
	#ball.fc_logic_clock.pause()
	carry_offset = DEFAULT_CARRY_OFFSET
	# 携带期间足球 Z 不执行自身重力，高度与速度由持球角色同步。
	ball.ball_z_movement.gravity_enabled = false
	ball.ball_z_movement.set_z_velocity(0.0)

	if ball.carrier != null:
		_sync_to_carrier()


func exit() -> void:
	carry_offset = DEFAULT_CARRY_OFFSET
	ball.ball_horizontal_movement.clear_position_sync()
	ball.ball_z_movement.clear_z_position_sync()


func set_carry_offset(offset: Vector3i) -> void:
	carry_offset = offset
	if ball.carrier != null:
		_sync_to_carrier()


func physics_step(delta: float) -> void:
	# 没有持球角色时回到自由状态。
	if ball.carrier == null:
		request_state(State.FREE)
		return

	_sync_to_carrier()


## 将球的水平/垂直位置与速度同步到当前持球角色。
func _sync_to_carrier() -> void:
	var player_position: Vector2i = ball.carrier.get_horizontal_position_integer()
	var facing_direction: Vector2 = ball.carrier.get_facing_direction()

	var target_position := Vector2i(
		player_position.x + roundi(facing_direction.x * carry_offset.x),
		player_position.y + carry_offset.y
	)

	ball.ball_horizontal_movement.set_horizontal_velocity(ball.carrier.get_horizontal_velocity())
	ball.ball_horizontal_movement.sync_position(Vector2(target_position))
	ball.ball_z_movement.set_z_velocity(ball.carrier.get_z_velocity())
	ball.ball_z_movement.sync_z_position(float(maxi(0, ball.carrier.get_z_height_integer() + carry_offset.z)))
