extends PlayerState

func enter(_data) -> void:
	z_move.set_gravity(0.5)
	h_move.clear_y_velocity()
	step_anim.play(default_anim)

func logic_tick() -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_3)
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.IDLE)
		return

func exit() -> void:
	pass

## 【HFSM 叶状态特例】
## 只拦截 Land 专属派生招：对手持球时落地按 B -> 冲撞攻击（BURST_ATTACK）
## 其他按键自动冒泡给父状态 GroundControl
func handle_command(raw_ctx: Variant) -> bool:
	var ctx := raw_ctx as PlayerCommandContext
	if ctx == null:
		return false

	if ctx.is_nearest_to_ball \
		and ctx.ball_possession == Types.BallPossession.OPPONENT \
		and ctx.has_command(Types.PlayerCommandType.B):
		request_state(Types.PlayerStateType.BURST_ATTACK)
		return true

	return false
