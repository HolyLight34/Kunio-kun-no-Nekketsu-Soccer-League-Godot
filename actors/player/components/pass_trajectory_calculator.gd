class_name PassTrajectoryCalculator
extends RefCounted

## ==============================================================================
## 现代 60Hz 传球轨迹计算器（单位：px / s）
##
## - 近距离贴地传球：平飞直传（200 px/s）
## - 中远距离 / 空中传球：标准抛物线传球（v_z = 0.5 * g * T，自动按起脚高度修正）
## ==============================================================================

## 按距离档位递增的抛物线水平速度（px/s，对应原版 1..6 × 20）。
const PASS_SPEEDS: Array[float] = [
	20.0,
	40.0,
	40.0,
	60.0,
	80.0,
	100.0,
	120.0,
	120.0,
]

## 近距离贴地传球速度（px/s，对应原版 10.0 × 20）。
const FLAT_PASS_SPEED: float = 200.0

## 近距离贴地传球的曼哈顿距离阈值（原版 distance_q <= 5 → ~80 px）。
const FLAT_PASS_MAX_MANHATTAN: float = 95.0

## 空中传球最大初始 Z 速度（px/s，对应原版 16.0 × 20）。
const MAX_PASS_Z_VELOCITY: float = 320.0

## 足球重力（px/s²，与 BallZMovement.GRAVITY 保持一致）。
const BALL_GRAVITY: float = 200.0

## 起脚高度修正系数：每高出 16 px，Z 初速度减少 20 px/s（1.25 /s）。
const HEIGHT_VZ_CORRECTION: float = 1.25


## 计算传球初始 3D 速度：Vector3(vx, vy, vz)（单位：px/s）。
static func calculate(
	ball_position: Vector2,
	ball_z_height: float,
	target_position: Vector2
) -> Vector3:
	var delta := target_position - ball_position
	var distance := delta.length()
	if is_zero_approx(distance):
		return Vector3.ZERO

	var direction := delta / distance
	var manhattan := absf(delta.x) + absf(delta.y)

	# 近距离且球在地面：贴地直传
	if manhattan <= FLAT_PASS_MAX_MANHATTAN and ball_z_height < 1.0:
		var flat_vel := direction * FLAT_PASS_SPEED
		return Vector3(flat_vel.x, flat_vel.y, 0.0)

	# 中远距离或空中球：按距离档位选水平速度，再按抛物线公式算 Z 初速度
	var distance_q := int(manhattan / 16.0)
	var speed_index := mini(distance_q >> 1, PASS_SPEEDS.size() - 1)
	var horizontal_speed: float = PASS_SPEEDS[speed_index]
	var horizontal_vel := direction * horizontal_speed

	# 预计飞行时间 T = 距离 / 水平速度，理想抛物线起跳速度 v_z = 0.5 * g * T
	var flight_time := distance / horizontal_speed
	var z_velocity := minf(0.5 * BALL_GRAVITY * flight_time, MAX_PASS_Z_VELOCITY)

	# 球起脚时越高，向上初速度越低
	z_velocity -= maxf(ball_z_height, 0.0) * HEIGHT_VZ_CORRECTION

	return Vector3(horizontal_vel.x, horizontal_vel.y, z_velocity)
