class_name BallActionCalculator
extends RefCounted


## =============================================================================
## BallActionCalculator
##
## FC 足球动作参数计算器。
##
## 当前实现：
## - 射门场区判断
## - 射门高度分类
## - XY 射门方向及速度
## - Z 高度及初速度（含负 Z 清整数、0..7 钳制到 8 + 原小数）
## - 射门初始威力（白球 +10 / 高空红球 +20，上限 255）
## - 无重力持续时间
## - 初始预推进
##
## 不负责修改足球实体、运动组件或状态机。
## =============================================================================


## 射门初始化时提前推进的步数（20Hz 逻辑步，对应 0.1 秒）。
const INITIAL_ADVANCE_TICKS: int = 2
const INITIAL_ADVANCE_TIME: float = 0.1

## 射门的水平速度大小（px/s，对应原版 8 × 20）。
const SHOT_HORIZONTAL_SPEED: float = 160.0
const SHOT_SPEED_PER_TICK: float = 8.0

## 射门模式持续时间（20Hz 逻辑步）。
const NORMAL_DURATION: int = 16
const DOWNWARD_DURATION: int = 24

## 向左进攻的射门场区边界。
const SHOT_ZONE_1: float = 112.0
const SHOT_ZONE_2: float = 304.0
const SHOT_ZONE_3: float = 608.0

## 高空射门 Z 初速度（px/s，对应原版 -8 / +1 × 20）。
const DOWNWARD_Z_VELOCITY: float = -160.0
const UPWARD_Z_VELOCITY: float = 20.0

## 击飞 Z 初速度（px/s，对应原版 4 / 12 × 20）。
const NORMAL_KNOCKBACK_Z_VELOCITY: float = 80.0
const HIGH_AIR_KNOCKBACK_Z_VELOCITY: float = 240.0

## 普通射门最低高度（Bank $09:$BC50）。
const NORMAL_SHOT_MIN_Z: float = 8.0

## FC 射门威力加成与上限（Bank $09:$BD0F）。
const NORMAL_SHOT_POWER_BONUS: int = 10
const HIGH_AIR_SHOT_POWER_BONUS: int = 20
const MAX_SHOT_POWER: int = 255


var _field_data: BallFieldData


## =============================================================================
## 初始化
## =============================================================================

func setup(field_data: BallFieldData) -> void:
	_field_data = field_data


## =============================================================================
## 射门计算
## =============================================================================

## height_threshold 由当前难度决定。
func calculate_shot(
	ball_position: Vector2,
	ball_height: float,
	data: BallKickData,
	height_threshold: int
) -> BallShotResult:
	var result := BallShotResult.new()
	var z_integer: int = floori(ball_height)

	if _field_data == null:
		result.is_valid = false
		push_error("BallActionCalculator: 场地数据尚未初始化")
		return result

	if data.kick_direction.x == 0.0:
		result.is_valid = false
		push_warning("BallActionCalculator: 无效的进攻方向")
		return result

	var attack_direction: Vector2 = data.kick_direction

	# ================================================================
	# 1. 射门场区
	# ================================================================
	result.shot_mode = _get_shot_mode(
		ball_position.x,
		attack_direction,
		z_integer,
		height_threshold,
	)

	# ================================================================
	# 2. 统一计算 XY 方向和速度
	# ================================================================
	var goal_target: Vector2 = _get_goal_center(attack_direction)
	var to_goal := goal_target - ball_position
	result.direction = to_goal.normalized() if not to_goal.is_zero_approx() else attack_direction.normalized()

	result.horizontal_velocity = result.direction * SHOT_HORIZONTAL_SPEED

	# ================================================================
	# 3. 根据 Z 整数部分确定高度分类
	# ================================================================
	result.height_category = _get_height_category(
		z_integer,
		height_threshold
	)

	# ================================================================
	# 4. 计算 Z 高度、初速度与射门威力
	# ================================================================
	result.initial_z_height = ball_height
	result.z_velocity = 0.0
	result.power = mini(MAX_SHOT_POWER, data.endurance + NORMAL_SHOT_POWER_BONUS)
	result.damage = 5
	result.knockback_z_velocity = NORMAL_KNOCKBACK_Z_VELOCITY
	match result.height_category:
		BallShotResult.ShotHeightCategory.BELOW_GROUND:
			# 泥地负 Z 特例：清除负整数部分，保留小数余数，跳过 8 像素钳制。
			result.initial_z_height = ball_height - z_integer

		BallShotResult.ShotHeightCategory.GROUND, BallShotResult.ShotHeightCategory.LOW_AIR:
			# 原版 $BC50：0 <= z < 8 时钳制到 8。
			if result.initial_z_height < NORMAL_SHOT_MIN_Z:
				result.initial_z_height = NORMAL_SHOT_MIN_Z

		BallShotResult.ShotHeightCategory.HIGH_AIR:
			result.z_velocity = _get_high_shot_z_velocity(result.shot_mode)
			result.power = mini(MAX_SHOT_POWER, data.endurance + HIGH_AIR_SHOT_POWER_BONUS)
			result.damage = 7
			result.knockback_z_velocity = HIGH_AIR_KNOCKBACK_Z_VELOCITY

	# ================================================================
	# 5. 无重力持续时间
	# ================================================================
	var total_ticks: int = _calculate_duration(
		ball_position.x,
		attack_direction,
		result.shot_mode
	)
	result.duration_ticks = total_ticks - INITIAL_ADVANCE_TICKS

	if result.duration_ticks < 0:
		result.is_valid = false
		push_warning("BallActionCalculator: 无重力持续时间小于预推进步数")
		return result

	# ================================================================
	# 6. 提前推进
	# ================================================================
	result.initial_position = (
		ball_position
		+ result.horizontal_velocity * INITIAL_ADVANCE_TIME
	)

	result.initial_z_height += result.z_velocity * INITIAL_ADVANCE_TIME

	return result


## =============================================================================
## Z 高度分类
## =============================================================================

func _get_height_category(
	z_integer: int,
	height_threshold: int,
) -> BallShotResult.ShotHeightCategory:
	if z_integer < 0:
		return BallShotResult.ShotHeightCategory.BELOW_GROUND

	if z_integer == 0:
		return BallShotResult.ShotHeightCategory.GROUND

	if z_integer <= height_threshold:
		return BallShotResult.ShotHeightCategory.LOW_AIR

	return BallShotResult.ShotHeightCategory.HIGH_AIR


## =============================================================================
## 场区判断
## =============================================================================

## 将左右进攻统一转换为向左进攻的场区坐标。
func _get_left_attack_x(
	ball_x: float,
	attack_direction: Vector2
) -> float:
	if attack_direction.x < 0.0:
		return ball_x

	return float(_field_data.field_width - 1) - ball_x


func _get_shot_mode(
	ball_x: float,
	attack_direction: Vector2,
	ball_z: int,
	height_thresh: int
) -> Types.ShotMode:
	var x: float = _get_left_attack_x(ball_x, attack_direction)

	if x < SHOT_ZONE_1:
		return Types.ShotMode.NORMAL

	if x < SHOT_ZONE_2 and ball_z > height_thresh:
		return Types.ShotMode.DOWNWARD

	if x < SHOT_ZONE_3 and ball_z > height_thresh:
		return Types.ShotMode.UPWARD

	return Types.ShotMode.NORMAL


## =============================================================================
## 球门方向
## =============================================================================

func _get_goal_center(attack_direction: Vector2) -> Vector2:
	if attack_direction.x < 0.0:
		return _field_data.left_goal_center

	return _field_data.right_goal_center


## =============================================================================
## Z 初速度
## =============================================================================

func _get_high_shot_z_velocity(shot_mode: Types.ShotMode) -> float:
	match shot_mode:
		Types.ShotMode.DOWNWARD:
			return DOWNWARD_Z_VELOCITY

		Types.ShotMode.UPWARD:
			return UPWARD_Z_VELOCITY

		_:
			return 0.0


## =============================================================================
## 无重力持续时间
## =============================================================================

func _calculate_duration(
	ball_x: float,
	attack_direction: Vector2,
	shot_mode: Types.ShotMode
) -> int:
	match shot_mode:
		Types.ShotMode.NORMAL:
			return NORMAL_DURATION

		Types.ShotMode.DOWNWARD:
			return DOWNWARD_DURATION

		Types.ShotMode.UPWARD:
			if attack_direction.x > 0.0:
				return int((_field_data.right_gravity_reference_x - ball_x) / SHOT_SPEED_PER_TICK)

			return int((ball_x - _field_data.left_gravity_reference_x) / SHOT_SPEED_PER_TICK)

	return 0
