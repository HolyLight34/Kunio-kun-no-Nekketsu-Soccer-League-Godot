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
signal play_started
## 进球瞬间发出（给 HUD 弹 GOAL! 横幅，给 SoccerMatch 播庆祝/停顿）。
signal goal_scored(scoring_team: Types.Team, goal_side: Field.GoalSide)

## 进球停顿结束、请求重置到中圈开球时发出。
signal kickoff_requested(kickoff_team: Types.Team)

## 出界时发出（第 4 步接界外球/角球/球门球用，先留口子）。
signal out_of_bounds_occurred(oob_type: Field.OutOfBoundsType, ball_pos: Vector3)
## 剩余比赛秒数变化时发出（每秒最多发 1 次，给 HUD 刷新时间）。
signal time_changed(remaining_seconds: int)

## 每半场默认时长（秒）：FC 原版为 3 分钟 = 180 秒。
const HALF_DURATION_SECONDS: int = 180

## 进球后停顿几秒再重置开球（对应原版 80 步 @ 20Hz = 4.0 秒）。
const GOAL_CELEBRATION_SECONDS: float = 4.0

var remaining_seconds: int = HALF_DURATION_SECONDS
var _second_accumulator: float = 0.0
var phase: MatchPhase = MatchPhase.KICKOFF
var team1_score: int = 0
var team2_score: int = 0

var team1_defend_side: Field.GoalSide = Field.GoalSide.LEFT

var _field: Field = null
var _phase_elapsed: float = 0.0
var kickoff_team: Types.Team = Types.Team.TEAM_1


func setup(field: Field, p_team1_defend_side: Field.GoalSide = Field.GoalSide.LEFT) -> void:
	_field = field
	team1_defend_side = p_team1_defend_side
	team1_score = 0
	team2_score = 0
	_phase_elapsed = 0.0
	score_changed.emit(team1_score, team2_score)
	remaining_seconds = HALF_DURATION_SECONDS
	_second_accumulator = 0.0
	time_changed.emit(remaining_seconds)
	phase = MatchPhase.KICKOFF
	kickoff_requested.emit(kickoff_team)


## 60Hz 固定物理帧调用：推进比赛时钟与赛况状态机。
func physics_step(delta: float, ball_pos: Vector3) -> void:
	if _field == null:
		return

	match phase:
		MatchPhase.PLAYING:
			# 只在正常比赛时走表（进球庆祝和开球不扣比赛时间），且不小于 0
			if remaining_seconds > 0:
				_second_accumulator += delta
				if _second_accumulator >= 1.0:
					_second_accumulator -= 1.0
					remaining_seconds -= 1
					time_changed.emit(remaining_seconds)
			_evaluate_playing(ball_pos)

		MatchPhase.GOAL_SCORED:
			_phase_elapsed += delta
			if _phase_elapsed >= GOAL_CELEBRATION_SECONDS:
				phase = MatchPhase.KICKOFF
				_phase_elapsed = 0.0
				kickoff_requested.emit(kickoff_team)

		MatchPhase.KICKOFF:
			pass


func start_play() -> void:
	phase = MatchPhase.PLAYING
	_phase_elapsed = 0.0
	play_started.emit()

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
		kickoff_team = Types.Team.TEAM_1
	else:
		# 球进了 TEAM_2 守的门 → TEAM_1 得分，失球方 TEAM_2 开球
		team1_score += 1
		scoring_team = Types.Team.TEAM_1
		kickoff_team = Types.Team.TEAM_2

	phase = MatchPhase.GOAL_SCORED
	_phase_elapsed = 0.0
	score_changed.emit(team1_score, team2_score)
	goal_scored.emit(scoring_team, goal_side)
