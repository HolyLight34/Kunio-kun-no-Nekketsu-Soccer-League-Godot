class_name PassTargetDetector
extends Area2D

## 传球目标检测组件：
## - 根据搜索方向旋转扇形检测区域；
## - 从区域内找出最近的接球队友；
## - 无人接应时返回默认传球目标偏移（96 px）。

@export var player: Player

const DEFAULT_PASS_DISTANCE: float = 96.0


## 旋转搜索区域朝向指定方向。
func set_search_direction(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	rotation = direction.angle()


## 从当前搜索区域内选择距离最近的接球队友（没有则返回 null）。
func find_best_target() -> Player:
	if player == null:
		return null

	var player_pos := player.get_logical_position()
	var best_target: Player = null
	var best_dist_sq: float = INF

	for body in get_overlapping_bodies():
		if body is not Player or body == player:
			continue
		var teammate := body as Player
		if teammate.team_id != player.team_id:
			continue

		var dist_sq := player_pos.distance_squared_to(teammate.get_logical_position())
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_target = teammate

	return best_target


## 无人接应时，按当前搜索方向（纯上下时结合角色朝向）返回默认传球目标偏移。
func get_default_target_offset() -> Vector2i:
	var search_dir := Vector2.RIGHT.rotated(rotation)
	var dir_x := signf(search_dir.x)
	var dir_y := signf(search_dir.y)

	# 纯上 / 纯下时，X 方向由角色朝向补出斜角
	if is_zero_approx(search_dir.x):
		dir_x = signf(player.facing_direction.x)

	if is_zero_approx(search_dir.y):
		return Vector2i(int(dir_x * DEFAULT_PASS_DISTANCE), 0)

	var default_dir := Vector2(dir_x, dir_y).normalized()
	return Vector2i(
		int(default_dir.x * DEFAULT_PASS_DISTANCE),
		int(default_dir.y * DEFAULT_PASS_DISTANCE)
	)
