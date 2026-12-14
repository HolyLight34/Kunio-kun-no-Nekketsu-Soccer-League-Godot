class_name MatchReferee
extends RefCounted


## =============================================================================
## MatchReferee
##
## 比赛裁判与赛况状态机。
##
## 负责：
## - 维护当前比赛阶段（PLAYING / GOAL_SCORED / KICKOFF）。
## - 维护双方比分与进球后的停顿倒计时。
## - 根据 Field 的几何查询结果做出进球/出界裁决，并通过信号向外广播。
##
## 不负责：
## - 移动球员或足球（由 SoccerMatch 听信号后执行）。
## - 绘制 UI（由 MatchHUD 听信号后刷新）。
## =============================================================================

enum MatchPhase {
	PLAYING,
	GOAL_SCORED,
	KICKOFF,
}

## 比分变化时发出（给 HUD 刷新数字）。
signal score_changed(team1_score: int, team2_score: int)

## 进球瞬间发出（给 HUD 弹 GOAL! 横幅，给 SoccerMatch 播庆祝/停顿）。
signal goal_scored(scoring_team: Types.Team, goal_side: Field.GoalSide)

## 进球停顿结束、请求重置到中圈开球时发出。
signal kickoff_requested(kickoff_team: Types.Team)

## 出界时发出（第 4 步接界外球/角球/球门球用，先留口子）。
signal out_of_bounds_occurred(oob_type: Field.OutOfBoundsType, ball_pos: Vector3)


## 进球后停顿多少个逻辑步再重置开球（按 ~16Hz 逻辑步，32 步 ≈ 2 秒）。
const GOAL_CELEBRATION_TICKS: int = 32

var phase: MatchPhase = MatchPhase.PLAYING
var team1_score: int = 0
var team2_score: int = 0

## TEAM_1 防守哪一侧球门（以后半场换边只要改这一个字段就行）。
var team1_defend_side: Field.GoalSide = Field.GoalSide.LEFT

var _field: Field = null
var _phase_ticks: int = 0
var _next_kickoff_team: Types.Team = Types.Team.TEAM_1


func setup(field: Field, p_team1_defend_side: Field.GoalSide = Field.GoalSide.LEFT) -> void:
	_field = field
	team1_defend_side = p_team1_defend_side
	phase = MatchPhase.PLAYING
	team1_score = 0
	team2_score = 0
	_phase_ticks = 0
	score_changed.emit(team1_score, team2_score)


## 每个 FC 逻辑步在足球更新位置后调用一次。
func logic_tick(ball_pos: Vector3) -> void:
	if _field == null:
		return

	match phase:
		MatchPhase.PLAYING:
			_evaluate_playing(ball_pos)
		MatchPhase.GOAL_SCORED:
			_phase_ticks += 1
			if _phase_ticks >= GOAL_CELEBRATION_TICKS:
				phase = MatchPhase.KICKOFF
				_phase_ticks = 0
				kickoff_requested.emit(_next_kickoff_team)
		MatchPhase.KICKOFF:
			# 等 SoccerMatch 摆好站位后调用 start_play() 切回 PLAYING
			pass


## SoccerMatch 把球员和球摆回中圈后调用，恢复正常比赛。
func start_play() -> void:
	phase = MatchPhase.PLAYING
	_phase_ticks = 0


func _evaluate_playing(ball_pos: Vector3) -> void:
	# 1. 先判进球
	var goal_side := _field.check_goal(ball_pos)
	if goal_side != Field.GoalSide.NONE:
		_handle_goal(goal_side)
		return

	# 2. 没进门再判出界（目前先发信号留口子，第 4 步接具体规则）
	var oob := _field.check_ball_out_of_bounds(ball_pos)
	if oob != Field.OutOfBoundsType.NONE:
		out_of_bounds_occurred.emit(oob, ball_pos)


func _handle_goal(goal_side: Field.GoalSide) -> void:
	var scoring_team: Types.Team
	if goal_side == team1_defend_side:
		# 球进了 TEAM_1 守的门 → TEAM_2 得分，失球方 TEAM_1 开球
		team2_score += 1
		scoring_team = Types.Team.TEAM_2
		_next_kickoff_team = Types.Team.TEAM_1
	else:
		# 球进了 TEAM_2 守的门 → TEAM_1 得分，失球方 TEAM_2 开球
		team1_score += 1
		scoring_team = Types.Team.TEAM_1
		_next_kickoff_team = Types.Team.TEAM_2

	phase = MatchPhase.GOAL_SCORED
	_phase_ticks = 0
	score_changed.emit(team1_score, team2_score)
	goal_scored.emit(scoring_team, goal_side)
