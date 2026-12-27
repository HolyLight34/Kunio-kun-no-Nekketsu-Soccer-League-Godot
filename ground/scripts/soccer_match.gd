class_name SoccerMatch
extends Node


## =============================================================================
## SoccerMatch
##
## 一场足球比赛的主场景与 60Hz 主循环总控。
##
## 负责：
## - 组织比赛级对象（Team1、Team2、Ball、Field、MatchReferee、MatchHUD）。
## - 在 _physics_process(delta) 中驱动两队、足球、门框/球网碰撞与裁判。
## - 处理开球重置、进球后球网鼓包/破网状态以及调试面板同步。
## =============================================================================


# ==============================================================================
# 1. 常量配置
# ==============================================================================

## 球网鼓包兜球持续时长（秒，对应原版 20Hz 下 6 步 = 0.3 秒）。
const NET_BULGE_DURATION: float = 0.3


# ==============================================================================
# 2. 场景节点引用与子系统
# ==============================================================================

@onready var ball: Ball = $Ball
@onready var match_hud: MatchHUD = $CanvasLayer/MatchHUD
@onready var field: Field = $Field
@onready var fc_logic_debugger: Control = $CanvasLayer/FCLogicDebugger
@onready var team_1: SoccerTeam = $Team1
@onready var team_2: SoccerTeam = $Team2

var ball_action_calculator := BallActionCalculator.new()
var match_referee: MatchReferee = MatchReferee.new()


# ==============================================================================
# 3. 比赛运行时状态
# ==============================================================================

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

	# 2. 初始化两支队伍（各队自行收集球员并注入属性/信号）
	team_1.initialize(ball)
	team_2.initialize(ball)

	# 3. 连接裁判与 HUD 信号，启动首轮中圈开球
	match_referee.play_started.connect(match_hud.hide_goal_banner)
	match_referee.kickoff_requested.connect(_on_kickoff_requested)
	match_referee.time_changed.connect(match_hud.set_match_time)
	match_referee.score_changed.connect(match_hud.set_score)
	match_referee.goal_scored.connect(match_hud.show_goal_banner.unbind(2))
	match_referee.setup(field)

	# 开局先对齐一次小地图球位
	match_hud.update_ball_position(ball.get_ball_position())


# ==============================================================================
# 5. 60Hz 比赛主循环
# ==============================================================================

func _physics_process(delta: float) -> void:
	if match_referee.phase != MatchReferee.MatchPhase.KICKOFF:
		# Phase 1：两队各自推进 60Hz 物理、泥地拉回与梯形边界钳制
		team_1.physics_step(delta, field)
		team_2.physics_step(delta, field)

		# Phase 2：随机抽一队先手，依次结算两队攻击接触
		var teams: Array[SoccerTeam] = [team_1, team_2]
		teams.shuffle()
		for team in teams:
			team.resolve_contacts()

		# Phase 3：同步两队视觉位置，随后推进足球 60Hz 物理与球-人接触
		team_1.sync_visuals()
		team_2.sync_visuals()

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

	# 刷新调试面板中的实时 XYZ 坐标与速度（默认监视 Team1 首位球员）
	if not team_1.players.is_empty():
		var debug_player := team_1.players[0]
		fc_logic_debugger.set_physics_data(
			debug_player.get_player_position(),
			debug_player.get_player_velocity(),
			ball.get_ball_position(),
			ball.get_ball_velocity()
		)


# ==============================================================================
# 6. 全局比赛输入与裁判回调
# ==============================================================================

## 开球重置回调：重置球网、球与两队全员站位，并显示开球提示。
func _on_kickoff_requested(kickoff_team: Types.Team) -> void:
	_net_bulge_timer = 0.0
	_net_bulge_hit = null
	_net_broken = false
	ball.movement_locked = false
	field.reset_goal_nets()

	ball.reset_to_position(Field.FIELD_CENTER)
	team_1.reset_for_kickoff(kickoff_team == Types.Team.TEAM_1)
	team_2.reset_for_kickoff(kickoff_team == Types.Team.TEAM_2)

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
