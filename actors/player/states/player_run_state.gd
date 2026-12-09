extends PlayerState

func enter(_data) -> void:
	h_move.set_move_velocity(
		3,
		Vector2(player.facing_direction.x, player.input_component.input_direction.y
		).sign())
	if player.input_component.input_direction.x != 0 and player.input_component.input_direction.y == 0:
		player.set_facing_direction(player.input_component.input_direction)
	step_anim.play(default_anim)

func logic_tick() -> void:
	z_move.update_ground_sink(0.125)
	h_move.set_move_velocity(
		3,
		Vector2(player.facing_direction.x, player.input_component.input_direction.y
		).sign())

func exit() -> void:
	pass

## 【HFSM 叶状态特例】
## 只拦截 Run 专属规则：1) 双击加速进 Dash（持球上下双击让位给父状态的 SpecialDribble）；2) 反方向刹车进 Brake
## 其他按键（如 A+B 跳、A 传/铲、B 踢/肘击）全部自动冒泡给父状态 GroundControl
func handle_command(raw_ctx: Variant) -> bool:
	var ctx := raw_ctx as PlayerCommandContext
	if ctx == null:
		return false

	if ctx.has_double_tap():
		if ctx.ball_possession == Types.BallPossession.MYSELF \
			and ctx.has_command(Types.PlayerCommandType.DOUBLE_TAP_VERTICAL):
			return false # 冒泡给 GroundControl 触发 SPECIAL_DRIBBLE
		request_state(Types.PlayerStateType.DASH)
		return true

	if ctx.commands.is_empty() and ctx.is_opposite_facing():
		request_state(Types.PlayerStateType.BRAKE)
		return true

	return false
