class_name BallHorizontalMovement
extends Node

## ==============================================================================
## BallHorizontalMovement
##
## 足球水平运动组件（不依赖父节点，由 Ball 调度驱动）。
##
## 负责：
## 1. 足球 XY 权威位置与速度（Q8.8 定点数：1 像素 = 256 raw）
## 2. 空中 Y 轴速度操控
## 3. 触地水平速度衰减（含沼泽/沙地立即停球）
## 4. 地面滚动持续减速（含 FC 低速双衰减规则）
## 5. X/Y 分轴位置积分与同步
## ==============================================================================


# ==============================================================================
# 常量
# ==============================================================================

## 动作 $05：每个 Logic Tick 的空中操控速度变化（0.5 像素/Tick）。
const AIR_STEERING_STEP_RAW: int = 128

## 动作 $05：空中 Y 轴最大速度（3.5 像素/Tick）。
const AIR_STEERING_MAX_SPEED_RAW: int = 896

## 低速阶段每次衰减减少的固定速度（1/16 像素）。
const LOW_SPEED_DECAY_RAW: int = 16

## 持球同步时足球相对角色的 Y 像素偏移。
const SYNC_Y_PIXEL_OFFSET: int = 1

## 衰减系数（Q8.8 定点数）。
const DECAY_COEFFICIENT_1_16_RAW: int = 16  # 1/16
const DECAY_COEFFICIENT_3_32_RAW: int = 24  # 3/32
const DECAY_COEFFICIENT_1_8_RAW: int = 32   # 1/8
const DECAY_COEFFICIENT_3_16_RAW: int = 48  # 3/16
const DECAY_COEFFICIENT_1_4_RAW: int = 64   # 1/4

## FC 足球水平速度衰减表（滚动与普通触地共用）。
## 行索引 = Types.GroundType [NORMAL, PUDDLE, SWAMP, SAND]。
## 列索引 = [0: 干球/轻湿球, 1: 重湿球]。
const DECAY_TABLE_RAW: Array = [
	[24, 48], # NORMAL
	[16, 24], # PUDDLE
	[24, 32], # SWAMP
	[24, 48], # SAND
]


# ==============================================================================
# 权威物理状态
# ==============================================================================

## 足球 XY 权威位置（单位：1/256 像素）。
var horizontal_position_raw: Vector2i = Vector2i.ZERO

## 足球 XY 权威速度（每个 Logic Tick 的位移，单位：1/256 像素）。
var horizontal_velocity_raw: Vector2i = Vector2i.ZERO

## 当前是否处于地面滚动状态。
var is_rolling: bool = false

## 位置同步目标（Q8.8）与分轴同步开关。
var sync_position_raw: Vector2i = Vector2i.ZERO
var is_syncing_x: bool = false
var is_syncing_y: bool = false


# ==============================================================================
# 位置与速度接口
# ==============================================================================

func set_horizontal_position(position: Vector2) -> void:
	horizontal_position_raw = FixedPoint.vector_to_raw(position)


func set_horizontal_position_raw(position_raw: Vector2i) -> void:
	horizontal_position_raw = position_raw


## 设置水平整数坐标，保留原有子像素部分。
func set_horizontal_integer_position(position: Vector2i) -> void:
	var raw_position := horizontal_position_raw
	raw_position.x = (
		position.x * FixedPoint.RAW_ONE
		+ posmod(raw_position.x, FixedPoint.RAW_ONE)
	)
	raw_position.y = (
		position.y * FixedPoint.RAW_ONE
		+ posmod(raw_position.y, FixedPoint.RAW_ONE)
	)
	horizontal_position_raw = raw_position


func get_horizontal_position() -> Vector2:
	return FixedPoint.vector_from_raw(horizontal_position_raw)


func get_horizontal_position_raw() -> Vector2i:
	return horizontal_position_raw


func get_horizontal_position_integer() -> Vector2i:
	return FixedPoint.raw_vector_to_integer(horizontal_position_raw)


func set_horizontal_velocity(velocity: Vector2) -> void:
	horizontal_velocity_raw = FixedPoint.vector_to_raw(velocity)


func set_horizontal_velocity_raw(velocity_raw: Vector2i) -> void:
	horizontal_velocity_raw = velocity_raw


func get_horizontal_velocity() -> Vector2:
	return FixedPoint.vector_from_raw(horizontal_velocity_raw)


## 强制立即停止（清空水平速度并结束滚动）。
func stop_immediately() -> void:
	horizontal_velocity_raw = Vector2i.ZERO
	is_rolling = false


# ==============================================================================
# 位置同步
# ==============================================================================

## 同步指定轴的位置（保留原有子像素），并设置后续 Logic Tick 的同步规则。
func sync_position(
	position: Vector2i,
	sync_x: bool = true,
	sync_y: bool = true
) -> void:
	is_syncing_x = sync_x
	is_syncing_y = sync_y

	if sync_x:
		sync_position_raw.x = (
			position.x * FixedPoint.RAW_ONE
			+ posmod(horizontal_position_raw.x, FixedPoint.RAW_ONE)
		)
		horizontal_position_raw.x = sync_position_raw.x

	if sync_y:
		sync_position_raw.y = (
			(position.y + SYNC_Y_PIXEL_OFFSET) * FixedPoint.RAW_ONE
			+ posmod(horizontal_position_raw.y, FixedPoint.RAW_ONE)
		)
		horizontal_position_raw.y = sync_position_raw.y


## 取消所有位置同步，恢复 X/Y 正常速度积分。
func clear_position_sync() -> void:
	is_syncing_x = false
	is_syncing_y = false


# ==============================================================================
# 空中操控与减速规则
# ==============================================================================

## 根据纵向输入（-1 / 0 / +1）调整足球空中 Y 轴速度。
func apply_air_steering(vertical_input: float) -> void:
	if vertical_input == 0.0:
		return

	var steering_direction := int(signf(vertical_input))
	horizontal_velocity_raw.y += steering_direction * AIR_STEERING_STEP_RAW
	horizontal_velocity_raw.y = clampi(
		horizontal_velocity_raw.y,
		-AIR_STEERING_MAX_SPEED_RAW,
		AIR_STEERING_MAX_SPEED_RAW
	)


## 足球触地时由 Ball 调用，执行一次落地水平衰减。
## 沼泽/沙地触地直接停球；其余地形按衰减表减速。
func apply_landing_decay(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	if (
		ground_type == Types.GroundType.SWAMP
		or ground_type == Types.GroundType.SAND
	):
		stop_immediately()
		return

	var decay_coefficient_raw := _get_decay_coefficient_raw(ground_type, ball_wetness)
	horizontal_velocity_raw = _apply_velocity_decay_raw(
		horizontal_velocity_raw,
		decay_coefficient_raw
	)


## 执行一个 Logic Tick 的地面滚动衰减。
func process_rolling_velocity(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	var decay_coefficient_raw := _get_decay_coefficient_raw(ground_type, ball_wetness)

	# 原版特殊低速双衰减：当 X、Y 两轴均处于低速范围时，额外执行一次衰减。
	var both_axes_are_low_speed := (
		_is_low_speed_raw(horizontal_velocity_raw.x)
		and _is_low_speed_raw(horizontal_velocity_raw.y)
	)
	if both_axes_are_low_speed:
		horizontal_velocity_raw = _apply_velocity_decay_raw(
			horizontal_velocity_raw,
			decay_coefficient_raw
		)

	horizontal_velocity_raw = _apply_velocity_decay_raw(
		horizontal_velocity_raw,
		decay_coefficient_raw
	)


# ==============================================================================
# Logic Tick
# ==============================================================================

## 执行一次足球水平 Logic Tick：
## 1. 根据 can_roll 处理滚动衰减并更新 is_rolling 状态
## 2. 按 X/Y 同步规则积分位置
func logic_tick(
	can_roll: bool,
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> void:
	if can_roll and horizontal_velocity_raw != Vector2i.ZERO:
		is_rolling = true
		process_rolling_velocity(ground_type, ball_wetness)
		if horizontal_velocity_raw == Vector2i.ZERO:
			is_rolling = false
	else:
		is_rolling = false

	_update_position()


func _update_position() -> void:
	if is_syncing_x:
		horizontal_position_raw.x = sync_position_raw.x
	else:
		horizontal_position_raw.x += horizontal_velocity_raw.x

	if is_syncing_y:
		horizontal_position_raw.y = sync_position_raw.y
	else:
		horizontal_position_raw.y += horizontal_velocity_raw.y


# ==============================================================================
# 速度衰减内部算法（FC 整数移位）
# ==============================================================================

func _apply_velocity_decay_raw(
	velocity_raw: Vector2i,
	decay_coefficient_raw: int
) -> Vector2i:
	return Vector2i(
		_apply_component_decay_raw(velocity_raw.x, decay_coefficient_raw),
		_apply_component_decay_raw(velocity_raw.y, decay_coefficient_raw)
	)


func _apply_component_decay_raw(
	velocity_raw: int,
	decay_coefficient_raw: int
) -> int:
	# 低速阶段：固定向 0 减少 LOW_SPEED_DECAY_RAW。
	if _is_low_speed_raw(velocity_raw):
		return int(move_toward(velocity_raw, 0, LOW_SPEED_DECAY_RAW))

	# 高速阶段：根据衰减系数通过整数移位计算速度损耗。
	var velocity_loss_raw := _calculate_signed_velocity_loss_raw(
		velocity_raw,
		decay_coefficient_raw
	)
	return velocity_raw - velocity_loss_raw


## 使用移位和加法计算有符号速度损耗，保留 FC 整数取整行为。
func _calculate_signed_velocity_loss_raw(
	velocity_raw: int,
	decay_coefficient_raw: int
) -> int:
	match decay_coefficient_raw:
		DECAY_COEFFICIENT_1_16_RAW: # 1/16
			return velocity_raw >> 4
		DECAY_COEFFICIENT_3_32_RAW: # 3/32 = 1/16 + 1/32
			return (velocity_raw >> 4) + (velocity_raw >> 5)
		DECAY_COEFFICIENT_1_8_RAW:  # 1/8
			return velocity_raw >> 3
		DECAY_COEFFICIENT_3_16_RAW: # 3/16 = 1/8 + 1/16
			return (velocity_raw >> 3) + (velocity_raw >> 4)
		DECAY_COEFFICIENT_1_4_RAW:  # 1/4
			return velocity_raw >> 2
		_:
			push_error("BallHorizontalMovement: 不支持的速度衰减系数：%d raw" % decay_coefficient_raw)
			return 0


## FC 原版低速范围：-256 <= velocity_raw < 256（-1.0 属低速，+1.0 不属低速）。
func _is_low_speed_raw(velocity_raw: int) -> bool:
	return (
		velocity_raw >= -FixedPoint.RAW_ONE
		and velocity_raw < FixedPoint.RAW_ONE
	)


func _get_decay_coefficient_raw(
	ground_type: Types.GroundType,
	ball_wetness: Ball.Wetness
) -> int:
	var wetness_index: int = 1 if ball_wetness == Ball.Wetness.HEAVY_WET else 0
	var ground_index: int = int(ground_type)

	if ground_index < 0 or ground_index >= DECAY_TABLE_RAW.size():
		push_error("BallHorizontalMovement: 无效的地面类型索引：%d" % ground_index)
		return 0

	return DECAY_TABLE_RAW[ground_index][wetness_index]
