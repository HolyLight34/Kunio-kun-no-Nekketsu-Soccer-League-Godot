class_name PlayerHorizontalMovement
extends Node


# ==============================================================================
# 信号
# ==============================================================================

signal right_boundary_touched(
	position: Vector2,
	velocity: Vector2
)


# ==============================================================================
# 常量
# ==============================================================================

## FC 基础方向速度（8.0 * 256 = 2048 raw）。
const DIRECTION_BASE_SPEED: int = 8

## 空中方向微调步长。
const AIR_STEERING_STEP: float = 0.046875

## 空中水平速度上限（8.8 定点：1536 = 6.0，1024 = 4.0）。
const MAX_AIR_VX_RAW: int = 1536
const MAX_AIR_VY_RAW: int = 1024

## FC 原版角色水平减速表（8.8 定点 raw 值，256 = 1.0）。
## 行 = Types.PlayerDecelMode，列 = Types.GroundType [NORMAL, PUDDLE, SWAMP, SAND]。
const DECELERATION_RAW_TABLE: Array = [
	# NORMAL  PUDDLE  SWAMP  SAND
	[160, 64,  192, 192], # MODE_1: 滑铲、地面肘击、特殊撞击、趴地左右爬行等（VX/VY 同减）
	[256, 64,  256, 256], # MODE_2: 反向刹车（先清 VY，只减 VX）
	[256, 256, 768, 768], # MODE_3: 胸部停球、落地、地面踢传挑喊等（VX/VY 同减，需清 VY 时在 enter 调 clear_y_velocity）
	[192, 128, 768, 768], # MODE_4: 站立 Idle（先清 VY，只减 VX）
	[128, 32,  192, 192], # MODE_5: 受击反弹 Rebound（先清 VY，只减 VX）
	[256, 16,  256, 256], # MODE_6: 倒地滑行 Downed（先清 VY，只减 VX）
]

## 减速时需要先清零 VY、只对 VX 衰减的模式列表（ROM $9B34）。
const CLEAR_VY_MODES: Array[Types.PlayerDecelMode] = [
	Types.PlayerDecelMode.MODE_2,
	Types.PlayerDecelMode.MODE_4,
	Types.PlayerDecelMode.MODE_5,
	Types.PlayerDecelMode.MODE_6,
]


# ==============================================================================
# 导出配置
# ==============================================================================

@export_group("边界")
@export var enable_right_boundary: bool = false
@export var right_boundary_integer: int = 865


# ==============================================================================
# 权威物理与环境状态
# ==============================================================================

## 当前脚下地面类型（由 Player 每帧开头同步）。
var current_ground_type: Types.GroundType = Types.GroundType.NORMAL

## XY 权威位置（1 / 256 子像素）。
var horizontal_position_raw: Vector2i = Vector2i.ZERO

## XY 权威速度（每个 Logic Tick 的位移，单位 1 / 256 子像素）。
var horizontal_velocity_raw: Vector2i = Vector2i.ZERO


# ==============================================================================
# 外部访问接口
# ==============================================================================

func set_horizontal_position(value: Vector2) -> void:
	horizontal_position_raw = FixedPoint.vector_to_raw(value)


func get_horizontal_position() -> Vector2:
	return FixedPoint.vector_from_raw(horizontal_position_raw)


func get_horizontal_position_integer() -> Vector2i:
	return FixedPoint.raw_vector_to_integer(horizontal_position_raw)


func get_horizontal_position_raw() -> Vector2i:
	return horizontal_position_raw


func set_horizontal_velocity(value: Vector2) -> void:
	horizontal_velocity_raw = FixedPoint.vector_to_raw(value)


func get_horizontal_velocity() -> Vector2:
	return FixedPoint.vector_from_raw(horizontal_velocity_raw)


# ==============================================================================
# 移动与减速控制
# ==============================================================================

## 根据速度和方向生成 FC 风格水平速度。
## speed 例如 2.375；direction 例如 Vector2.RIGHT。
func set_move_velocity(
	speed: float,
	direction: Vector2
) -> void:
	if direction.is_zero_approx():
		horizontal_velocity_raw = Vector2i.ZERO
		return

	var base_velocity_raw := _get_reference_velocity_raw(direction.normalized())
	var factor := _to_fc_factor(speed)
	horizontal_velocity_raw = _velocity_from_factor(factor, base_velocity_raw)


## FC 特定规则：Y 轴速度算术右移一位（减半）。
func halve_y_velocity() -> void:
	horizontal_velocity_raw.y >>= 1

func halve_velocity() -> void:
	horizontal_velocity_raw.x >>= 1
	horizontal_velocity_raw.y >>= 1

## 清零 Y 轴水平速度，保留 X 轴惯性（ROM $9B34）。
func clear_y_velocity() -> void:
	horizontal_velocity_raw.y = 0


## 空中方向微调。
func apply_air_steering(direction: Vector2) -> void:
	if not direction.is_zero_approx():
		var steering_delta := direction.normalized() * AIR_STEERING_STEP
		horizontal_velocity_raw += FixedPoint.vector_to_raw(steering_delta)
	clamp_velocity()


## 限制空中水平速度在最大范围内。
func clamp_velocity() -> void:
	horizontal_velocity_raw.x = clampi(
		horizontal_velocity_raw.x,
		-MAX_AIR_VX_RAW,
		MAX_AIR_VX_RAW
	)
	horizontal_velocity_raw.y = clampi(
		horizontal_velocity_raw.y,
		-MAX_AIR_VY_RAW,
		MAX_AIR_VY_RAW
	)


## 按指定模式与当前地面类型执行一步水平减速。
## CLEAR_VY_MODES 中的模式会直接清零 VY，其余模式对 VX/VY 同时衰减。
func decelerate(mode: Types.PlayerDecelMode) -> void:
	var decel_raw: int = DECELERATION_RAW_TABLE[mode][current_ground_type]

	horizontal_velocity_raw.x = int(move_toward(horizontal_velocity_raw.x, 0, decel_raw))

	if mode in CLEAR_VY_MODES:
		horizontal_velocity_raw.y = 0
	else:
		horizontal_velocity_raw.y = int(move_toward(horizontal_velocity_raw.y, 0, decel_raw))


## 强制立即停止（瞬间清空水平速度，不带滑行）。
func stop_immediately() -> void:
	horizontal_velocity_raw = Vector2i.ZERO


# ==============================================================================
# Logic Tick
# ==============================================================================

## 每个 FC Logic Tick 调用一次，将当前速度积分到水平位置。
func logic_tick() -> void:
	horizontal_position_raw += horizontal_velocity_raw


# ==============================================================================
# FC 速度生成（内部算法）
# ==============================================================================

## 将现代速度转换成 FC Factor（例如 2.375 * 16 = 38 = $26）。
func _to_fc_factor(speed: float) -> int:
	return clampi(roundi(speed * 16.0), 0, 255)


## 根据归一化方向生成 FC 8.8 基础方向速度。
func _get_reference_velocity_raw(direction_normalized: Vector2) -> Vector2i:
	var base_velocity := direction_normalized * DIRECTION_BASE_SPEED
	return FixedPoint.vector_to_raw(base_velocity)


## 模拟 FC 原版 6502 逐位移位加法，保留每次算术右移产生的整数取整行为。
func _velocity_from_factor(
	factor: int,
	base_velocity_raw: Vector2i
) -> Vector2i:
	var result := Vector2i.ZERO
	var work_factor: int = factor & 255
	var work_base_velocity := base_velocity_raw

	for _i in range(8):
		var carry: bool = (work_factor & 128) != 0
		work_factor = (work_factor << 1) & 255

		if carry:
			result += work_base_velocity

		work_base_velocity = Vector2i(
			work_base_velocity.x >> 1,
			work_base_velocity.y >> 1
		)

	return result


# ==============================================================================
# 右边界（内部规则）
# ==============================================================================

## 已确认的 FC 右边界规则：只判断整数部分，超出时修正整数并保留低 8 位子像素。
func _apply_confirmed_right_boundary() -> void:
	if not enable_right_boundary:
		return

	var integer_x: int = horizontal_position_raw.x >> 8
	if integer_x < right_boundary_integer:
		return

	if integer_x > right_boundary_integer:
		horizontal_position_raw.x = (
			right_boundary_integer * FixedPoint.RAW_ONE
			+ (horizontal_position_raw.x & 255)
		)

	right_boundary_touched.emit(
		get_horizontal_position(),
		get_horizontal_velocity()
	)
