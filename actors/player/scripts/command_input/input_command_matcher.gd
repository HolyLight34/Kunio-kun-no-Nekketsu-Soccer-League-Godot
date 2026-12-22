class_name InputCommandMatcher
extends RefCounted


# ============================================================
# 配置（单位：秒）
# ============================================================

## 方向双击允许的最大时间间隔（秒，对应原版 5 步 = 0.25s）。
var double_tap_window: float = 0.25

## A、B 单键确认延迟（秒，对应原版 1 步 = 0.05s，给 A+B 同时按下留出宽容窗口）。
const SINGLE_BUTTON_DELAY: float = 0.05

## 水平与垂直方向位掩码。
const HORIZONTAL_MASK: int = InputFrame.DirectionBits.LEFT | InputFrame.DirectionBits.RIGHT
const VERTICAL_MASK: int = InputFrame.DirectionBits.UP | InputFrame.DirectionBits.DOWN


# ============================================================
# 内部计时与历史
# ============================================================

var _elapsed_time: float = 0.0

var _last_direction_bits: int = InputFrame.DirectionBits.NONE
var _last_direction_time: float = -1.0

var _pending_command: Types.PlayerCommandType = Types.PlayerCommandType.NONE
var _pending_command_time: float = -1.0

var _was_ab_held: bool = false

var _recognized_commands: Array[Types.PlayerCommandType] = []


# ============================================================
# 输入处理
# ============================================================

## 处理当前帧的输入快照（delta 为帧间隔秒数）。
func process_frame(frame: InputFrame, delta: float = 0.05) -> void:
	_elapsed_time += delta
	_recognized_commands.clear()

	_process_direction_input(frame.direction_bits)
	_process_button_commands(frame)


# ============================================================
# 方向双击
# ============================================================

func _process_direction_input(current_bits: int) -> void:
	if current_bits == InputFrame.DirectionBits.NONE:
		return

	var matched_bits: int = InputFrame.DirectionBits.NONE

	if _last_direction_time >= 0.0:
		var interval := _elapsed_time - _last_direction_time
		if interval > 0.0 and interval <= double_tap_window:
			matched_bits = _last_direction_bits & current_bits

	_last_direction_bits = current_bits
	_last_direction_time = _elapsed_time

	if (matched_bits & HORIZONTAL_MASK) != 0:
		_recognized_commands.append(Types.PlayerCommandType.DOUBLE_TAP_HORIZONTAL)

	if (matched_bits & VERTICAL_MASK) != 0:
		_recognized_commands.append(Types.PlayerCommandType.DOUBLE_TAP_VERTICAL)


# ============================================================
# 按钮指令
# ============================================================

func _process_button_commands(frame: InputFrame) -> void:
	var is_a_held := frame.held_buttons.has(Types.InputButtonType.A)
	var is_b_held := frame.held_buttons.has(Types.InputButtonType.B)

	var is_a_pressed := frame.pressed_events.has(Types.InputButtonType.A)
	var is_b_pressed := frame.pressed_events.has(Types.InputButtonType.B)

	var is_ab_held := is_a_held and is_b_held

	# A+B 组合优先
	if is_ab_held:
		if not _was_ab_held:
			_recognized_commands.append(Types.PlayerCommandType.A_B)
		_clear_pending_command()
		_was_ab_held = true
		return

	_was_ab_held = false

	# 记录首次按下的单键
	if _pending_command == Types.PlayerCommandType.NONE:
		if is_a_pressed:
			_start_pending_command(Types.PlayerCommandType.A)
		elif is_b_pressed:
			_start_pending_command(Types.PlayerCommandType.B)

	if _pending_command == Types.PlayerCommandType.NONE:
		return

	if _elapsed_time - _pending_command_time >= SINGLE_BUTTON_DELAY:
		_recognized_commands.append(_pending_command)
		_clear_pending_command()


func _start_pending_command(command: Types.PlayerCommandType) -> void:
	_pending_command = command
	_pending_command_time = _elapsed_time


func _clear_pending_command() -> void:
	_pending_command = Types.PlayerCommandType.NONE
	_pending_command_time = -1.0


func get_recognized_commands() -> Array[Types.PlayerCommandType]:
	return _recognized_commands.duplicate()


func reset() -> void:
	_elapsed_time = 0.0
	_last_direction_bits = InputFrame.DirectionBits.NONE
	_last_direction_time = -1.0
	_clear_pending_command()
	_was_ab_held = false
	_recognized_commands.clear()
