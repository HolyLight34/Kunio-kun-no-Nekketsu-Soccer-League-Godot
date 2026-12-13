class_name PlayerGroundControlState
extends PlayerGroupState

## 【HFSM 父状态：地面可控】
## 包含子状态：Idle / Walk / Run / Land
## 职责：接管所有子状态“没拦截”而冒泡上来的【通用地面指令】（按球权分类 + 通用双击奔跑）。
## 子状态只需要写自己的特例（如 Walk+B 鱼跃、Land+B 冲撞、Idle+A+B 原地挑球），
## 其余 90% 的地面按键全部由这里统一处理！


func handle_command(raw_ctx: Variant) -> bool:
	var ctx := raw_ctx as PlayerCommandContext
	if ctx == null or ctx.commands.is_empty():
		return false

	# 1. 非离球最近队员按 A/B -> 下达指令（ORDER）
	if not ctx.is_nearest_to_ball and (
		ctx.has_command(Types.PlayerCommandType.A)
		or ctx.has_command(Types.PlayerCommandType.B)
	):
		request_state(Types.PlayerStateType.ORDER)
		return true

	# 2. 按球权解析通用地面动作
	var next_state := _resolve_possession_command(ctx)
	if next_state != -1:
		request_state(next_state)
		return true

	# 3. 通用双击奔跑（仅 Idle / Walk 冒泡上来时触发；Run 自己在子类里拦截切 DASH，Land 不起跑）
	if ctx.has_double_tap() and (
		player.state_machine.is_in_state(Types.PlayerStateType.IDLE)
		or player.state_machine.is_in_state(Types.PlayerStateType.WALK)
	):
		request_state(Types.PlayerStateType.RUN)
		return true

	return false


func _resolve_possession_command(ctx: PlayerCommandContext) -> int:
	match ctx.ball_possession:
		Types.BallPossession.NONE:
			if ctx.has_command(Types.PlayerCommandType.A_B):
				return Types.PlayerStateType.JUMP
			if ctx.has_command(Types.PlayerCommandType.A):
				return Types.PlayerStateType.PASS
			if ctx.has_command(Types.PlayerCommandType.B):
				return Types.PlayerStateType.KICK

		Types.BallPossession.MYSELF:
			if ctx.has_command(Types.PlayerCommandType.A_B):
				return Types.PlayerStateType.JUMP
			if not player.is_stomping_ball:
				if ctx.has_command(Types.PlayerCommandType.A):
					return Types.PlayerStateType.PASS
				if ctx.has_command(Types.PlayerCommandType.B):
					return Types.PlayerStateType.KICK
			if ctx.has_command(Types.PlayerCommandType.DOUBLE_TAP_VERTICAL):
				return Types.PlayerStateType.SPECIAL_DRIBBLE

		Types.BallPossession.TEAMMATE:
			# 预留：队友持球时的地面指令
			pass

		Types.BallPossession.OPPONENT:
			if ctx.has_command(Types.PlayerCommandType.A_B):
				return Types.PlayerStateType.JUMP
			if ctx.has_command(Types.PlayerCommandType.A):
				return Types.PlayerStateType.TACKLE
			if ctx.has_command(Types.PlayerCommandType.B):
				return Types.PlayerStateType.ELBOW_STRIKE

	return -1
