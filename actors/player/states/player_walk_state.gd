extends PlayerState

func enter(_data) -> void:
	play_anim(default_anim)

func exit() -> void:
	pass

func physics_step(delta: float) -> void:
	z_move.update_ground_sink(5, delta)
	player.player_horizontal_movement.set_move_velocity(47.5, cmd_ctx.input_direction)

## 【HFSM 叶状态特例】
## 只拦截 Walk 专属规则：1) 自己持球 A+B 走动挑球；2) 无球 B 鱼跃冲顶；3) 松开方向键 -> Idle
## 其他按键自动冒泡给父状态 GroundControl
func handle_command(raw_ctx: Variant) -> bool:
	var ctx := raw_ctx as PlayerCommandContext
	if ctx == null:
		return false

	if ctx.is_nearest_to_ball:
		if (ctx.ball_possession == Types.BallPossession.MYSELF 
			and ctx.has_command(Types.PlayerCommandType.A_B)
			and ctx.input_direction.x != 0.0 and ctx.input_direction.y == 0.0):
			request_state(Types.PlayerStateType.MOVING_FLICK)
			return true
		if ctx.ball_possession == Types.BallPossession.NONE \
			and ctx.has_command(Types.PlayerCommandType.B):
			request_state(Types.PlayerStateType.DIVING_HEADER)
			return true

	if ctx.commands.is_empty() and ctx.input_direction == Vector2.ZERO:
		request_state(Types.PlayerStateType.IDLE)
		return true

	return false
