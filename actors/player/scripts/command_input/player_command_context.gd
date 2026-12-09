class_name PlayerCommandContext
extends RefCounted

## 本帧指令决策快照：打包传给 HFSM 的 dispatch_command(ctx)，
## 让各层状态（叶状态 / 父状态）用统一接口查询按键与球权，彻底告别 6~10 参数长函数。

var commands: Array[Types.PlayerCommandType] = []
var input_direction: Vector2 = Vector2.ZERO
var ball_possession: Types.BallPossession = Types.BallPossession.NONE
var facing_direction: Vector2 = Vector2.LEFT
var is_nearest_to_ball: bool = true


static func create(
	p_commands: Array[Types.PlayerCommandType],
	p_input_direction: Vector2,
	p_ball_possession: Types.BallPossession,
	p_facing_direction: Vector2,
	p_is_nearest_to_ball: bool
) -> PlayerCommandContext:
	var ctx := PlayerCommandContext.new()
	ctx.commands = p_commands
	ctx.input_direction = p_input_direction
	ctx.ball_possession = p_ball_possession
	ctx.facing_direction = p_facing_direction
	ctx.is_nearest_to_ball = p_is_nearest_to_ball
	return ctx


func has_command(cmd: Types.PlayerCommandType) -> bool:
	return commands.has(cmd)


func has_double_tap() -> bool:
	return (
		commands.has(Types.PlayerCommandType.DOUBLE_TAP_HORIZONTAL)
		or commands.has(Types.PlayerCommandType.DOUBLE_TAP_VERTICAL)
	)


func is_opposite_facing() -> bool:
	return (input_direction.x * facing_direction.x) < 0.0
