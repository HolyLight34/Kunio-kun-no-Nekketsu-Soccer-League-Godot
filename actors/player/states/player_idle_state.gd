extends PlayerState

func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	play_anim(default_anim)

func exit() -> void:
	pass

func physics_step(delta: float) -> void:
	z_move.update_ground_sink(0.0, delta)
	h_move.decelerate(Types.PlayerDecelMode.MODE_4, delta)

## 【HFSM 叶状态特例】
## 只拦截 Idle 专属规则：1) 自己持球 A+B 原地挑球；2) 无按键但推了方向键 -> Walk
## 其他按键（如 A 传球、B 踢球、双击奔跑）直接 return false 冒泡给父状态 GroundControl
func handle_command(raw_ctx: Variant) -> bool:
	var ctx := raw_ctx as PlayerCommandContext
	if ctx == null:
		return false

	if (
		ctx.is_nearest_to_ball
		and ctx.ball_possession == Types.BallPossession.MYSELF
		and not player.is_stomping_ball
		and ctx.has_command(Types.PlayerCommandType.A_B)
	):
		request_state(Types.PlayerStateType.STATIONARY_FLICK)
		return true

	if ctx.commands.is_empty() and ctx.input_direction != Vector2.ZERO:
		request_state(Types.PlayerStateType.WALK)
		return true

	return false
