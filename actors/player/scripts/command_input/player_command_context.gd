class_name PlayerCommandContext
extends RefCounted

## 本帧纯输入指令快照：只包含“按了什么键 + 推了什么方向”，
## 玩家手柄与未来 AI 共用同一套输出格式，不包含角色自身状态（球权/朝向直接从 player 读取）。

var commands: Array[Types.PlayerCommandType] = []
var input_direction: Vector2 = Vector2.ZERO


static func create(
	p_commands: Array[Types.PlayerCommandType],
	p_input_direction: Vector2
) -> PlayerCommandContext:
	var ctx := PlayerCommandContext.new()
	ctx.commands = p_commands
	ctx.input_direction = p_input_direction
	return ctx


func has_command(cmd: Types.PlayerCommandType) -> bool:
	return commands.has(cmd)


func has_double_tap() -> bool:
	return (
		commands.has(Types.PlayerCommandType.DOUBLE_TAP_HORIZONTAL)
		or commands.has(Types.PlayerCommandType.DOUBLE_TAP_VERTICAL)
	)
