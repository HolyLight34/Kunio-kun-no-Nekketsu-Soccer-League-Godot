class_name BallZMovement
extends Node

## 足球每次触地时发送。
signal landed

## 重力加速度（px/s²，对应原版 0.5 px/step² @ 20Hz）。
const GRAVITY: float = 200.0

## 陷进沼泽 / 沙地的最大深度（px）。
const MAX_SINK_DEPTH: float = -4.0

## 触地反弹速度损耗表（px/s）。
## 行 = Types.GroundType [NORMAL, PUDDLE, SWAMP, SAND]；列 = [0: 干/轻湿, 1: 重湿]。
const BOUNCE_LOSS: Array = [
	[20.0, 40.0],   # NORMAL
	[40.0, 80.0],   # PUDDLE
	[160.0, 320.0], # SWAMP
	[160.0, 320.0], # SAND
]

var z_height: float = 0.0
var z_velocity: float = 0.0
var gravity_enabled: bool = true
var bounce_enabled: bool = true

var _sync_z_height: float = 0.0
var _is_syncing_z: bool = false


func launch(initial_velocity: float) -> void:
	z_velocity = initial_velocity


func set_z_height(value: float) -> void:
	z_height = value


func set_z_velocity(value: float) -> void:
	z_velocity = value


func get_z_height() -> float:
	return z_height


func get_z_height_integer() -> int:
	return int(floorf(z_height))


func get_z_velocity() -> float:
	return z_velocity


func is_in_air() -> bool:
	return z_height > 0.0


func is_on_ground() -> bool:
	return z_height <= 0.0 and is_zero_approx(z_velocity)


func is_falling() -> bool:
	return z_velocity < 0.0


func sync_z_position(target_z: float) -> void:
	_is_syncing_z = true
	_sync_z_height = target_z
	z_height = target_z


func clear_z_position_sync() -> void:
	_is_syncing_z = false


func reset() -> void:
	z_height = 0.0
	z_velocity = 0.0
	gravity_enabled = true
	bounce_enabled = true
	_is_syncing_z = false
	_sync_z_height = 0.0


## 60Hz 固定物理步更新。
func physics_step(
	delta: float,
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	if is_zero_approx(z_velocity) and not is_in_air():
		return

	if _is_syncing_z:
		z_height = _sync_z_height
	else:
		z_height += z_velocity * delta

	if gravity_enabled:
		z_velocity -= GRAVITY * delta

	if z_height < 0.0 and z_velocity < 0.0:
		_process_landing(ground_type, ball_wetness)


func _process_landing(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	if ground_type == Types.GroundType.SWAMP or ground_type == Types.GroundType.SAND:
		z_height = maxf(z_height, MAX_SINK_DEPTH)
	else:
		z_height = 0.0

	if bounce_enabled:
		var wet_idx := 1 if ball_wetness == Ball.Wetness.HEAVY_WET else 0
		var loss: float = BOUNCE_LOSS[int(ground_type)][wet_idx]
		z_velocity = maxf(absf(z_velocity) * 0.5 - loss, 0.0)
	else:
		z_velocity = 0.0

	landed.emit()
