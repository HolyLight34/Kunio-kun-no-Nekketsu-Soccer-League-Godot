class_name PlayerAirControlState
extends PlayerGroupState

## 【HFSM 父状态：空中可控】
## 包含子状态：Jump（以后加 Fall / AirRecover 等直接挂在这里，立刻自动拥有全套空中按键规则）
## 职责：接管所有冒泡上来的【通用空中指令】（空中踢、空中传、倒钩、对手持球空中飞踢等）。


func handle_command(raw_ctx: Variant) -> bool:
	var ctx := raw_ctx as PlayerCommandContext
	if ctx == null or ctx.commands.is_empty():
		return false

	# 1. 非离球最近队员按 A/B -> 下达指令（ORDER）
	if not player.is_nearest_to_ball() and (
		ctx.has_command(Types.PlayerCommandType.A)
		or ctx.has_command(Types.PlayerCommandType.B)
	):
		request_state(PlayerState.State.ORDER)
		return true

	# 2. 按球权解析通用空中动作
	var next_state := _resolve_air_possession_command(ctx)
	if next_state != -1:
		request_state(next_state, ctx)
		return true

	return false


func _resolve_air_possession_command(ctx: PlayerCommandContext) -> int:
	match player.ball_possession:
		Types.BallPossession.NONE, Types.BallPossession.MYSELF:
			if ctx.has_command(Types.PlayerCommandType.A_B):
				return PlayerState.State.PASS
			if ctx.has_command(Types.PlayerCommandType.A):
				return PlayerState.State.PASS
			if ctx.has_command(Types.PlayerCommandType.B):
				if player.is_input_opposite_facing(ctx.input_direction):
					return PlayerState.State.BICYCLE_KICK
				return PlayerState.State.KICK

		Types.BallPossession.TEAMMATE:
			# 预留：队友持球时的空中指令
			pass

		Types.BallPossession.OPPONENT:
			if ctx.has_command(Types.PlayerCommandType.A_B):
				return PlayerState.State.PASS
			if ctx.has_command(Types.PlayerCommandType.A):
				return PlayerState.State.FLYING_KICK
			if ctx.has_command(Types.PlayerCommandType.B):
				return PlayerState.State.ELBOW_STRIKE

	return -1
