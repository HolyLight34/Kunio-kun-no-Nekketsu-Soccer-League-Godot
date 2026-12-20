extends BallState


const TEST_HEIGHT_THRESHOLD: int = 28
const RED_BALL_DECAY_INTERVAL: int = 4
const RED_BALL_MIN_POWER: int = 10

var shot_result: BallShotResult
var _is_red_ball: bool = false
var _gravity_released: bool = false


func enter(kick_data: BallKickData) -> void:
	ball.ball_horizontal_movement.clear_position_sync()
	_gravity_released = false

	# ================================================================
	# 1. 计算射门参数
	# ================================================================
	shot_result = ball.action_calculator.calculate_shot(
		ball.get_logical_position(),
		ball.get_z_height(),
		kick_data,
		TEST_HEIGHT_THRESHOLD
	)


	# ================================================================
	# 2. 初始化 Z 轴
	# ================================================================
	ball.ball_z_movement.gravity_enabled = false
	ball.ball_z_movement.set_z_height(shot_result.initial_z_height)
	ball.ball_z_movement.launch(shot_result.z_velocity*20)

	# ================================================================
	# 3. 初始化水平运动
	# ================================================================
	ball.ball_horizontal_movement.set_horizontal_position(shot_result.initial_position)
	ball.ball_horizontal_movement.set_horizontal_velocity(shot_result.horizontal_velocity*20)

	# ================================================================
	# 4. 初始化动画与攻击数据（白球伤害 5，高空红球伤害 7）
	# ================================================================
	_is_red_ball = shot_result.height_category == BallShotResult.ShotHeightCategory.HIGH_AIR

	ball.current_attack_data = _create_ball_attack_data(
		kick_data
	)

	if _is_red_ball:
		step_anim.play(default_anim)


func logic_tick() -> void:
	# 高空红球飞行期间：每 4 个逻辑帧威力 -1，保底 10
	if ball.current_attack_data != null and state_tick % RED_BALL_DECAY_INTERVAL == 0:
		ball.current_attack_data.power = maxi(
			RED_BALL_MIN_POWER,
			ball.current_attack_data.power - 1
		)

	if not _gravity_released and state_tick > shot_result.duration_ticks:
		_gravity_released = true
		ball.ball_z_movement.gravity_enabled = true

		if _is_red_ball:
			if not ball.ball_z_movement.landed.is_connected(_on_red_ball_landed):
				ball.ball_z_movement.landed.connect(_on_red_ball_landed, CONNECT_ONE_SHOT)
			return

		request_state(State.FREE)


func _on_red_ball_landed() -> void:
	ball.ball_horizontal_movement.set_horizontal_velocity(
		shot_result.horizontal_velocity * 40
	)
	ball.ball_z_movement.launch(80)
	request_state(State.FREE)


func exit() -> void:
	if ball.ball_z_movement.landed.is_connected(_on_red_ball_landed):
		ball.ball_z_movement.landed.disconnect(_on_red_ball_landed)
	ball.current_attack_data = null
	ball.ball_z_movement.gravity_enabled = true


func _create_ball_attack_data(
	kick_data: BallKickData
) -> BallAttackData:
	var data := BallAttackData.new()
	data.kicker = kick_data.kicker
	data.attack_direction = kick_data.kick_direction
	data.power = shot_result.power
	data.damage = shot_result.damage
	data.knockback_z_velocity = shot_result.knockback_z_velocity
	return data
