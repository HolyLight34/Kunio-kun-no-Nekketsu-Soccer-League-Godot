class_name PlayerZMovement
extends Node

## 角色落地时发出。
signal landed

## 重力加速度（px/s²，对应原版 0.5 px/step² @ 20Hz）。
const GRAVITY: float = 200.0

## 泥地站立时的下陷速度（px/s，对应原版 0.25 px/step @ 20Hz）。
const SINK_SPEED_SWAMP: float = 5.0

## 沙地 / 泥地的最大下陷深度（px）。
const SAND_MAX_SINK: float = -6.0
const SWAMP_MAX_SINK: float = -18.0

var current_ground_type: Types.GroundType = Types.GroundType.NORMAL
var z_height: float = 0.0
var z_velocity: float = 0.0
var is_in_air: bool = false
var current_gravity: float = GRAVITY

var _rest_height: float = 0.0
var _no_gravity_time: float = 0.0


func get_z_height() -> float:
	return z_height


func get_z_height_integer() -> int:
	return int(floorf(z_height))


func set_z_height(value: float) -> void:
	z_height = value


func get_z_velocity() -> float:
	return z_velocity


func get_z_velocity_integer() -> int:
	return int(floorf(z_velocity))


func is_falling() -> bool:
	return z_velocity < 0.0


func is_sunk() -> bool:
	return z_height < 0.0


## 以指定初始速度起跳（px/s）；hang_time 为滞空无重力秒数（默认 0）。
func jump(initial_velocity: float, hang_time: float = 0.0) -> void:
	z_velocity = initial_velocity
	_no_gravity_time = hang_time
	is_in_air = true


## 设置非空中状态下的保持高度（如踩球，平时为 0）。
func set_rest_height(value: float) -> void:
	_rest_height = value
	if z_height > _rest_height:
		is_in_air = true


func set_gravity(value: float) -> void:
	current_gravity = value


## 泥坑边缘拔腿：抬高指定像素（最高回到 0）。
func pull_up_from_swamp(pixels: float) -> void:
	if z_height < 0.0:
		z_height = minf(0.0, z_height + pixels)


## 沙地 / 泥地中的下陷与移动上浮（rise_speed 单位为 px/s，> 0 时上浮，== 0 时泥地继续下陷）。
func update_ground_sink(rise_speed: float = 0.0, delta: float = 0.05) -> void:
	if is_in_air:
		return

	if rise_speed > 0.0:
		if z_height < 0.0:
			z_height = minf(0.0, z_height + rise_speed * delta)
		return

	if current_ground_type == Types.GroundType.SWAMP:
		z_height -= SINK_SPEED_SWAMP * delta
		_apply_sink_depth_limit()


## 60Hz 固定物理步更新。
func physics_step(delta: float) -> void:
	if not is_in_air:
		return

	z_height += z_velocity * delta

	if _no_gravity_time > 0.0:
		_no_gravity_time = maxf(0.0, _no_gravity_time - delta)
	else:
		z_velocity -= current_gravity * delta

	if z_height < _rest_height and z_velocity < 0.0:
		z_velocity = 0.0
		is_in_air = false

		var can_sink := (
			is_zero_approx(_rest_height)
			and (
				current_ground_type == Types.GroundType.SAND
				or current_ground_type == Types.GroundType.SWAMP
			)
		)
		if can_sink:
			_apply_sink_depth_limit()
		else:
			z_height = _rest_height

		landed.emit()


func reset() -> void:
	z_height = 0.0
	z_velocity = 0.0
	is_in_air = false
	current_gravity = GRAVITY
	_rest_height = 0.0
	_no_gravity_time = 0.0


func _apply_sink_depth_limit() -> void:
	if z_height >= 0.0:
		return
	match current_ground_type:
		Types.GroundType.SAND:
			z_height = maxf(z_height, SAND_MAX_SINK)
		Types.GroundType.SWAMP:
			z_height = maxf(z_height, SWAMP_MAX_SINK)
