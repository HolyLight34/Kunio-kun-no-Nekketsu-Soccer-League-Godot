extends BallState

## 倒钩前的足球挑起阶段（60Hz 现代实现，单位：px / s）。
##
## 将足球朝角色倒钩出脚点挑起，随后由角色动画触发正式射门覆盖速度。

## 挑球到位耗时（秒，对应原版 8 步 = 0.4s，略早于 0.45s 出脚）。
const FLICK_DURATION: float = 0.4

## 挑球基础向上速度（px/s，对应原版 +4.0 × 20，与角色倒钩起跳速度一致）。
const BASE_Z_VELOCITY: float = 80.0

## 倒钩出脚点的目标偏移（面朝左时 X = +8，面朝右时 X = -8；Z = 28 已含原版 4px 偏移）。
const FLICK_OFFSET := Vector3(8.0, -1.0, 28.0)


func enter(_data) -> void:
	ball.ball_z_movement.gravity_enabled = true
	_launch_flick()


func exit() -> void:
	pass


func physics_step(delta: float) -> void:
	if ball.carrier == null:
		request_state(State.FREE)
		return


func _launch_flick() -> void:
	var player := ball.carrier
	if player == null:
		push_warning("BallBicycleKickFlickState: 进入挑球状态时没有 carrier")
		return

	var old_pos: Vector2 = ball.ball_horizontal_movement.get_horizontal_position()
	var old_z: float = ball.ball_z_movement.get_z_height()

	var player_pos: Vector2 = player.get_logical_position()
	var player_z: float = player.get_z_height()
	var player_vel: Vector2 = player.get_horizontal_velocity()

	var x_sign: float = 1.0 if player.get_facing_direction().x < 0.0 else -1.0
	var target_pos := player_pos + Vector2(FLICK_OFFSET.x * x_sign, FLICK_OFFSET.y)
	var target_z := player_z + FLICK_OFFSET.z

	var new_vel := player_vel + (target_pos - old_pos) / FLICK_DURATION
	var new_vz := BASE_Z_VELOCITY + (target_z - old_z - 8.0) / FLICK_DURATION

	ball.ball_horizontal_movement.set_horizontal_velocity(new_vel)
	ball.ball_z_movement.launch(new_vz)
