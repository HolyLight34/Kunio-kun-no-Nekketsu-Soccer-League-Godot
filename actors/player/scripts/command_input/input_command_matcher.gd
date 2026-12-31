class_name InputCommandMatcher
extends RefCounted


## 方向双击允许的最大时间间隔（秒，对应原版 5 步 = 0.25s）。
var double_tap_window: float = 0.25

## A、B 单键确认延迟（秒，给 A+B 同时按下留出宽容窗口）。
const SINGLE_BUTTON_DELAY: float = 0.05

var _elapsed_time: float = 0.0

var _last_dir_buttons: Array[InputFrame.PadButton] = []
var _last_dir_time: float = -1.0

var _pending_command: Types.PlayerCommandType = Types.PlayerCommandType.NONE
var _pending_command_time: float = -1.0
var _was_ab_held: bool = false


## 从按住列表计算 8 方向向量（左右/上下同时按自动抵消）。
static func compute_direction(held: Array[InputFrame.PadButton]) -> Vector2:
	var x := 0.0
	if InputFrame.PadButton.LEFT in held:
		x -= 1.0
	if InputFrame.PadButton.RIGHT in held:
		x += 1.0

	var y := 0.0
	if InputFrame.PadButton.UP in held:
		y -= 1.0
	if InputFrame.PadButton.DOWN in held:
		y += 1.0

	return Vector2(x, y).normalized()


## 解析本帧 InputFrame，直接输出 PlayerCommandContext。
func parse_frame(frame: InputFrame, delta: float) -> PlayerCommandContext:
	_elapsed_time += delta
	var commands: Array[Types.PlayerCommandType] = []

	_parse_direction_double_tap(frame.pressed_events, commands)
	_parse_button_commands(frame, commands)

	var dir := compute_direction(frame.held_buttons)
	return PlayerCommandContext.create(commands, dir)


func _parse_direction_double_tap(
	pressed: Array[InputFrame.PadButton],
	out_commands: Array[Types.PlayerCommandType]
) -> void:
	var dirs: Array[InputFrame.PadButton] = []
	var has_left := InputFrame.PadButton.LEFT in pressed
	var has_right := InputFrame.PadButton.RIGHT in pressed
	var has_up := InputFrame.PadButton.UP in pressed
	var has_down := InputFrame.PadButton.DOWN in pressed

	if has_left != has_right:
		dirs.append(InputFrame.PadButton.LEFT if has_left else InputFrame.PadButton.RIGHT)
	if has_up != has_down:
		dirs.append(InputFrame.PadButton.UP if has_up else InputFrame.PadButton.DOWN)

	if dirs.is_empty():
		return

	if _last_dir_time >= 0.0:
		var interval := _elapsed_time - _last_dir_time
		if interval > 0.0 and interval <= double_tap_window:
			for btn in dirs:
				if btn in _last_dir_buttons:
					if btn == InputFrame.PadButton.LEFT or btn == InputFrame.PadButton.RIGHT:
						out_commands.append(Types.PlayerCommandType.DOUBLE_TAP_HORIZONTAL)
					else:
						out_commands.append(Types.PlayerCommandType.DOUBLE_TAP_VERTICAL)

	_last_dir_buttons = dirs
	_last_dir_time = _elapsed_time


func _parse_button_commands(
	frame: InputFrame,
	out_commands: Array[Types.PlayerCommandType]
) -> void:
	var is_a_held := InputFrame.PadButton.A in frame.held_buttons
	var is_b_held := InputFrame.PadButton.B in frame.held_buttons
	var is_a_pressed := InputFrame.PadButton.A in frame.pressed_events
	var is_b_pressed := InputFrame.PadButton.B in frame.pressed_events

	# A+B 组合优先
	if is_a_held and is_b_held:
		if not _was_ab_held:
			out_commands.append(Types.PlayerCommandType.A_B)
		_clear_pending_command()
		_was_ab_held = true
		return

	_was_ab_held = false

	# 记录首次按下的单键
	if _pending_command == Types.PlayerCommandType.NONE:
		if is_a_pressed:
			_pending_command = Types.PlayerCommandType.A
			_pending_command_time = _elapsed_time
		elif is_b_pressed:
			_pending_command = Types.PlayerCommandType.B
			_pending_command_time = _elapsed_time

	if _pending_command == Types.PlayerCommandType.NONE:
		return

	if _elapsed_time - _pending_command_time >= SINGLE_BUTTON_DELAY:
		out_commands.append(_pending_command)
		_clear_pending_command()


func _clear_pending_command() -> void:
	_pending_command = Types.PlayerCommandType.NONE
	_pending_command_time = -1.0
