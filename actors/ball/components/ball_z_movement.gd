# ==============================================================================
# BallZMovement.gd
# ==============================================================================
#
# FC《热血足球》普通足球 Z 轴物理组件。
#
# 职责：
# - 保存足球 Z 高度与 Z 速度
# - 执行 FC Z 轴积分
# - 处理重力
# - 处理触地与反弹
# - 提供高度保持与同步能力
#
# 不负责：
# - 足球 XY 运动
# - 场地类型判定
# - 足球湿度状态管理
# - 阴影等视觉表现
# - Shot / AirControl 等状态规则
#
# ------------------------------------------------------------------------------
# 核心 FC 规则速查
# ------------------------------------------------------------------------------
# - 数据精度：Z / VZ 使用 1 / 256 子像素精度（1 raw = 1 / 256）
# - 更新顺序：Z += VZ; VZ -= 0.5
# - 空中判定：integer_z = Z >> 8，> 0 视为处于空中
# - 触地条件：VZ < 0 && Z < 0（Z == 0 不触地）；普通/水洼触地后 Z &= 0xFF
# - 反弹公式：rebound_raw = max(((abs(impact_raw) - 1) >> 1) - loss_raw, 0)
# ==============================================================================

class_name BallZMovement
extends Node


# ==============================================================================
# 信号
# ==============================================================================

## 足球每次触地时发送。
signal landed


# ==============================================================================
# FC 常量
# ==============================================================================

## FC 普通 Z 轴重力（8.8 定点数：0x0080 raw = 0.5）。
const GRAVITY_RAW: int = 0x0080

## 球陷入地底时的最低高字节限制（0xFC）。
const MIN_NEGATIVE_Z_MID: int = 0xFC

## FC 足球触地反弹固定速度损耗表（ROM $90CA-$90D9，8.8 定点数）。
## 行索引 = Types.GroundType [NORMAL, PUDDLE, SWAMP, SAND]。
## 列索引 = [0: 干球/轻湿球, 1: 重湿球]。
const FC_BOUNCE_LOSS_RAW: Array = [
	[0x0100, 0x0200], # NORMAL: 1.0 / 2.0
	[0x0200, 0x0400], # PUDDLE: 2.0 / 4.0
	[0x0800, 0x1000], # SWAMP:  8.0 / 16.0
	[0x0800, 0x1000], # SAND:   8.0 / 16.0
]


# ==============================================================================
# Z 轴状态与开关
# ==============================================================================

## 当前足球 Z 高度（1 / 256 子像素）。
var z_height_raw: int = 0

## 当前足球 Z 速度（1 / 256 子像素）。
var z_velocity_raw: int = 0

## 是否应用普通 FC 重力（关闭后 VZ 不受重力变化，如平飞或持球期间）。
var gravity_enabled: bool = true

## 触地时是否允许反弹（关闭后触地速度直接归零）。
var bounce_enabled: bool = true

## Z 轴同步目标位置（Q8.8）与同步开关。
var sync_z_height_raw: int = 0
var is_syncing_z: bool = false


# ==============================================================================
# 外部接口
# ==============================================================================

## 以指定 Z 速度开始 Z 轴运动（只设置速度，不修改高度）。
func launch(initial_velocity: float) -> void:
	z_velocity_raw = FixedPoint.to_raw(initial_velocity)


## 直接设置足球 Z 高度（只修改高度，不修改速度与重力状态）。
func set_z_height(z_height: float) -> void:
	z_height_raw = FixedPoint.to_raw(z_height)


func set_z_velocity(z_velocity: float) -> void:
	z_velocity_raw = FixedPoint.to_raw(z_velocity)


## 返回足球当前完整 Z 高度（保留 1 / 256 子像素精度）。
func get_z_height() -> float:
	return FixedPoint.from_raw(z_height_raw)


func get_z_velocity() -> float:
	return FixedPoint.from_raw(z_velocity_raw)


func get_z_height_integer() -> int:
	return FixedPoint.raw_to_integer(z_height_raw)

func reset() -> void:
	z_height_raw = 0
	z_velocity_raw = 0
	gravity_enabled = true
	bounce_enabled = true
	is_syncing_z = false
	sync_z_height_raw = 0
## 返回足球是否处于空中（忽略低 8 位子像素，仅整数部分 > 0 视为在空中）。
func is_in_air() -> bool:
	return (z_height_raw >> 8) > 0


func is_on_ground() -> bool:
	return not is_in_air() and z_velocity_raw == 0


## 立即同步 Z 轴整数高度（保留子像素），并持续在后续 Logic Tick 中锁定。
func sync_z_position(position: int) -> void:
	is_syncing_z = true
	sync_z_height_raw = (
		position * FixedPoint.RAW_ONE
		+ posmod(z_height_raw, FixedPoint.RAW_ONE)
	)
	z_height_raw = sync_z_height_raw

## 清除z同步
func clear_z_position_sync() -> void:
	is_syncing_z = false
	
## 是否下降
func is_falling() -> bool:
	return z_velocity_raw < 0

# ==============================================================================
# Logic Tick
# ==============================================================================

## 执行一次 FC 足球 Z 轴逻辑帧。
func logic_tick(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	# 没有 Z 速度，并且整数高度也已经归零，当前没有需要执行的 Z 轴运动。
	if z_velocity_raw == 0 and not is_in_air():
		return

	if is_syncing_z:
		z_height_raw = sync_z_height_raw
	else:
		z_height_raw += z_velocity_raw

	# 只有开启重力时才改变 Z 速度。
	if gravity_enabled:
		z_velocity_raw -= GRAVITY_RAW

	# 足球只有下降并且 Z < 0 时才触地。
	if z_height_raw < 0 and z_velocity_raw < 0:
		_process_landing(ground_type, ball_wetness)


# ==============================================================================
# 落地与反弹处理（内部规则）
# ==============================================================================

func _process_landing(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	_apply_landing_height_correction(ground_type)
	_apply_negative_height_limit()

	if bounce_enabled:
		_apply_rebound_velocity_raw(ground_type, ball_wetness)
	else:
		z_velocity_raw = 0

	landed.emit()

	if z_velocity_raw > 0:
		return

	z_velocity_raw = 0


## 普通/水洼触地时清除负整数高度（只保留低 8 位子像素）；沼泽/沙地保留负高度实现陷地。
func _apply_landing_height_correction(ground_type: Types.GroundType) -> void:
	if (
		ground_type == Types.GroundType.SWAMP
		or ground_type == Types.GroundType.SAND
	):
		return
	z_height_raw &= 0xFF


## 限制足球陷入地底的最大深度。
func _apply_negative_height_limit() -> void:
	if z_height_raw >= 0:
		return

	var low := z_height_raw & 0xFF
	var mid := (z_height_raw >> 8) & 0xFF

	if mid <= MIN_NEGATIVE_Z_MID:
		mid = MIN_NEGATIVE_Z_MID

	var raw24 := (0xFF << 16) | (mid << 8) | low
	z_height_raw = raw24 - 0x1000000


## 根据当前触地速度、地形与湿润程度计算 FC 反弹速度。
func _apply_rebound_velocity_raw(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	var impact_velocity_raw: int = absi(z_velocity_raw)
	var wet_index: int = 1 if ball_wetness == Ball.Wetness.HEAVY_WET else 0
	var bounce_loss_raw: int = FC_BOUNCE_LOSS_RAW[int(ground_type)][wet_index]

	var rebound_velocity_raw: int = ((impact_velocity_raw - 1) >> 1) - bounce_loss_raw
	z_velocity_raw = maxi(rebound_velocity_raw, 0)
