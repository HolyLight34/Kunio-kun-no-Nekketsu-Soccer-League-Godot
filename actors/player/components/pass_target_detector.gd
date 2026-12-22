## FC 传球目标检测组件。
##
## 负责：
## - 根据传球方向调整队友搜索区域。
## - 从当前搜索区域内寻找最佳接球队友。
## - 按 FC 固定球队成员顺序进行候选比较。
## - 根据 FC 距离评分规则选择目标。
## - 没有合适队友时，根据搜索方向和角色朝向
##   计算 FC 默认传球目标偏移。
##
## 本组件只负责回答：
##
##     “有没有合适的传球目标？”
##
## 以及：
##
##     “没有目标时，FC 默认目标偏移是多少？”
##
## 本组件不负责：
## - 构造 PassData / HitInfo。
## - 获取足球位置。
## - 将偏移转换成最终世界目标位置。
## - 计算足球传球速度或轨迹。
##
## PassData 由上层 Player 构造。
## Ball 在真正收到 PASS Hit 时，根据自己的当前位置解析 PassData。
class_name PassTargetDetector
extends Area2D


# ==============================================================================
# 外部依赖
# ==============================================================================

## 当前执行传球的角色。
##
## 用于：
## - 排除自己
## - 获取当前位置
## - 获取角色面朝方向
@export var player: Player


## 队友列表。
##
## 必须按照 FC 固定的球队成员扫描顺序保存。
##
## FC 在距离评分相同时使用 <=，
## 因此后扫描到的角色会覆盖之前的角色。
var teammates: Array[Player] = []


# ==============================================================================
# 常量
# ==============================================================================

## 无人接应时默认传球目标与足球之间的距离。
##
## 水平：
##
##     96
##
## 45°：
##
##     int(96 * 0.707106...)
##     = 67
const DEFAULT_PASS_DISTANCE: float = 96.0


# ==============================================================================
# 对外接口
# ==============================================================================

## 设置当前传球目标搜索方向。
##
## CollisionPolygon2D 默认朝右，因此直接使用方向角度
## 旋转整个搜索区域。
##
## 这里只改变真实搜索方向。
## 角色 facing 不影响搜索区域方向。
func set_search_direction(direction: Vector2) -> void:

	if direction == Vector2.ZERO:
		return

	rotation = direction.angle()


## 获取当前搜索区域中的最佳传球目标。
##
## 找到目标：
##     返回 Player。
##
## 没有目标：
##     返回 null。
##
## 本方法只负责目标搜索，
## 不负责生成 PassData。
func find_best_target() -> Player:
	return _find_best_pass_target()


## 获取无人接应时的 FC 默认目标偏移。
##
## 返回值表示：
##
##     最终目标位置 - 足球命中时的整数位置
##
## 例如：
##
##     (96, 0)
##     (-96, 0)
##     (67, -67)
##     (-67, 67)
##
## 本方法不需要足球位置。
## 最终目标位置由 Ball 在收到 PASS Hit 时计算。
func get_default_target_offset() -> Vector2i:
	return _calculate_default_target_offset()


# ==============================================================================
# 目标搜索
# ==============================================================================

## 从当前搜索区域内选择最佳接球队友。
func _find_best_pass_target() -> Player:
	# Area2D 只负责告诉我们：
	# 当前有哪些 Player 位于搜索区域。
	#
	# 最终扫描顺序不能依赖 get_overlapping_bodies()，
	# 因为 FC 使用固定球队成员顺序。
	var candidates: Dictionary = {}

	for body: Node2D in get_overlapping_bodies():
		if body is Player:
			candidates[body] = true

	var player_pos := player.get_logical_position()

	var best_target: Player = null
	var best_dist_sq: float = INF

	# 按球队成员顺序扫描，距离相等时后扫描者覆盖（还原 FC <= 规则）。
	for teammate: Player in teammates:
		if teammate == player:
			continue

		if not candidates.has(teammate):
			continue

		var dist_sq := player_pos.distance_squared_to(teammate.get_logical_position())
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best_target = teammate

	return best_target


# ==============================================================================
# 默认目标偏移
# ==============================================================================

## 计算无人接应时，相对于足球位置的 FC 默认目标偏移。
##
## 本方法只计算偏移，不需要知道足球位置。
##
## 通常根据当前搜索方向生成。
##
## FC 特殊规则：
##
## 当搜索方向为纯上 / 纯下时，
## 搜索区域仍然保持纯上 / 纯下，
## 但默认目标的 X 方向由角色 facing 决定。
func _calculate_default_target_offset() -> Vector2i:
	var search_direction := _get_search_direction()

	var direction_x := signf(
		search_direction.x
	)

	var direction_y := signf(
		search_direction.y
	)

	# --------------------------------------------------------------------------
	# 纯上 / 纯下
	# --------------------------------------------------------------------------
	#
	# 搜索方向：
#
	#     UP
	#
	# facing：
	#
	#     RIGHT
	#
	# 默认目标偏移：
	#
	#     (67, -67)
	if is_zero_approx(search_direction.x):
		direction_x = signf(
			player.facing_direction.x
		)

	# --------------------------------------------------------------------------
	# 纯左 / 纯右
	# --------------------------------------------------------------------------

	if is_zero_approx(search_direction.y):
		return Vector2i(
			int(
				direction_x
				* DEFAULT_PASS_DISTANCE
			),
			0
		)

	# --------------------------------------------------------------------------
	# 斜方向
	# --------------------------------------------------------------------------
	#
	# 包括：
	#
	# - 原本就是斜方向
	# - 纯上 / 纯下根据 facing 补出的斜方向
	var default_direction := Vector2(
		direction_x,
		direction_y
	).normalized()

	# FC 使用截断。
	#
	# 96 * 0.707106...
	#     = 67.88...
	#
	# int()
	#     ↓
	#     67
	return Vector2i(
		int(
			default_direction.x
			* DEFAULT_PASS_DISTANCE
		),
		int(
			default_direction.y
			* DEFAULT_PASS_DISTANCE
		)
	)


## 获取当前搜索区域代表的逻辑搜索方向。
##
## CollisionPolygon2D 默认朝右，
## 因此 Vector2.RIGHT 根据当前 rotation 旋转后，
## 就是当前真实搜索方向。
func _get_search_direction() -> Vector2:
	return Vector2.RIGHT.rotated(
		rotation
	)
