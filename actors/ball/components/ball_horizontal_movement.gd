class_name BallHorizontalMovement
extends Node

## 射门空中 Y 轴操控加速度（px/s²）与最大速度（px/s）。
const AIR_STEERING_ACCEL: float = 200.0
const AIR_STEERING_MAX_SPEED: float = 70.0

## 低速阈值（px/s）与低速线性刹停减速度（px/s²），保证球干脆停住不拖尾。
const LOW_SPEED_THRESHOLD: float = 20.0
const LOW_SPEED_DECEL: float = 40.0

## 地面滚动阻尼系数（越大减速越快，帧率无关）。
## 行 = Types.GroundType [NORMAL, PUDDLE, SWAMP, SAND]；列 = [0: 干/轻湿, 1: 重湿]。
const ROLLING_DAMPING: Array = [
	[2.0, 4.0], # NORMAL
	[1.3, 2.0], # PUDDLE（水洼打滑，减速慢）
	[2.0, 2.7], # SWAMP
	[2.0, 4.0], # SAND
]

## 触地瞬间的水平速度保留比例（0.9 = 每次落地减 10%）。
const LANDING_KEEP_RATIO: Array = [
	[0.91, 0.81], # NORMAL
	[0.94, 0.91], # PUDDLE
	[0.0,  0.0],  # SWAMP（触地即停）
	[0.0,  0.0],  # SAND（触地即停）
]

var horizontal_position: Vector2 = Vector2.ZERO
var horizontal_velocity: Vector2 = Vector2.ZERO
var is_rolling: bool = false

var _sync_position: Vector2 = Vector2.ZERO
var _is_syncing_x: bool = false
var _is_syncing_y: bool = false


func set_horizontal_position(pos: Vector2) -> void:
	horizontal_position = pos


func get_horizontal_position() -> Vector2:
	return horizontal_position


func get_horizontal_position_integer() -> Vector2i:
	return Vector2i(floori(horizontal_position.x), floori(horizontal_position.y))


func set_horizontal_velocity(vel: Vector2) -> void:
	horizontal_velocity = vel


func get_horizontal_velocity() -> Vector2:
	return horizontal_velocity


func stop_immediately() -> void:
	horizontal_velocity = Vector2.ZERO
	is_rolling = false


func sync_position(pos: Vector2) -> void:
	_is_syncing_x = true
	_sync_position.x = pos.x
	horizontal_position.x = pos.x
	sync_y_position(pos.y)


func sync_y_position(target_y: float) -> void:
	_is_syncing_y = true
	_sync_position.y = target_y
	horizontal_position.y = target_y


func clear_position_sync() -> void:
	_is_syncing_x = false
	_is_syncing_y = false


func apply_air_steering(vertical_input: float, delta: float) -> void:
	if is_zero_approx(vertical_input):
		return
	horizontal_velocity.y = clampf(
		horizontal_velocity.y + signf(vertical_input) * AIR_STEERING_ACCEL * delta,
		-AIR_STEERING_MAX_SPEED,
		AIR_STEERING_MAX_SPEED
	)


func apply_landing_decay(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	var wet_idx := 1 if ball_wetness == Ball.Wetness.HEAVY_WET else 0
	var keep_ratio: float = LANDING_KEEP_RATIO[int(ground_type)][wet_idx]
	if keep_ratio <= 0.0:
		stop_immediately()
		return
	horizontal_velocity *= keep_ratio


## 60Hz 固定物理步更新。
func physics_step(
	delta: float,
	can_roll: bool,
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	if can_roll and not horizontal_velocity.is_zero_approx():
		is_rolling = true
		_apply_rolling_friction(delta, ground_type, ball_wetness)
		if horizontal_velocity.is_zero_approx():
			horizontal_velocity = Vector2.ZERO
			is_rolling = false
	else:
		is_rolling = false

	horizontal_position.x = _sync_position.x if _is_syncing_x else horizontal_position.x + horizontal_velocity.x * delta
	horizontal_position.y = _sync_position.y if _is_syncing_y else horizontal_position.y + horizontal_velocity.y * delta


func _apply_rolling_friction(
	delta: float,
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	var wet_idx := 1 if ball_wetness == Ball.Wetness.HEAVY_WET else 0
	var damping: float = ROLLING_DAMPING[int(ground_type)][wet_idx]

	var speed := horizontal_velocity.length()
	if speed <= LOW_SPEED_THRESHOLD:
		horizontal_velocity = horizontal_velocity.move_toward(Vector2.ZERO, LOW_SPEED_DECEL * delta)
	else:
		horizontal_velocity *= exp(-damping * delta)
