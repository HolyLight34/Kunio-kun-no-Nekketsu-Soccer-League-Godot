class_name PlayerHorizontalMovement
extends Node

## 空中方向微调加速度（px/s²，对应原版 0.046875 × 400）。
const AIR_STEERING_ACCEL: float = 18.75

## 空中水平速度上限（px/s，对应原版 6.0 / 4.0 × 20）。
const MAX_AIR_VX: float = 120.0
const MAX_AIR_VY: float = 80.0
const WALK_SPEED_TABLE := [46.25, 47.5, 48.75, 50.0]
const RUN_SPEED_TABLE := [
	[70.0, 60.0, 60.0, 60.0], # 干地
	[55.0, 56.25, 57.5, 57.5], # 积水
	[35.0, 42.5, 50.0, 57.5], # 泥地
	[38.75, 45.0, 51.25, 57.5], # 沙地
]

var speed_grade: Types.SpeedGrade = Types.SpeedGrade.B

func move_walk(direction: Vector2) -> void:
	set_move_velocity(WALK_SPEED_TABLE[speed_grade], direction)

func move_run(direction: Vector2) -> void:
	set_move_velocity(RUN_SPEED_TABLE[current_ground_type][speed_grade], direction)
## 角色水平减速度表（单位：px/s²，按原版 raw / 256 * 400 精确换算）。
## 行 = Types.PlayerDecelMode；列 = Types.GroundType [NORMAL, PUDDLE, SWAMP, SAND]。
const DECELERATION_TABLE: Array = [
	# NORMAL  PUDDLE  SWAMP    SAND
	[250.0,   100.0,  300.0,   300.0],  # MODE_1: 滑铲、肘击、爬行等（VX/VY 同减）
	[400.0,   100.0,  400.0,   400.0],  # MODE_2: 反向刹车（先清 VY，只减 VX）
	[400.0,   400.0,  1200.0,  1200.0], # MODE_3: 停球、落地、踢传等（VX/VY 同减）
	[300.0,   200.0,  1200.0,  1200.0], # MODE_4: 站立 Idle（先清 VY，只减 VX）
	[200.0,   50.0,   300.0,   300.0],  # MODE_5: 受击反弹（先清 VY，只减 VX）
	[400.0,   25.0,   400.0,   400.0],  # MODE_6: 倒地滑行（先清 VY，只减 VX，水洼超滑）
]

## 减速时需要直接清零 VY、只对 VX 衰减的模式。
const CLEAR_VY_MODES: Array[Types.PlayerDecelMode] = [
	Types.PlayerDecelMode.MODE_2,
	Types.PlayerDecelMode.MODE_4,
	Types.PlayerDecelMode.MODE_5,
	Types.PlayerDecelMode.MODE_6,
]

var current_ground_type: Types.GroundType = Types.GroundType.NORMAL
var horizontal_position: Vector2 = Vector2.ZERO
var horizontal_velocity: Vector2 = Vector2.ZERO


func set_horizontal_position(value: Vector2) -> void:
	horizontal_position = value


func get_horizontal_position() -> Vector2:
	return horizontal_position


func get_horizontal_position_integer() -> Vector2i:
	return Vector2i(floori(horizontal_position.x), floori(horizontal_position.y))


func set_horizontal_velocity(value: Vector2) -> void:
	horizontal_velocity = value


func get_horizontal_velocity() -> Vector2:
	return horizontal_velocity


## 按方向与速度（px/s）设置水平速度。
func set_move_velocity(speed: float, direction: Vector2) -> void:
	if direction.is_zero_approx():
		horizontal_velocity = Vector2.ZERO
		return
	horizontal_velocity = direction.normalized() * speed


func halve_y_velocity() -> void:
	horizontal_velocity.y *= 0.5


func halve_velocity() -> void:
	horizontal_velocity *= 0.5


func clear_y_velocity() -> void:
	horizontal_velocity.y = 0.0


func stop_immediately() -> void:
	horizontal_velocity = Vector2.ZERO


## 空中方向微调。
func apply_air_steering(direction: Vector2, delta: float = 0.05) -> void:
	if not direction.is_zero_approx():
		horizontal_velocity += direction.normalized() * AIR_STEERING_ACCEL * delta
	clamp_velocity()


func clamp_velocity() -> void:
	horizontal_velocity.x = clampf(horizontal_velocity.x, -MAX_AIR_VX, MAX_AIR_VX)
	horizontal_velocity.y = clampf(horizontal_velocity.y, -MAX_AIR_VY, MAX_AIR_VY)


## 按指定模式与当前地面类型执行一帧水平减速。
func decelerate(mode: Types.PlayerDecelMode, delta: float = 0.05) -> void:
	var decel: float = DECELERATION_TABLE[mode][current_ground_type]
	horizontal_velocity.x = move_toward(horizontal_velocity.x, 0.0, decel * delta)

	if mode in CLEAR_VY_MODES:
		horizontal_velocity.y = 0.0
	else:
		horizontal_velocity.y = move_toward(horizontal_velocity.y, 0.0, decel * delta)


## 60Hz 固定物理步积分位置。
func physics_step(delta: float) -> void:
	horizontal_position += horizontal_velocity * delta
