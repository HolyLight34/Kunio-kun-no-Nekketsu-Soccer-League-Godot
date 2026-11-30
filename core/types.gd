class_name Types
extends RefCounted

enum PlayerStateType {
	IDLE,
	WALK,
	RUN,
	BRAKE,
	JUMP,
	HURT,
	LAND,
	KICK,
	ELBOW_STRIKE,
	PASS,
	TACKLE,
	STATIONARY_FLICK,
	CHEST_TRAP,
	MOVING_FLICK,
	BICYCLE_KICK,
	REBOUND,
	KNOCKBACK,
	JUGGLE,
	AIR_KICK,
	DIVING_HEADER,
	CRAWL,
	CRAWL_HORIZONTAL,
	CRAWL_ROLL,
	SPECIAL_DRIBBLE,
	BURST_ATTACK,
	ORDER,
	DASH,
	DOWNED,
} 
enum BallContactAction {
	KICK,
	PASS,
	SLIDE_TACKLE,
}

enum PlayerContactAction {
	NORMAL_ATTACK,
	SPECIAL_ATTACK,
	TEAM_UP,
	SLIDE_TACKLE,
}
## 队伍进攻方向。
enum TeamAttackDirection {
	LEFT,
	RIGHT,
}
enum ShotMode {
	NORMAL,    ## FC $80
	DOWNWARD,  ## FC $81
	UPWARD,    ## FC $82
}
enum Team {
	TEAM_1,
	TEAM_2,
}
# Types.gd
enum InputButtonType {
	UP,
	DOWN,
	LEFT,
	RIGHT,
	A,
	B,
	START,
	SELECT,
}

enum PlayerCommandType {
	NONE,
	A,
	B,
	A_B,
	DOUBLE_TAP_HORIZONTAL,
	DOUBLE_TAP_VERTICAL,
}
## 球权
enum BallPossession {
	NONE,       # 当前无人持球
	MYSELF,     # 自己持球
	TEAMMATE,   # 队友持球
	OPPONENT,   # 对手持球
}
## 角色减速模式
enum PlayerDecelMode {
	MODE_1, # 0.625  / 0.25   / 0.75  / 0.75 （滑铲、肘击等）
	MODE_2, # 1.0    / 0.25   / 1.0   / 1.0  （反向刹车）
	MODE_3, # 1.0    / 1.0    / 3.0   / 3.0  （落地、踢球、传球、胸停、挑球、指令等）
	MODE_4, # 0.75   / 0.5    / 3.0   / 3.0  （站立 Idle 惯性停步）
}
## 地面类型
enum GroundType {
	NORMAL,
	PUDDLE,
	SWAMP,
	SAND
}
