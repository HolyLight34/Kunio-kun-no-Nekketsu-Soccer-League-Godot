class_name SoccerTeam
extends Node2D


## =============================================================================
## SoccerTeam
##
## 球队管家节点（作为 Team1 / Team2 挂在 SoccerMatch 下）。
##
## 负责：
## - 收集并初始化本队所有 Player 子节点（统一注入 team_id、进攻方向、队友列表、球权信号）。
## - 每帧驱动本队全员的 60Hz 物理、泥地边缘拉回、梯形边界钳制与视觉同步。
## - 管理开球阵型归位、以及查找本队离球最近的队员。
## =============================================================================


# ==============================================================================
# 1. 导出配置与常量
# ==============================================================================

@export var team_id: Types.Team = Types.Team.TEAM_1
@export var attack_direction: Types.TeamAttackDirection = Types.TeamAttackDirection.RIGHT

## 离球最近判定时的本人短路保护距离（原版 $40 = 64 px）。
const SELF_SHORTCUT_DISTANCE: float = 64.0

## 开球站位偏移（FC Bank $01 $BE32 / $BE16 原版数据，相对中圈中心 (448, 192)，向右进攻基准）。
const KICKOFF_TAKER_OFFSETS: Array[Vector2] = [
	Vector2(-12.0, 0.0),    # 0: 中锋（开球者）
	Vector2(-12.0, -40.0),  # 1: 上前锋
	Vector2(-12.0, 40.0),   # 2: 下前锋
	Vector2(-208.0, -64.0), # 3: 上后卫
	Vector2(-208.0, 64.0),  # 4: 下后卫
	Vector2(-352.0, 0.0),   # 5: 守门员
]
const KICKOFF_DEFENDER_OFFSETS: Array[Vector2] = [
	Vector2(-112.0, 0.0),   # 0: 中锋
	Vector2(-48.0, -64.0),  # 1: 上前锋
	Vector2(-48.0, 64.0),   # 2: 下前锋
	Vector2(-256.0, -64.0), # 3: 上后卫
	Vector2(-256.0, 64.0),  # 4: 下后卫
	Vector2(-352.0, 0.0),   # 5: 守门员
]

## 6 人制球队槽位（与 FC 原版槽位 0..5 一一对应）。
enum Slot {
	CENTER_FORWARD = 0,  ## 0: 中锋（开球者）
	TOP_FORWARD = 1,     ## 1: 上前锋
	BOTTOM_FORWARD = 2,  ## 2: 下前锋
	TOP_DEFENDER = 3,    ## 3: 上后卫
	BOTTOM_DEFENDER = 4, ## 4: 下后卫
	GOALKEEPER = 5,      ## 5: 守门员
}
# ==============================================================================
# 2. 运行状态
# ==============================================================================

var players: Array[Player] = []
var _ball: Ball = null

var _controllers: Dictionary[Player, PlayerController] = {}
var _ai_controller := AIPlayerController.new()
# ==============================================================================
# 3. 初始化
# ==============================================================================
var opponent_team: SoccerTeam = null
## 由 SoccerMatch._ready() 调用：收集子球员并统一注入队伍属性与球权信号。
func initialize(ball: Ball, opponent: SoccerTeam = null) -> void:
	_ball = ball
	opponent_team = opponent
	players.clear()
	_controllers.clear()

	if not ball.possession_changed.is_connected(_on_ball_possession_changed):
		ball.possession_changed.connect(_on_ball_possession_changed)
	if not ball.stomp_changed.is_connected(_on_ball_stomp_changed):
		ball.stomp_changed.connect(_on_ball_stomp_changed)

	var human_controllers: Array[HumanPlayerController] = []
	for child in get_children():
		if child is Player:
			var p := child as Player
			players.append(p)
			p.team_id = team_id
			p.team_attack_direction = attack_direction
			p.team = self
		elif child is HumanPlayerController:
			human_controllers.append(child as HumanPlayerController)

	for ctrl in human_controllers:
		if ctrl.default_slot >= 0 and ctrl.default_slot < players.size():
			_controllers[players[ctrl.default_slot]] = ctrl
	_ai_controller.setup(self, opponent_team, ball)

## 按槽位取出本队对应球员（越界返回 null）。
func get_player_by_slot(slot: Slot) -> Player:
	var idx := int(slot)
	if idx < 0 or idx >= players.size():
		return null
	return players[idx]
func get_player_slot(p: Player) -> Slot:
	return players.find(p) as Slot
## 查询指定球员当前的球权关系（NONE / MYSELF / TEAMMATE / OPPONENT）。
func get_ball_possession_for(p: Player) -> Types.BallPossession:
	if _ball == null or _ball.carrier == null:
		return Types.BallPossession.NONE
	if _ball.carrier == p:
		return Types.BallPossession.MYSELF
	if _ball.carrier.team_id == team_id:
		return Types.BallPossession.TEAMMATE
	return Types.BallPossession.OPPONENT


## 球权变化时，只通知球员更新自己的 carried_ball 引用。
func _on_ball_possession_changed(source_ball: Ball, new_carrier: Player) -> void:
	for p in players:
		p.set_carried_ball(source_ball if new_carrier == p else null)
## 队伍统一接收踩球变化，再下发给全队球员。
func _on_ball_stomp_changed(new_stomper: Player) -> void:
	for p in players:
		p._on_ball_stomp_changed(new_stomper)


# ==============================================================================
# 4. 每帧驱动（由 SoccerMatch 按 Phase 依次调用）
# ==============================================================================
static var _empty_ctx := PlayerCommandContext.new()
var _kickoff_aim_dir: Vector2 = Vector2.ZERO


## 推进本队 60Hz 物理；开球阶段由外部传 is_kickoff_wait / is_kickoff_taker 控制输入白名单。
func physics_step(
	delta: float,
	field: Field,
	is_kickoff_wait: bool = false,
	is_kickoff_taker: bool = false
) -> void:
	for i in players.size():
		var p := players[i]
		var ctrl: PlayerController = _controllers.get(p, _ai_controller)
		var cmd_ctx: PlayerCommandContext

		if is_kickoff_wait:
			if is_kickoff_taker and i == 0:
				cmd_ctx = _get_kickoff_command_context(p, ctrl)
			else:
				cmd_ctx = _empty_ctx
		else:
			cmd_ctx = ctrl.build_command_context(p, delta)

		var prev_pos := p.get_logical_position()
		var prev_ground := field.get_ground_type_at(prev_pos)

		p.physics_step(delta, prev_ground, cmd_ctx)
		_try_pull_back_from_swamp_edge(p, prev_pos, prev_ground, field)

		var clamped_pos := field.clamp_player_position(p.get_logical_position())
		p.player_horizontal_movement.set_horizontal_position(clamped_pos)


func _get_kickoff_command_context(
	taker: Player,
	ctrl: PlayerController
) -> PlayerCommandContext:
	if _kickoff_aim_dir != Vector2.ZERO:
		return PlayerCommandContext.create([], _kickoff_aim_dir)

	var ctx := ctrl.build_kickoff_command_context(taker)
	if not ctx.commands.is_empty():
		_kickoff_aim_dir = ctx.input_direction
	return ctx

## 结算本队全员的攻击接触。
func resolve_contacts() -> void:
	for p in players:
		p.resolve_contacts()


## Phase 4：同步本队全员视觉位置。
func sync_visuals() -> void:
	for p in players:
		p.sync_visuals()


# ==============================================================================
# 5. 比赛事件与队内查询
# ==============================================================================

## 开球全队按阵型归位（is_taker = true 表示本队发球）。
func reset_for_kickoff(is_kickoff_taker: bool) -> void:
	var offsets := KICKOFF_TAKER_OFFSETS if is_kickoff_taker else KICKOFF_DEFENDER_OFFSETS
	var dir_sign := 1.0 if attack_direction == Types.TeamAttackDirection.RIGHT else -1.0
	var facing := Vector2(dir_sign, 0.0)
	_kickoff_aim_dir = Vector2.ZERO
	if is_kickoff_taker and not players.is_empty() and _ball != null:
		_ball.receive_ground_pickup(players[0])
	for i in players.size():
		var offset := offsets[mini(i, offsets.size() - 1)]
		var target_pos := Field.FIELD_CENTER + Vector2(offset.x * dir_sign, offset.y)
		players[i].reset_to_position(target_pos, facing)


## 查找本队离球（或持球对手）最近的队员，带持球优先与 64px 本人短路保护。
func get_nearest_player_to_ball(requester: Player) -> Player:
	if _ball == null:
		return null
	if _ball.carrier != null and _ball.carrier.team_id == team_id:
		return _ball.carrier

	var target_pos := _ball.carrier.get_logical_position() if _ball.carrier != null else _ball.get_logical_position()
	if requester != null and requester.get_logical_position().distance_to(target_pos) < SELF_SHORTCUT_DISTANCE:
		return requester

	var nearest: Player = null
	var min_dist_sq: float = INF
	for p in players:
		var dist_sq := p.get_logical_position().distance_squared_to(target_pos)
		if dist_sq < min_dist_sq:
			min_dist_sq = dist_sq
			nearest = p
	return nearest


# ==============================================================================
# 6. 内部辅助
# ==============================================================================

## 角色已陷入泥地时，禁止直接走出泥地边缘（必须先上浮脱困）。
func _try_pull_back_from_swamp_edge(
	current_player: Player,
	prev_pos: Vector2,
	prev_ground: Types.GroundType,
	field: Field
) -> void:
	if prev_ground != Types.GroundType.SWAMP or not current_player.player_z_movement.is_sunk():
		return
	var new_ground := field.get_ground_type_at(current_player.get_logical_position())
	if new_ground != Types.GroundType.SWAMP:
		current_player.pull_back_from_swamp_edge(prev_pos)
		current_player.sync_visuals()
