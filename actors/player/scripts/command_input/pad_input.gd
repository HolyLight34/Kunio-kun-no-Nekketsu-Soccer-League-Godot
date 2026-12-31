class_name PadInput
extends Node


var _action_up: StringName = &""
var _action_down: StringName = &""
var _action_left: StringName = &""
var _action_right: StringName = &""
var _action_a: StringName = &""
var _action_b: StringName = &""

var _held_buttons: Array[InputFrame.PadButton] = []
var _pending_pressed_events: Array[InputFrame.PadButton] = []


func _ready() -> void:
	set_process_unhandled_input(false)


## 绑定手柄编号（1 ~ 4）。
func setup_pad(pad_id: int) -> void:
	if pad_id < 1 or pad_id > 4:
		set_input_enabled(false)
		return

	_action_up = StringName("p%d_move_up" % pad_id)
	_action_down = StringName("p%d_move_down" % pad_id)
	_action_left = StringName("p%d_move_left" % pad_id)
	_action_right = StringName("p%d_move_right" % pad_id)
	_action_a = StringName("p%d_button_a" % pad_id)
	_action_b = StringName("p%d_button_b" % pad_id)

	set_input_enabled(true)


## 开启或关闭输入采集；关闭时清空残留按键。
func set_input_enabled(enabled: bool) -> void:
	set_process_unhandled_input(enabled)
	if not enabled:
		_clear_buffers()


## 切窗口（Alt+Tab）失去焦点时清空按住状态，防止卡键。
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_buffers()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	_record_event(event, _action_up, InputFrame.PadButton.UP)
	_record_event(event, _action_down, InputFrame.PadButton.DOWN)
	_record_event(event, _action_left, InputFrame.PadButton.LEFT)
	_record_event(event, _action_right, InputFrame.PadButton.RIGHT)
	_record_event(event, _action_a, InputFrame.PadButton.A)
	_record_event(event, _action_b, InputFrame.PadButton.B)


func _record_event(
	event: InputEvent,
	action: StringName,
	button_type: InputFrame.PadButton
) -> void:
	if event.is_action_pressed(action):
		if _held_buttons.has(button_type):
			return
		_held_buttons.append(button_type)
		_pending_pressed_events.append(button_type)
	elif event.is_action_released(action):
		if not _held_buttons.has(button_type):
			return
		_held_buttons.erase(button_type)


## 生成本物理帧的原始输入快照，并清空本帧瞬时事件。
func create_input_frame() -> InputFrame:
	var frame := InputFrame.new()
	frame.held_buttons.assign(_held_buttons)
	frame.pressed_events.assign(_pending_pressed_events)

	_pending_pressed_events.clear()
	return frame


func _clear_buffers() -> void:
	_held_buttons.clear()
	_pending_pressed_events.clear()
