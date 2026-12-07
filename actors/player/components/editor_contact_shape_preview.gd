@tool
class_name EditorContactShapePreview
extends Node


const TICK_DELTA: float = 0.05

@export var animation_player: AnimationPlayer
@export var ball_contact_box: ContactBox
@export var player_contact_box: ContactBox

var _last_anim: StringName = &""
var _last_tick: int = -1


func _ready() -> void:
	# 游戏运行时彻底关闭，零性能开销。
	if not Engine.is_editor_hint():
		set_process(false)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or animation_player == null:
		return

	var anim_name := animation_player.assigned_animation
	if anim_name.is_empty():
		return

	# +0.0001 防止 0.19999999 / 0.05 向下取整少算 1 帧。
	var tick := int(floor((animation_player.current_animation_position + 0.0001) / TICK_DELTA)) + 1
	if anim_name == _last_anim and tick == _last_tick:
		return

	_last_anim = anim_name
	_last_tick = tick

	if ball_contact_box != null:
		ball_contact_box.shape_id = PlayerContactShapes.get_ball_shape(anim_name, tick)
	if player_contact_box != null:
		player_contact_box.shape_id = PlayerContactShapes.get_player_shape(anim_name, tick)
