class_name SoccerMatch
extends Node


## =============================================================================
## SoccerMatch
##
## 一场足球比赛的主场景与 60Hz 主循环总控。
##
## 负责：
## - 组织比赛级对象（Player、Ball、Field、MatchReferee、MatchHUD）。
## - 在 _physics_process(delta) 中按固定阶段驱动全员行为、接触仲裁、足球物理与裁判。
## - 处理开球重置、进球后球网鼓包/破网视觉状态以及调试面板同步。
##
## 不负责：
## - Player / Ball 各自内部的状态机与物理细节。
## - 场地几何与地形查询实现（由 Field 负责）。
## - 比分与计时规则裁决（由 MatchReferee 负责）。
## =============================================================================


# ==============================================================================
# 1. 常量配置
# ==============================================================================

## 离球最近队友判定时的本人短路保护距离（原版 $40 = 64 px）。
const SELF_SHORTCUT_DISTANCE := 64

## 开球站位偏移：开球方距中圈 12 px，防守方距中圈 112 px。
const KICKOFF_TAKER_OFFSET_X: int = 12
const KICKOFF_DEFENDER_OFFSET_X: int = 112

## 球网鼓包兜球持续时长（秒，对应原版 20Hz 下 6 步 = 0.3 秒）。
const NET_BULGE_DURATION: float = 0.3


# ==============================================================================
# 2. 场景节点引用与子系统
# ==============================================================================

@onready var ball: Ball = $Ball
@onready var match_hud: MatchHUD = $CanvasLayer/MatchHUD
@onready var field: Field = $Field
@onready var p1: Player = $Player
@onready var fc_logic_debugger: Control = $CanvasLayer/FCLogicDebugger

var ball_action_calculator := BallActionCalculator.new()
var match_referee: MatchReferee = MatchReferee.new()


# ==============================================================================
# 3. 比赛运行时状态
# ==============================================================================

## 双方队伍列表与全员列表（由 _collect_teams 自动收集）。
var team_1: Array[Player] = []
var team_2: Array[Player] = []
var _players: Array[Player] = []

## 进球后球网鼓包 / 破网的临时状态。
var _net_bulge_timer: float = 0.0
var _net_bulge_hit: Field.GoalNetCollision = null
var _net_broken: bool = false


# ==============================================================================
# 4. 生命周期与初始化
# ==============================================================================

func _ready() -> void:
	# 1. 准备球场几何数据并注入射门计算器
	var field_data := field.create_ball_field_data()
	ball_action_calculator.setup(field_data)
	ball.action_calculator = ball_action_calculator

	# 2. 收集场上所有球员并绑定队友关系与球权信号
	_collect_teams()
	_setup_players()

	# 3. 连接裁判与 HUD 信号，启动首轮中圈开球
	match_referee.play_started.connect(match_hud.hide_goal_banner)
	match_referee.kickoff_requested.connect(_on_kickoff_requested)
	match_referee.time_changed.connect(match_hud.set_match_time)
	match_referee.score_changed.connect(match_hud.set_score)
	match_referee.goal_scored.connect(match_hud.show_goal_banner.unbind(2))
	match_referee.setup(field)

	# 开局先对齐一次小地图球位
	match_hud.update_ball_position(ball.get_ball_position())


## 扫描子节点中的所有 Player，分队并连接球权/踩球事件。
func _collect_teams() -> void:
	_players.clear()
	for child in get_children():
		if not child is Player:
			continue

		var current_player := child as Player
		_players.append(current_player)
		current_player.soccer_match = self
		ball.possession_changed.connect(
			current_player._on_ball_possession_changed
		)
		ball.stomp_changed.connect(
			current_player._on_ball_stomp_changed
		)

		if current_player.team_id == Types.Team.TEAM_1:
			team_1.append(current_player)
		else:
			team_2.append(current_player)


## 为每名球员注入同队队友列表（供传球目标搜索使用）。
func _setup_players() -> void:
	for current_player: Player in team_1:
		current_player.pass_target_detector.teammates = team_1

	for current_player: Player in team_2:
		current_player.pass_target_detector.teammates = team_2


# ==============================================================================
# 5. 60Hz 比赛主循环
# ==============================================================================

func _physics_process(delta: float) -> void:
	if match_referee.phase != MatchReferee.MatchPhase.KICKOFF:
		# Phase 1：全员行为状态机与 60Hz 物理推进
		for current_player in _players:
			var prev_pos := current_player.player_horizontal_movement.get_horizontal_position()
			var prev_ground := field.get_ground_type_at(current_player.get_logical_position())
			current_player.physics_step(delta, prev_ground)
			_try_pull_back_from_swamp_edge(current_player, prev_pos, prev_ground)
			# 限制角色在球场梯形活动范围内
			var clamped_pos := field.clamp_player_position(current_player.get_logical_position())
			current_player.player_horizontal_movement.set_horizontal_position(clamped_pos)

		# Phase 2：全员角色间接触采样（只收集意图，不直接改状态，保证顺序公平）
		var all_intents: Array[ContactIntent] = []
		for current_player in _players:
			current_player.collect_contact_intents(all_intents)

		# Phase 3：洗牌公平仲裁并统一结算攻击/碰撞
		if all_intents.size() > 1:
			all_intents.shuffle()
		for intent: ContactIntent in all_intents:
			intent.attacker.player_contact_handler.apply_contact(
				intent.target,
				intent.action
			)

		# Phase 4：同步角色画面，随后推进足球 60Hz 物理与球-人接触
		for current_player in _players:
			current_player.sync_visuals()

		var ball_ground_type := field.get_ground_type_at(ball.get_logical_position())
		ball.physics_step(delta, ball_ground_type)

	# 比赛中自由球到达门线时，优先判门柱 / 横梁反弹
	if match_referee.phase == MatchReferee.MatchPhase.PLAYING and ball.carrier == null:
		var frame_hit := field.check_goal_frame_hit(ball.get_ball_position())
		if frame_hit != Field.GoalFrameHitType.NONE:
			var clamped := field.clamp_ball_inside_goal_line(ball.get_ball_position())
			ball.apply_goal_frame_bounce(clamped)

	# 推进裁判计时与进球/出界判定
	match_referee.physics_step(delta, ball.get_ball_position())

	# 进球后球网鼓包倒计时：归 0 时解锁球并弹回
	if _net_bulge_timer > 0.0:
		_net_bulge_timer -= delta
		if _net_bulge_timer <= 0.0:
			_net_bulge_timer = 0.0
			ball.movement_locked = false
			field.set_goal_net_frame_by_x(_net_bulge_hit.clamped_pos.x, 0)
			ball.apply_surface_bounce(
				_net_bulge_hit.clamped_pos,
				_net_bulge_hit.hit_x,
				_net_bulge_hit.hit_y,
				_net_bulge_hit.hit_z
			)
			_net_bulge_hit = null
	# 进球庆祝期间且未破网：检测球撞击后网 / 侧网 / 顶网
	elif match_referee.phase == MatchReferee.MatchPhase.GOAL_SCORED and not _net_broken:
		var net_hit := field.check_goal_net_collision(ball.get_ball_position())
		if net_hit.has_hit():
			match ball.get_net_impact_type():
				Ball.NetImpactType.BREAK_NET:
					_net_broken = true
					field.set_goal_net_frame_by_x(net_hit.clamped_pos.x, 2)
				Ball.NetImpactType.BULGE:
					if net_hit.hit_x:
						_net_bulge_timer = NET_BULGE_DURATION
						_net_bulge_hit = net_hit
						ball.movement_locked = true
						ball.set_ball_position(net_hit.clamped_pos)
						field.set_goal_net_frame_by_x(net_hit.clamped_pos.x, 1)
					else:
						ball.apply_surface_bounce(net_hit.clamped_pos, false, net_hit.hit_y, net_hit.hit_z)
				Ball.NetImpactType.BOUNCE:
					ball.apply_surface_bounce(net_hit.clamped_pos, net_hit.hit_x, net_hit.hit_y, net_hit.hit_z)

	# 刷新调试面板中的实时 XYZ 坐标与速度
	fc_logic_debugger.set_physics_data(
		p1.get_player_position(),
		p1.get_player_velocity(),
		ball.get_ball_position(),
		ball.get_ball_velocity()
	)


# ==============================================================================
# 6. 全局比赛输入与裁判回调
# ==============================================================================

## 开球重置回调：将球与双方球员归位至中圈并显示开球提示。
func _on_kickoff_requested(kickoff_team: Types.Team) -> void:
	var center := Field.FIELD_CENTER
	var team_1_offset: int = KICKOFF_TAKER_OFFSET_X if kickoff_team == Types.Team.TEAM_1 else KICKOFF_DEFENDER_OFFSET_X
	var team_2_offset: int = KICKOFF_TAKER_OFFSET_X if kickoff_team == Types.Team.TEAM_2 else KICKOFF_DEFENDER_OFFSET_X
	var p1_pos := center + Vector2(-team_1_offset, 0.0) # TEAM_1 站左边，朝右
	var p2_pos := center + Vector2(team_2_offset, 0.0)  # TEAM_2 站右边，朝左

	ball.reset_to_position(center)
	if not team_1.is_empty():
		team_1[0].reset_to_position(p1_pos, Vector2.RIGHT)
	if not team_2.is_empty():
		team_2[0].reset_to_position(p2_pos, Vector2.LEFT)
	match_hud.update_ball_position(ball.get_ball_position())
	match_hud.show_kickoff_banner()


## 处理开球按键确认与 Select 键切换 HUD 显示模式。
func _unhandled_input(event: InputEvent) -> void:
	if match_referee.phase == MatchReferee.MatchPhase.KICKOFF:
		var is_team1 := match_referee.kickoff_team == Types.Team.TEAM_1
		var pressed_kickoff := (
			(is_team1 and (event.is_action_pressed(&"p1_button_a") or event.is_action_pressed(&"p1_button_b")))
			or (not is_team1 and (event.is_action_pressed(&"p2_button_a") or event.is_action_pressed(&"p2_button_b")))
		)
		if pressed_kickoff:
			match_referee.start_play()
		return
	if event.is_action_pressed(&"p1_button_select") or event.is_action_pressed(&"p2_button_select"):
		match_hud.toggle_display_mode()


# ==============================================================================
# 7. 辅助查询与地形限制
# ==============================================================================

## 角色已陷入泥地时，禁止直接走出泥地边缘（拉回原位，必须先上浮脱困）。
func _try_pull_back_from_swamp_edge(
	current_player: Player,
	prev_pos: Vector2,
	prev_ground: Types.GroundType
) -> void:
	if prev_ground != Types.GroundType.SWAMP or not current_player.player_z_movement.is_sunk():
		return
	var new_ground := field.get_ground_type_at(current_player.get_logical_position())
	if new_ground != Types.GroundType.SWAMP:
		current_player.pull_back_from_swamp_edge(prev_pos)
		current_player.sync_visuals()


## 查询指定队伍里离球最近的角色（带当前控制玩家本人 < 64 短路保护）。
func get_nearest_player_to_ball(current_player: Player) -> Player:
	if current_player == null or ball == null:
		return null

	var target_pos: Vector2i
	if ball.carrier != null:
		if ball.carrier.team_id == current_player.team_id:
			return ball.carrier
		target_pos = ball.carrier.get_logical_position()
	else:
		target_pos = ball.get_logical_position()

	# 原版 < 64 ($40) 玩家本人短路保护
	if calc_distance_score(current_player.get_logical_position(), target_pos) < SELF_SHORTCUT_DISTANCE:
		return current_player

	var team_players: Array[Player] = team_1 if current_player.team_id == Types.Team.TEAM_1 else team_2
	var nearest_player: Player = null
	var min_score: int = 256

	for player in team_players:
		var score := calc_distance_score(player.get_logical_position(), target_pos)
		if score < min_score:
			min_score = score
			nearest_player = player

	return nearest_player


## 计算 FC 风格近似距离评分（0..255，越小越近）。
static func calc_distance_score(a_pos: Vector2i, b_pos: Vector2i) -> int:
	var dx: int = absi(b_pos.x - a_pos.x)
	var dy: int = absi(b_pos.y - a_pos.y)
	if dx > 255 or dy > 255:
		return 255
	var major: int = maxi(dx, dy)
	var minor: int = mini(dx, dy)
	var shift: int = ((major - minor) >> 5) + 1
	return mini(major + (major >> shift), 255)
