class_name PlayerZMovement
extends Node

## ==============================================================================
## PlayerZMovement
##
## 角色的 Z 轴运动组件。
##
## 负责：
## - 维护角色的逻辑 Z 高度与 Z 速度（8.8 定点数：256 = 1.0）
## - 执行 FC 普通跳跃的离散重力更新（Z += VZ; VZ -= 0.5）
## - 处理落地、沙地/泥地陷地深度限制与上浮/下陷
## - 发出 landed 信号
##
## 不负责：
## - XY 水平运动、状态切换与视觉 Z 偏移
## ==============================================================================


# ==============================================================================
# 信号
# ==============================================================================

## 角色落地时发出。
signal landed


# ==============================================================================
# 常量
# ==============================================================================

## FC 普通 Z 轴重力（8.8 定点数：0x0080 raw = 0.5）。
const GRAVITY_RAW: int = 0x0080

## 泥地站立/硬直时，每个逻辑帧下陷的步长（0.25 像素 = 64 raw）。
const SINK_STEP_SWAMP_RAW: int = 64

## 沙地负 Z 深度阈值与回拉高度（整数像素 Z_mid：小于 -8 时拉回 -6）。
const SAND_SINK_TRIGGER_Z: int = -8
const SAND_SINK_CLAMP_Z: int = -6

## 泥地负 Z 深度阈值与回拉高度（整数像素 Z_mid：小于 -24 时拉回 -18）。
const SWAMP_SINK_TRIGGER_Z: int = -24
const SWAMP_SINK_CLAMP_Z: int = -18


# ==============================================================================
# 状态
# ==============================================================================

## 当前脚下地面类型（由 Player._update_environment 每帧开头同步）。
var current_ground_type: Types.GroundType = Types.GroundType.NORMAL

## 当前角色的 Z 高度（8.8 定点数）。
var z_height_raw: int = 0

## 当前角色的 Z 速度（8.8 定点数）。
var z_velocity_raw: int = 0

## 角色当前是否处于空中。
var is_in_air: bool = false

## 非空中状态下的保持高度（如踩球时使用，平时为 0）。
var _rest_height_raw: int = 0

var no_gravity_ticks: int = 0
# ==============================================================================
# 公共接口
# ==============================================================================

func get_z_height() -> float:
	return FixedPoint.from_raw(z_height_raw)


func get_z_height_integer() -> int:
	return FixedPoint.raw_to_integer(z_height_raw)


func set_z_height(value: float) -> void:
	z_height_raw = FixedPoint.to_raw(value)


func get_z_velocity() -> float:
	return FixedPoint.from_raw(z_velocity_raw)


func get_z_velocity_integer() -> int:
	return FixedPoint.raw_to_integer(z_velocity_raw)


## 使角色以指定的初始 Z 速度起跳（如 FC 普通跳跃：jump(4.0)）。
func jump(initial_velocity: float, hang_ticks: int = 0) -> void:
	z_velocity_raw = FixedPoint.to_raw(initial_velocity)
	no_gravity_ticks = hang_ticks
	is_in_air = true


## 设置角色非空中状态下的保持高度（如踩球）。
func set_rest_height(value: float) -> void:
	_rest_height_raw = FixedPoint.to_raw(value)
	if z_height_raw > _rest_height_raw:
		is_in_air = true
	if z_height_raw > _rest_height_raw:
		is_in_air = true

## 是否陷在地表以下（Z < 0）。
func is_sunk() -> bool:
	return z_height_raw < 0


## 泥坑边缘拔腿：抬高指定像素（最高回到 0）。
func pull_up_from_swamp(pixels: float) -> void:
	if z_height_raw < 0:
		z_height_raw = mini(0, z_height_raw + FixedPoint.to_raw(pixels))
## 处理沙地/泥地中的陷地与上浮（仅在未腾空时生效）。
## rise_step > 0：向 Z = 0 上浮（走路 0.25，奔跑/冲刺 0.125）。
## rise_step == 0（默认）：沙地保持不动，泥地继续下陷。
func update_ground_sink(rise_step: float = 0.0) -> void:
	if is_in_air:
		return

	if rise_step > 0.0:
		if z_height_raw < 0:
			z_height_raw = mini(0, z_height_raw + FixedPoint.to_raw(rise_step))
		return

	if current_ground_type == Types.GroundType.SWAMP:
		z_height_raw -= SINK_STEP_SWAMP_RAW
		_apply_sink_depth_limit()

var current_gravity_raw: int = GRAVITY_RAW

func set_gravity(value: float) -> void:
	current_gravity_raw = FixedPoint.to_raw(value)
# ==============================================================================
# 逻辑更新
# ==============================================================================
## 是否下降
func is_falling() -> bool:
	return z_velocity_raw < 0
## 执行一个 FC 逻辑步的角色 Z 轴运动。
func logic_tick() -> void:
	if not is_in_air:
		return

	# FC 顺序：先用当前 VZ 更新 Z，再施加重力 VZ -= 0.5。
	z_height_raw += z_velocity_raw
	if no_gravity_ticks > 0:
		no_gravity_ticks -= 1
	else:
		z_velocity_raw -= GRAVITY_RAW

	# 角色下降并到达落点高度。
	if z_height_raw < _rest_height_raw and z_velocity_raw < 0:
		z_velocity_raw = 0
		is_in_air = false

		var can_sink := (
			_rest_height_raw == 0
			and (
				current_ground_type == Types.GroundType.SAND
				or current_ground_type == Types.GroundType.SWAMP
			)
		)
		if can_sink:
			_apply_sink_depth_limit()
		else:
			z_height_raw = _rest_height_raw

		landed.emit()


# ==============================================================================
# 内部辅助
# ==============================================================================
func reset() -> void:
	z_height_raw = 0
	z_velocity_raw = 0
	is_in_air = false
	_rest_height_raw = 0
	no_gravity_ticks = 0
## 按 FC 规则限制沙地/泥地的最大下陷深度（保留低 8 位子像素）。
func _apply_sink_depth_limit() -> void:
	if z_height_raw >= 0:
		return

	var integer_z: int = z_height_raw >> 8 # 带符号整数部分（Z_mid）
	var frac_low: int = z_height_raw & 0xFF

	match current_ground_type:
		Types.GroundType.SAND:
			if integer_z < SAND_SINK_TRIGGER_Z:
				z_height_raw = SAND_SINK_CLAMP_Z * FixedPoint.RAW_ONE + frac_low
		Types.GroundType.SWAMP:
			if integer_z < SWAMP_SINK_TRIGGER_Z:
				z_height_raw = SWAMP_SINK_CLAMP_Z * FixedPoint.RAW_ONE + frac_low
