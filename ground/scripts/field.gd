class_name Field
extends Node


## =============================================================================
## Field
##
## 足球场的场地几何与地形查询中心。
##
## 负责：
## - 通过 BaseTerrain / SpecialTerrain 两个 TileMapLayer 查询指定位置的地面类型。
## - 提供边界、进球、出界、球网碰撞的几何查询。
## - 控制左右球门精灵的显示帧（正常 / 鼓包 / 破网）。
## - 为 BallActionCalculator 提供场地目标数据。
##
## 不负责：
## - 修改角色或足球的速度与位置。
## - 维护比分、计时或比赛阶段（由 MatchReferee 负责）。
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
## 球场几何常量（全部为 Godot 世界坐标）
## =============================================================================

## 球场逻辑宽度与中圈中心。
const FIELD_WIDTH: int = 896
const FIELD_CENTER: Vector2 = Vector2(448, 192)

## 角色活动边界（梯形斜率 1/8：Y 越大，左边界越靠左、右边界越靠右）。
const PLAYER_Y_MIN: int = 40
const PLAYER_Y_MAX: int = 352
const PLAYER_LEFT_TOP_X: int = 104
const PLAYER_RIGHT_TOP_X: int = 792

## 足球出界边界 / 底线与门线。
const BALL_Y_MIN: int = 48
const BALL_Y_MAX: int = 348
const BALL_LEFT_TOP_X: int = 96
const BALL_RIGHT_TOP_X: int = 800

## 球门与门框坐标。
const GOAL_TOP_Y: int = 164
const GOAL_BOTTOM_Y: int = 228
const GOAL_POST_TOP_Y: int = 149
const GOAL_POST_BOTTOM_Y: int = 243
const GOAL_MAX_Z: int = 47
const GOAL_CROSSBAR_MAX_Z: int = 63
const LEFT_GOAL_NET_BACK_X: int = 48
const RIGHT_GOAL_NET_BACK_X: int = 848

## 足球动作目标点（左 / 右球门）。
const LEFT_GOAL_CENTER := Vector2(64, 192)
const RIGHT_GOAL_CENTER := Vector2(832, 192)
const LEFT_GOAL_BEHIND := Vector2(-64, 192)
const RIGHT_GOAL_BEHIND := Vector2(960, 192)
const LEFT_SHOT_GRAVITY_REFERENCE_X: int = 272
const RIGHT_SHOT_GRAVITY_REFERENCE_X: int = 624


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

enum GoalFrameHitType {
	NONE,
	POST,     ## 撞门柱（上 / 下门柱统一）
	CROSSBAR, ## 撞横梁
}
## 球门内撞网查询结果。
class GoalNetCollision extends RefCounted:
	var hit_x: bool = false
	var hit_y: bool = false
	var hit_z: bool = false
	var clamped_pos: Vector3 = Vector3.ZERO

	func has_hit() -> bool:
		return hit_x or hit_y or hit_z


func _ready() -> void:
	_bind_active_field()


## 运行时切换球场时可调用。
func set_active_field(field_node: Node2D) -> void:
	active_field = field_node
	_bind_active_field()


## 返回指定 Y 处，角色左侧活动边界的 X 坐标（越往下越靠左）。
func get_player_left_bound_x(y: float) -> float:
	return float(PLAYER_LEFT_TOP_X) - maxf(0.0, y - float(PLAYER_Y_MIN)) / 8.0


## 返回指定 Y 处，角色右侧活动边界的 X 坐标（越往下越靠右）。
func get_player_right_bound_x(y: float) -> float:
	return float(PLAYER_RIGHT_TOP_X) + maxf(0.0, y - float(PLAYER_Y_MIN)) / 8.0


## 将角色逻辑坐标限制在梯形球场活动范围内。
func clamp_player_position(pos: Vector2) -> Vector2:
	var clamped_y := clampf(pos.y, float(PLAYER_Y_MIN), float(PLAYER_Y_MAX))
	var left_x := get_player_left_bound_x(clamped_y)
	var right_x := get_player_right_bound_x(clamped_y)
	var clamped_x := clampf(pos.x, left_x, right_x)
	return Vector2(clamped_x, clamped_y)
## 判断足球到达门线时是否撞到门柱或横梁。
func check_goal_frame_hit(ball_pos: Vector3) -> GoalFrameHitType:
	var at_left := ball_pos.x < get_ball_left_endline_x(ball_pos.y)
	var at_right := ball_pos.x > get_ball_right_endline_x(ball_pos.y)
	if not at_left and not at_right:
		return GoalFrameHitType.NONE

	# 飞过横梁顶部（Z > 63）→ 打高出界，不撞框
	if ball_pos.z > GOAL_CROSSBAR_MAX_Z:
		return GoalFrameHitType.NONE

	# 撞上 / 下门柱
	if (ball_pos.y >= GOAL_POST_TOP_Y and ball_pos.y < GOAL_TOP_Y) or (ball_pos.y > GOAL_BOTTOM_Y and ball_pos.y <= GOAL_POST_BOTTOM_Y):
		return GoalFrameHitType.POST

	# 撞横梁（Y 在门内，Z 在 48..63）
	if ball_pos.y >= GOAL_TOP_Y and ball_pos.y <= GOAL_BOTTOM_Y and ball_pos.z > GOAL_MAX_Z:
		return GoalFrameHitType.CROSSBAR

	return GoalFrameHitType.NONE
## 将撞框后的足球 X 拉回门线内侧（防止同帧或下帧误判出界 / 重复撞框）。
func clamp_ball_inside_goal_line(ball_pos: Vector3) -> Vector3:
	var result := ball_pos
	var left_x := get_ball_left_endline_x(ball_pos.y)
	var right_x := get_ball_right_endline_x(ball_pos.y)
	if result.x < left_x:
		result.x = left_x
	elif result.x > right_x:
		result.x = right_x
	return result
## 绑定当前激活球场场景下的地形层与左右球门精灵节点。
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
## 边界、进球与球网查询
## =============================================================================

## 返回指定 Y 处，足球左侧底线（含左门线）的 X 坐标（越往下越靠左）。
func get_ball_left_endline_x(y: float) -> float:
	return float(BALL_LEFT_TOP_X) - maxf(0.0, y - float(BALL_Y_MIN)) / 8.0


## 返回指定 Y 处，足球右侧底线（含右门线）的 X 坐标（越往下越靠右）。
func get_ball_right_endline_x(y: float) -> float:
	return float(BALL_RIGHT_TOP_X) + maxf(0.0, y - float(BALL_Y_MIN)) / 8.0


## 判断足球是否已经进入左 / 右球门。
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


## 判断足球是否在界内，或越过了哪条边线 / 底线。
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


## 查询球进入球门后，是否撞到后网 / 上下侧网 / 顶网。
func check_goal_net_collision(ball_pos: Vector3) -> GoalNetCollision:
	var result := GoalNetCollision.new()
	result.clamped_pos = ball_pos

	if ball_pos.x < LEFT_GOAL_NET_BACK_X:
		result.clamped_pos.x = LEFT_GOAL_NET_BACK_X
		result.hit_x = true
	elif ball_pos.x > RIGHT_GOAL_NET_BACK_X:
		result.clamped_pos.x = RIGHT_GOAL_NET_BACK_X
		result.hit_x = true

	if ball_pos.y < GOAL_TOP_Y:
		result.clamped_pos.y = GOAL_TOP_Y
		result.hit_y = true
	elif ball_pos.y > GOAL_BOTTOM_Y:
		result.clamped_pos.y = GOAL_BOTTOM_Y
		result.hit_y = true

	if ball_pos.z > GOAL_MAX_Z:
		result.clamped_pos.z = GOAL_MAX_Z
		result.hit_z = true

	return result

## 根据 X 坐标切换对应侧球门的显示帧（0 = 正常，1 = 鼓包，2 = 破网）。
func set_goal_net_frame_by_x(pos_x: float, frame_index: int) -> void:
	if pos_x < FIELD_CENTER.x and _left_goal != null:
		_left_goal.frame = frame_index
	elif pos_x >= FIELD_CENTER.x and _right_goal != null:
		_right_goal.frame = frame_index


## 将左右球门全部恢复为正常帧（开球重置时调用）。
func reset_goal_nets() -> void:
	if _left_goal != null:
		_left_goal.frame = 0
	if _right_goal != null:
		_right_goal.frame = 0


## =============================================================================
## 足球动作场地数据
## =============================================================================

## 创建足球动作计算器所需的场地数据（直接赋值，不再镜像计算）。
func create_ball_field_data() -> BallFieldData:
	var data := BallFieldData.new()
	data.field_width = FIELD_WIDTH
	data.left_goal_center = LEFT_GOAL_CENTER
	data.right_goal_center = RIGHT_GOAL_CENTER
	data.left_goal_behind = LEFT_GOAL_BEHIND
	data.right_goal_behind = RIGHT_GOAL_BEHIND
	data.left_gravity_reference_x = LEFT_SHOT_GRAVITY_REFERENCE_X
	data.right_gravity_reference_x = RIGHT_SHOT_GRAVITY_REFERENCE_X
	return data
