class_name AIPlayerController
extends PlayerController

## FC 原版阵型 0 基准坐标（Bank $06 $86EC，向右进攻基准；向左进攻时 X 镜像为 896 - x）。
const FORMATION_0: Dictionary[SoccerTeam.Slot, Vector2] = {
	SoccerTeam.Slot.CENTER_FORWARD:  Vector2(448.0, 192.0),
	SoccerTeam.Slot.TOP_FORWARD:     Vector2(656.0, 128.0),
	SoccerTeam.Slot.BOTTOM_FORWARD:  Vector2(656.0, 256.0),
	SoccerTeam.Slot.TOP_DEFENDER:    Vector2(224.0, 128.0),
	SoccerTeam.Slot.BOTTOM_DEFENDER: Vector2(224.0, 256.0),
	SoccerTeam.Slot.GOALKEEPER:      Vector2(96.0, 192.0),
}
## 是否满足 FC Task $0C 条件：我方控球 + 持球者在己方中后场（192 ~ 448）+ 我是前锋。
func _should_use_midfield_support(slot: SoccerTeam.Slot) -> bool:
	if not MIDFIELD_SUPPORT_OFFSETS.has(slot):
		return false
	if _ball.carrier == null or _ball.carrier.team_id != _team.team_id:
		return false

	var carrier_x := _ball.carrier.get_logical_position().x + _ball.carrier.facing_direction.x * 32.0
	var is_right_attack := _team.attack_direction == Types.TeamAttackDirection.RIGHT
	if is_right_attack:
		return carrier_x >= 192.0 and carrier_x < Field.FIELD_CENTER.x
	return carrier_x > Field.FIELD_CENTER.x and carrier_x <= 704.0


## 计算 Task $0C 目标点：持球者坐标 + 相对偏移 + 边界钳制（FC $8822 Y 钳制 48~352）。
func _get_midfield_support_target(slot: SoccerTeam.Slot) -> Vector2:
	var dir_sign := 1.0 if _team.attack_direction == Types.TeamAttackDirection.RIGHT else -1.0
	var off: Vector2 = MIDFIELD_SUPPORT_OFFSETS[slot]
	var carrier_pos := _ball.carrier.get_logical_position()
	return Vector2(
		clampf(carrier_pos.x + off.x * dir_sign, 96.0, 800.0),
		clampf(carrier_pos.y + off.y, 48.0, 352.0)
	)
## FC Task $0C（Bank $06 $9847）：己方中后场持球时，前锋相对持球者的策应偏移（向右进攻基准）。
const MIDFIELD_SUPPORT_OFFSETS: Dictionary[SoccerTeam.Slot, Vector2] = {
	SoccerTeam.Slot.CENTER_FORWARD: Vector2(-48.0, 48.0),
	SoccerTeam.Slot.TOP_FORWARD:    Vector2(81.0, -69.0),
	SoccerTeam.Slot.BOTTOM_FORWARD: Vector2(87.0, 65.0),
}
const HALF_PUSH_OFFSET_X: float = 192.0 # FC $869D: 持球过中线整体前移 $C0
const ARRIVE_DISTANCE: float = 10.0

var _team: SoccerTeam
var _ball: Ball

## 持球过中线时整体前压 +192px 的槽位（两翼前锋基准点已在禁区前，不重复前移）。
const MIDLINE_PUSH_SLOTS: Array[SoccerTeam.Slot] = [
	SoccerTeam.Slot.CENTER_FORWARD,
	SoccerTeam.Slot.TOP_DEFENDER,
	SoccerTeam.Slot.BOTTOM_DEFENDER,
	SoccerTeam.Slot.GOALKEEPER,
]
func setup(team: SoccerTeam, opponent_team: SoccerTeam, ball: Ball) -> void:
	_team = team
	_opponent_team = opponent_team
	_ball = ball

## FC Task $22：后卫盯防对应的对方前锋（修复原版 $84C7 串位 Bug）。
const DEFENDER_MARK_TARGETS: Dictionary[SoccerTeam.Slot, SoccerTeam.Slot] = {
	SoccerTeam.Slot.TOP_DEFENDER:    SoccerTeam.Slot.TOP_FORWARD,
	SoccerTeam.Slot.BOTTOM_DEFENDER: SoccerTeam.Slot.BOTTOM_FORWARD,
}
const MARK_OFFSET_X: float = 48.0 # FC $91CB 椭圆横向半径
const MARK_OFFSET_Y: float = 32.0 # FC $91EB 椭圆纵向半径

var _opponent_team: SoccerTeam
func build_command_context(player: Player, _delta: float) -> PlayerCommandContext:
	if _team == null or _ball == null:
		return PlayerCommandContext.new()

	var slot := _team.get_player_slot(player)
	var target: Vector2

	# 自由球且我是本队离球最近者（门将除外）→ 脱离阵型追球
	if player.ball_possession == Types.BallPossession.NONE and slot != SoccerTeam.Slot.GOALKEEPER and player.is_nearest_to_ball():
		target = _ball.get_logical_position()
	elif _should_use_midfield_support(slot):
		target = _get_midfield_support_target(slot)
	elif _should_use_defender_marking(slot):
		target = _get_defender_marking_target(slot)
	else:
		target = _get_formation_target(slot)

	return _move_to(player, target)

## 是否满足 FC Task $22：对方持球 + 我是两后卫之一 + 有对手队伍引用。
func _should_use_defender_marking(slot: SoccerTeam.Slot) -> bool:
	if _opponent_team == null or not DEFENDER_MARK_TARGETS.has(slot):
		return false
	return _ball.carrier != null and _ball.carrier.team_id != _team.team_id


## 计算 Task $22 目标点：卡在“对方前锋 → 己方球门”连线的 48×32 内线椭圆上。
func _get_defender_marking_target(slot: SoccerTeam.Slot) -> Vector2:
	var enemy_slot: SoccerTeam.Slot = DEFENDER_MARK_TARGETS[slot]
	var enemy := _opponent_team.get_player_by_slot(enemy_slot)
	if enemy == null:
		return _get_formation_target(slot)

	var my_goal := (
		Field.LEFT_GOAL_CENTER
		if _team.attack_direction == Types.TeamAttackDirection.RIGHT
		else Field.RIGHT_GOAL_CENTER
	)
	var enemy_pos := enemy.get_logical_position()
	var to_my_goal := (my_goal - enemy_pos).normalized()
	return Vector2(
		clampf(enemy_pos.x + to_my_goal.x * MARK_OFFSET_X, 96.0, 800.0),
		clampf(enemy_pos.y + to_my_goal.y * MARK_OFFSET_Y, 48.0, 352.0)
	)
## FC Task $0A：查固定阵型坐标 + 我方持球过中线前移 192px + 右队镜像。
func _get_formation_target(slot: int) -> Vector2:
	var base_pos: Vector2 = FORMATION_0.get(slot, Field.FIELD_CENTER)
	var target_x := base_pos.x
	var is_right_attack := _team.attack_direction == Types.TeamAttackDirection.RIGHT

	# 检查是否满足：我方持球 + 持球者已过中线（X = 448）
	if _ball.carrier != null and _ball.carrier.team_id == _team.team_id:
		var carrier_x := _ball.carrier.get_logical_position().x
		var passed_midline := (
			carrier_x >= Field.FIELD_CENTER.x if is_right_attack else carrier_x < Field.FIELD_CENTER.x
		)
		if passed_midline and slot in MIDLINE_PUSH_SLOTS:
			target_x += HALF_PUSH_OFFSET_X

	# 向左进攻的右队做球场水平镜像
	if not is_right_attack:
		target_x = float(Field.FIELD_WIDTH) - target_x

	# 安全钳制在场内，防止前锋 +192 后顶空气墙
	target_x = clampf(target_x, 96.0, 800.0)
	return Vector2(target_x, base_pos.y)


## 朝目标点输出 8 方向移动（到达 10px 内就停）。
func _move_to(player: Player, target: Vector2) -> PlayerCommandContext:
	var diff := target - player.get_logical_position()
	if diff.length() <= ARRIVE_DISTANCE:
		return PlayerCommandContext.new()

	var x := 0.0 if absf(diff.x) < 6.0 else signf(diff.x)
	var y := 0.0 if absf(diff.y) < 6.0 else signf(diff.y)
	return PlayerCommandContext.create([], Vector2(x, y).normalized())
