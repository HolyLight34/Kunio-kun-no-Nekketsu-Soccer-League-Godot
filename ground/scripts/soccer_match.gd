class_name SoccerMatch
extends Node


## SoccerMatch
##
## 一场足球比赛的主场景。
##
## 负责：
## - 组织比赛级对象。
## - 驱动 Player / Ball 的 FC 逻辑步。
## - 从 Field 获取场地信息，并提供给需要这些信息的实体。
## - 初始化球队相关依赖。
##
## 不负责：
## - Player 自身的行为规则。
## - Ball 自身的行为规则。
## - 判断特殊地形的具体范围。
## - 决定实体如何响应地形。


@onready var ball: Ball = $Ball
@onready var match_hud: MatchHUD = $CanvasLayer/MatchHUD

@onready var fc_logic_clock: FCLogicClock = $FCLogicClock
@onready var field: Field = $Field
var ball_action_calculator := BallActionCalculator.new()
var match_referee: MatchReferee = MatchReferee.new()
var team_1: Array[Player] = []
var team_2: Array[Player] = []
@onready var p1: Player = $Player
@onready var fc_logic_debugger: Control = $CanvasLayer/FCLogicDebugger
const SELF_SHORTCUT_DISTANCE := 64 # 原版 $40 短路保护阈值
## 查询指定队伍里离球最近的角色（带当前控制玩家本人 < 64 短路保护）。
func get_nearest_player_to_ball(current_player: Player) -> Player:
	if current_player == null or ball == null:
		return null

	var target_pos: Vector2i
	if ball.carrier != null:
		if ball.carrier.team_id == current_player.team_id:
			return ball.carrier
		target_pos = ball.carrier.get_horizontal_position_integer()
	else:
		target_pos = ball.get_horizontal_position_integer()

	# 原版 < 64 ($40) 玩家本人短路保护
	if calc_distance_score(current_player.get_horizontal_position_integer(), target_pos) < SELF_SHORTCUT_DISTANCE:
		return current_player

	var team_players: Array[Player] = team_1 if current_player.team_id == Types.Team.TEAM_1 else team_2
	var nearest_player: Player = null
	var min_score: int = 256

	for player in team_players:
		var score := calc_distance_score(player.get_horizontal_position_integer(), target_pos)
		if score < min_score:
			min_score = score
			nearest_player = player

	return nearest_player

static func calc_distance_score(a_pos: Vector2i, b_pos: Vector2i) -> int:
	var dx: int = absi(b_pos.x - a_pos.x)
	var dy: int = absi(b_pos.y - a_pos.y)
	if dx > 255 or dy > 255:
		return 255
	var major: int = maxi(dx, dy)
	var minor: int = mini(dx, dy)
	var shift: int = ((major - minor) >> 5) + 1
	return mini(major + (major >> shift), 255)
func _ready() -> void:
	fc_logic_clock.logic_tick.connect(_on_logic_tick)
	var field_data := field.create_ball_field_data()
	ball_action_calculator.setup(field_data)
	ball.action_calculator = ball_action_calculator
	_collect_teams()
	_setup_players()
	match_referee.play_started.connect(match_hud.hide_goal_banner)
	match_referee.kickoff_requested.connect(_on_kickoff_requested)
	match_referee.time_changed.connect(match_hud.set_match_time)
	match_referee.score_changed.connect(match_hud.set_score) 
	match_referee.goal_scored.connect(match_hud.show_goal_banner.unbind(2))
	match_referee.setup(field)
	
	match_hud.update_ball_position(ball.get_ball_position()) # 开局先对齐一次小地图球位
const KICKOFF_TAKER_OFFSET_X:int = 12 
const KICKOFF_DEFENDER_OFFSET_X:int = 112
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
#func _physics_process(_delta: float) -> void:
#	fc_logic_debugger.set_physics_data(
#		p1.get_player_position(),
#		p1.get_player_velocity(),
#		ball.get_ball_position(),
#		ball.get_ball_velocity()
#	)
#	pass
var _players: Array[Player] = []

func _try_pull_back_from_swamp_edge(
	current_player: Player,
	prev_pos: Vector2,
	prev_ground: Types.GroundType
) -> void:
	if prev_ground != Types.GroundType.SWAMP or not current_player.player_z_movement.is_sunk():
		return
	var new_ground := field.get_ground_type_at(current_player.get_horizontal_position_integer())
	if new_ground != Types.GroundType.SWAMP:
		current_player.pull_back_from_swamp_edge(prev_pos)
		current_player.sync_visuals()
const NET_BULGE_DURATION: float = 0.3 # 20Hz 下 6 步 = 0.3 秒
func _physics_process(delta: float) -> void:
	if match_referee.phase != MatchReferee.MatchPhase.KICKOFF:
		for current_player in _players:
			var p_ground := field.get_ground_type_at(current_player.get_horizontal_position_integer())
			current_player.physics_step(delta, p_ground)

		var ball_ground_type := field.get_ground_type_at(ball.get_horizontal_position_integer())
		ball.physics_step(delta, ball_ground_type)
	if match_referee.phase == MatchReferee.MatchPhase.PLAYING and ball.carrier == null:
		var frame_hit := field.check_goal_frame_hit(ball.get_ball_position())
		if frame_hit != Field.GoalFrameHitType.NONE:
			var clamped := field.clamp_ball_inside_goal_line(ball.get_ball_position())
			ball.apply_goal_frame_bounce(clamped)

	match_referee.physics_step(delta, ball.get_ball_position())
	# 2. 鼓包倒计时中：归 0 时解锁并弹回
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
	# 3. 未破网且未在鼓包中：检测撞网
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
	fc_logic_debugger.set_physics_data(
		p1.get_player_position(),
		p1.get_player_velocity(),
		ball.get_ball_position(),
		ball.get_ball_velocity()
	)
var _net_bulge_timer: float = 0.0
var _net_bulge_hit: Field.GoalNetCollision = null
var _net_broken: bool = false
func _on_logic_tick() -> void:
	if match_referee.phase == MatchReferee.MatchPhase.KICKOFF:
		return
	# Phase 1：全员行为与移动推进
	for current_player in _players:
		var prev_pos := current_player.player_horizontal_movement.get_horizontal_position()
		var prev_ground := field.get_ground_type_at(
			current_player.get_horizontal_position_integer()
		)

		current_player.tick_simulation(prev_ground)

		_try_pull_back_from_swamp_edge(current_player, prev_pos, prev_ground)

	# Phase 2：全员接触采样（只收集意图，不改状态）
	var all_intents: Array[ContactIntent] = []
	for current_player in _players:
		current_player.collect_contact_intents(all_intents)

	# Phase 3：洗牌公平仲裁并统一结算
	if all_intents.size() > 1:
		all_intents.shuffle()
	for intent: ContactIntent in all_intents:
		intent.attacker.player_contact_handler.apply_contact(
			intent.target,
			intent.action
		)

	# Phase 4：全员视觉同步 + 足球推进
	for current_player in _players:
		current_player.sync_visuals()

	var ball_ground_type := field.get_ground_type_at(
		ball.get_horizontal_position_integer()
	)
	ball.logic_tick(ball_ground_type)
		# 比赛中自由球到达门线时，先判撞门柱 / 横梁（撞框则弹回场内，不判进球/出界）
	
			
			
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
func _collect_teams() -> void:
	_players.clear()
	for child in get_children():
		if not child is Player:
			continue

		var current_player := child as Player
		_players.append(current_player)
		current_player.soccer_match = self
		current_player.fc_logic_clock = fc_logic_clock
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


func _setup_players() -> void:
	for current_player: Player in team_1:
		current_player.pass_target_detector.teammates = team_1

	for current_player: Player in team_2:
		current_player.pass_target_detector.teammates = team_2
