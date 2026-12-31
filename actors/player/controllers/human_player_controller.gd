class_name HumanPlayerController
extends PlayerController


## 手柄编号（1 = 1P, 2 = 2P, 3 = 3P, 4 = 4P）。
@export_range(1, 4) var pad_id: int = 1

## 默认控制本队第几个槽位的球员（0 = 中锋，3 = 上后卫）。
@export_range(0, 5) var default_slot: int = 0

var _pad_input := PadInput.new()
var _command_matcher := InputCommandMatcher.new()


func _ready() -> void:
	add_child(_pad_input)
	_pad_input.setup_pad(pad_id)


func build_command_context(_player: Player, delta: float) -> PlayerCommandContext:
	var frame := _pad_input.create_input_frame()
	return _command_matcher.parse_frame(frame, delta)


func build_kickoff_command_context(_player: Player) -> PlayerCommandContext:
	var frame := _pad_input.create_input_frame()
	var cmds: Array[Types.PlayerCommandType] = []

	if InputFrame.PadButton.A in frame.pressed_events:
		cmds.append(Types.PlayerCommandType.A)
	elif InputFrame.PadButton.B in frame.pressed_events:
		cmds.append(Types.PlayerCommandType.B)
	else:
		return PlayerCommandContext.new()

	# 还原 FC $B8A8：没按上下默认朝上，按住下才朝下
	var dir := InputCommandMatcher.compute_direction(frame.held_buttons)
	var aim_dir := Vector2.DOWN if dir.y > 0.0 else Vector2.UP
	return PlayerCommandContext.create(cmds, aim_dir)
