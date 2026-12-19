class_name Field
extends Node


## =============================================================================
## Field
##
## 足球场的场地信息入口。
##
## 负责：
## - 通过 BaseTerrain / SpecialTerrain 两个 TileMapLayer 查询指定位置的地面类型。
## - 管理球门边界、出界判断与球场坐标镜像。
## - 为 BallActionCalculator 提供初始化所需的场地数据。
##
## 不负责：
## - 角色或足球的运动计算。
## - 足球湿度、反弹和衰减规则。
## - 射门、传球等足球动作的参数计算。
## =============================================================================


## =============================================================================
## 场地配置
## =============================================================================

## 当前启用的球场场景根节点（内含 BaseTerrain / SpecialTerrain / LeftGoal / RightGoal）。
@export var active_field: Node2D

## TileSet 中自定义数据层的名称（与编辑器里配置的名字保持一致）。
const TERRAIN_DATA_LAYER := "ground_type"

var _base_terrain_map: TileMapLayer
var _special_terrain_map: TileMapLayer
var _left_goal: Sprite2D
var _right_goal: Sprite2D


## =============================================================================
## FC 球场常量
## =============================================================================

## 球场逻辑宽度。
const FIELD_WIDTH: int = 896

## 最后一个整数像素坐标。
const LAST_PIXEL_X: int = FIELD_WIDTH - 1

## =============================================================================
## FC 球场边界常量（ROM bank 0D: $B7BA-$B8AB，已减 64 换算为 Godot 坐标）
##
## 梯形斜率统一为 1/8：
##   offset     = max(0, int(y) - Y_MIN) >> 3
##   left_x(y)  = LEFT_TOP_X - offset
##   right_x(y) = FIELD_WIDTH - left_x(y)
## =============================================================================

## 角色活动边界（ROM: Y=40..352, 左顶X=168, 右顶X=856）。
const PLAYER_Y_MIN: int = 40
const PLAYER_Y_MAX: int = 352
const PLAYER_LEFT_TOP_X: int = 104

## 足球出界边界 / 底线与门线（ROM: Y=48..348, 左顶X=160, 右顶X=864）。
const BALL_Y_MIN: int = 48
const BALL_Y_MAX: int = 348
const BALL_LEFT_TOP_X: int = 96


## =============================================================================
## FC 球门与门框常量（ROM bank 0D: $BAB6-$BB98，已减 64 换算为 Godot 坐标）
## =============================================================================

## 球门内口 Y 范围（ROM: $00A4..$00E4）。
const GOAL_TOP_Y: int = 164
const GOAL_BOTTOM_Y: int = 228

## 左右门柱撞柱外沿 Y（ROM: 上门柱 $0095..$00A3，下门柱 $00E5..$00F3）。
const GOAL_POST_TOP_Y: int = 149
const GOAL_POST_BOTTOM_Y: int = 243

## 球门横梁高度 Z（ROM: Z <= $002F 进球，$0030..$003F 撞横梁，Z >= $0040 打高）。
const GOAL_MAX_Z: int = 47
const GOAL_CROSSBAR_MAX_Z: int = 63

## 左侧球网后沿 X（ROM: $0070 = 112；镜像右侧为 896 - 48 = 848）。
const LEFT_GOAL_NET_BACK_X: int = 48

## =============================================================================
## 向左进攻的原始场地数据
## =============================================================================

const FIELD_CENTER: Vector2 = Vector2(448, 192)

## 左侧球门中心，用于射门方向计算。
const LEFT_GOAL_CENTER := Vector2(64, 192)

## 左侧球门后方目标点，用于进门后的方向计算。
const LEFT_GOAL_BEHIND := Vector2(-64, 192)

## 特殊射门重力参考线。
const LEFT_SHOT_GRAVITY_REFERENCE_X: int = 272


enum OutOfBoundsType {
	NONE,
	TOP_SIDELINE,
	BOTTOM_SIDELINE,
	LEFT_ENDLINE,
	RIGHT_ENDLINE,
}

enum GoalSide {
	NONE,
	LEFT,
	RIGHT,
}


func _ready() -> void:
	_bind_active_field()


## 运行时切换球场时可调用。
func set_active_field(field_node: Node2D) -> void:
	active_field = field_node
	_bind_active_field()


func _bind_active_field() -> void:
	if active_field == null:
		_base_terrain_map = null
		_special_terrain_map = null
		_left_goal = null
		_right_goal = null
		return

	_base_terrain_map = active_field.get_node_or_null("BaseTerrain") as TileMapLayer
	_special_terrain_map = active_field.get_node_or_null("SpecialTerrain") as TileMapLayer
	_left_goal = active_field.get_node_or_null("LeftGoal") as Sprite2D
	_right_goal = active_field.get_node_or_null("RightGoal") as Sprite2D


## =============================================================================
## 地形查询
## =============================================================================

## 返回指定位置的地面类型（优先查特殊地形层，再查基础地皮层）。
func get_ground_type_at(world_position: Vector2) -> Types.GroundType:
	if _special_terrain_map != null:
		var special_cell: Vector2i = _special_terrain_map.local_to_map(
			_special_terrain_map.to_local(world_position)
		)
		var special_data: TileData = _special_terrain_map.get_cell_tile_data(special_cell)
		if special_data != null:
			return special_data.get_custom_data(TERRAIN_DATA_LAYER) as Types.GroundType

	if _base_terrain_map != null:
		var base_cell: Vector2i = _base_terrain_map.local_to_map(
			_base_terrain_map.to_local(world_position)
		)
		var base_data: TileData = _base_terrain_map.get_cell_tile_data(base_cell)
		if base_data != null:
			return base_data.get_custom_data(TERRAIN_DATA_LAYER) as Types.GroundType

	return Types.GroundType.NORMAL


## =============================================================================
## 边界与进球判定
## =============================================================================

## 返回指定 Y 处，足球左侧底线（含左门线）的 X 坐标。
func get_ball_left_endline_x(y: float) -> float:
	return float(BALL_LEFT_TOP_X) - maxf(0.0, y - float(BALL_Y_MIN)) / 8.0


## 返回指定 Y 处，足球右侧底线（含右门线）的 X 坐标（镜像对称）。
func get_ball_right_endline_x(y: float) -> float:
	return float(FIELD_WIDTH) - get_ball_left_endline_x(y)


## 判断足球是否已经进入左/右球门。
## 调用顺序：先 check_goal()，返回 NONE 再 check_ball_out_of_bounds()。
func check_goal(ball_pos: Vector3) -> GoalSide:
	if ball_pos.y < GOAL_TOP_Y or ball_pos.y > GOAL_BOTTOM_Y:
		return GoalSide.NONE
	if ball_pos.z > GOAL_MAX_Z:
		return GoalSide.NONE

	if ball_pos.x < get_ball_left_endline_x(ball_pos.y):
		return GoalSide.LEFT
	if ball_pos.x > get_ball_right_endline_x(ball_pos.y):
		return GoalSide.RIGHT
	return GoalSide.NONE


## 判断足球是否在界内，或越过了哪条边线/底线。
func check_ball_out_of_bounds(ball_pos: Vector3) -> OutOfBoundsType:
	if ball_pos.y < BALL_Y_MIN:
		return OutOfBoundsType.TOP_SIDELINE
	if ball_pos.y > BALL_Y_MAX:
		return OutOfBoundsType.BOTTOM_SIDELINE
	if ball_pos.x < get_ball_left_endline_x(ball_pos.y):
		return OutOfBoundsType.LEFT_ENDLINE
	if ball_pos.x > get_ball_right_endline_x(ball_pos.y):
		return OutOfBoundsType.RIGHT_ENDLINE
	return OutOfBoundsType.NONE


## =============================================================================
## 坐标镜像
## =============================================================================

## 镜像连续逻辑坐标。
##
## 例如：
## 左球门中心 (64, 192) -> 右球门中心 (832, 192)
func mirror_position(position: Vector2) -> Vector2:
	return Vector2(
		FIELD_WIDTH - position.x,
		position.y
	)


## 镜像整数像素索引。
##
## 整数像素范围为 0～895，因此使用 895 - x。
func mirror_pixel_x(pixel_x: int) -> int:
	return LAST_PIXEL_X - pixel_x


## =============================================================================
## 足球动作场地数据
## =============================================================================

## 创建足球动作计算器所需的场地数据。
##
## 根据向左进攻的原始数据，生成左右两套目标坐标。
## 仅负责准备场地信息，不执行足球动作计算。
##
## 通常由 SoccerMatch 在初始化时调用一次。
func create_ball_field_data() -> BallFieldData:
	var data := BallFieldData.new()

	data.field_width = FIELD_WIDTH

	# 球门中心
	data.left_goal_center = LEFT_GOAL_CENTER
	data.right_goal_center = mirror_position(LEFT_GOAL_CENTER)

	# 球门后方目标点
	data.left_goal_behind = LEFT_GOAL_BEHIND
	data.right_goal_behind = mirror_position(LEFT_GOAL_BEHIND)

	# 特殊射门重力参考线
	data.left_gravity_reference_x = LEFT_SHOT_GRAVITY_REFERENCE_X
	data.right_gravity_reference_x = (
		FIELD_WIDTH - LEFT_SHOT_GRAVITY_REFERENCE_X
	)

	return data
