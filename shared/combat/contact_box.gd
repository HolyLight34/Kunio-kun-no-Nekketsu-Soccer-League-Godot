@tool
class_name ContactBox
extends Node2D


# ==============================================================================
# ContactBox
#
# 职责：
# 1. 根据 FC Shape ID 维护本地 XY 矩形与 Z 轴区间（纯数据，不依赖物理引擎）。
# 2. 对外提供无状态三轴实时接触查询 get_contacting_targets()。
# 3. 编辑器中及开启“可见碰撞形状”时自动绘制调试框。
# ==============================================================================


const CONTACT_BOX_GROUP := &"contact_boxes"

enum Channel {
	PLAYER_CONTACT,
	BALL_CONTACT,
}


# ==============================================================================
# 配置
# ==============================================================================

## 拥有这个 ContactBox 的实体对象。
@export var source: CharacterBody2D

## 接触频道（只与同频道的其他 ContactBox 发生接触判定）。
@export var channel: Channel = Channel.BALL_CONTACT

## FC Shape 数据库。
@export var shape_library: FCShapeLibrary:
	set(value):
		if shape_library == value:
			return
		_disconnect_shape()
		shape_library = value
		_connect_shape()
		_apply_shape()

## 当前使用的 FC Shape 编号（-1 表示关闭检测区域）。
@export_range(-1, 255, 1)
var shape_id: int = -1:
	set(value):
		if shape_id == value:
			return
		_disconnect_shape()
		shape_id = value
		_connect_shape()
		_apply_shape()

## 当前对象是否朝左。
@export var facing_left: bool = false:
	set(value):
		if facing_left == value:
			return
		facing_left = value
		_apply_shape()


# ==============================================================================
# 调试绘制配置
# ==============================================================================

@export_group("Debug Draw")
@export var debug_fill_color: Color = Color(0.0, 0.6, 0.7, 0.42):
	set(value):
		debug_fill_color = value
		queue_redraw()

@export var debug_border_color: Color = Color(0.0, 0.75, 0.9, 0.9):
	set(value):
		debug_border_color = value
		queue_redraw()

@export var show_shape_label: bool = true:
	set(value):
		if show_shape_label == value:
			return
		show_shape_label = value
		queue_redraw()

@export var label_offset: Vector2 = Vector2(0, -4):
	set(value):
		if label_offset == value:
			return
		label_offset = value
		queue_redraw()

@export_range(6, 32, 1)
var label_font_size: int = 10:
	set(value):
		if label_font_size == value:
			return
		label_font_size = value
		queue_redraw()

@export var label_color: Color = Color(1.0, 0.55, 0.15, 1.0):
	set(value):
		if label_color == value:
			return
		label_color = value
		queue_redraw()


# ==============================================================================
# 运行状态
# ==============================================================================

var _connected_shape: FCShape = null
var _local_position: Vector2 = Vector2.ZERO
var _local_size: Vector2 = Vector2.ZERO
var _z_bounds: Vector2 = Vector2.ZERO
var _has_valid_shape: bool = false
var _interaction_enabled: bool = true


# ==============================================================================
# 生命周期
# ==============================================================================

func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(CONTACT_BOX_GROUP)
	_connect_shape()
	_apply_shape()


func _exit_tree() -> void:
	_disconnect_shape()


## 开启或关闭交互。
func set_interaction_enabled(value: bool) -> void:
	if _interaction_enabled == value:
		return
	_interaction_enabled = value
	queue_redraw()


func is_active() -> bool:
	return _interaction_enabled and _has_valid_shape


# ==============================================================================
# 实时三轴接触查询（纯数学 Rect2 + Z，0 帧延迟）
# ==============================================================================

## 返回此刻所有与本 ContactBox 同频道且 XY、Z 均重叠的对方实体。
func get_contacting_targets() -> Array[Node]:
	var targets: Array[Node] = []
	if not is_active() or not is_inside_tree() or not is_instance_valid(source):
		return targets

	var my_rect := get_world_rect()
	var source_height: int = source.get_z_height_integer()

	for node in get_tree().get_nodes_in_group(CONTACT_BOX_GROUP):
		if node == self or node is not ContactBox:
			continue

		var other := node as ContactBox
		if not other.is_active() or other.channel != channel:
			continue

		var target: Node = other.source
		if target == source or not is_instance_valid(target):
			continue

		if not my_rect.intersects(other.get_world_rect(), true):
			continue

		var target_height: int = target.get_z_height_integer()
		if not overlaps_z(source_height, _z_bounds, target_height, other.get_z_bounds()):
			continue

		if not targets.has(target):
			targets.append(target)

	return targets


## 实时计算当前世界 XY 矩形（兼容 FacingRoot.scale.x = -1 翻转）。
func get_world_rect() -> Rect2:
	if not _has_valid_shape:
		return Rect2()

	var world_center := global_transform * _local_position
	var world_size := _local_size * global_scale.abs()
	return Rect2(world_center - world_size * 0.5, world_size)


func get_z_bounds() -> Vector2:
	return _z_bounds


func overlaps_z(
	a_height: int,
	a_bounds: Vector2,
	b_height: int,
	b_bounds: Vector2
) -> bool:
	var a_min := a_height + a_bounds.x
	var a_max := a_height + a_bounds.y
	var b_min := b_height + b_bounds.x
	var b_max := b_height + b_bounds.y
	return a_min <= b_max and b_min <= a_max


# ==============================================================================
# Shape 资源监听与应用
# ==============================================================================

func _connect_shape() -> void:
	if not is_inside_tree() and not Engine.is_editor_hint():
		return
	if shape_library == null or shape_id < 0:
		return

	var shape: FCShape = shape_library.get_shape(shape_id)
	if shape == null:
		return

	_connected_shape = shape
	if not _connected_shape.changed.is_connected(_on_shape_changed):
		_connected_shape.changed.connect(_on_shape_changed)


func _disconnect_shape() -> void:
	if _connected_shape == null:
		return
	if _connected_shape.changed.is_connected(_on_shape_changed):
		_connected_shape.changed.disconnect(_on_shape_changed)
	_connected_shape = null


func _on_shape_changed() -> void:
	_apply_shape()


func _apply_shape() -> void:
	if not is_node_ready():
		queue_redraw()
		return

	if shape_library == null or shape_id < 0:
		_disable_detection()
		return

	var fc_shape: FCShape = shape_library.get_shape(shape_id)
	if fc_shape == null or not fc_shape.is_valid():
		push_warning("ContactBox: FC Shape not found: $%02X" % shape_id)
		_disable_detection()
		return

	var data: Dictionary = FCShapeParser.get_rectangle_data(fc_shape, not facing_left)
	var rectangle_position: Vector2 = data["position"]
	var rectangle_size: Vector2 = data["size"]

	if rectangle_size.x <= 0.0 or rectangle_size.y <= 0.0:
		_disable_detection()
		return

	_local_position = rectangle_position
	_local_size = rectangle_size
	_z_bounds = FCShapeParser.get_z_bounds(fc_shape)
	_has_valid_shape = true
	queue_redraw()


func _disable_detection() -> void:
	_local_position = Vector2.ZERO
	_local_size = Vector2.ZERO
	_z_bounds = Vector2.ZERO
	_has_valid_shape = false
	queue_redraw()


# ==============================================================================
# 调试框与编辑器标签绘制
# ==============================================================================

func _draw() -> void:
	if not is_active():
		return

	var is_editor := Engine.is_editor_hint()
	var draw_box := is_editor or (is_inside_tree() and get_tree().debug_collisions_hint)
	if not draw_box:
		return

	var local_rect := Rect2(_local_position - _local_size * 0.5, _local_size)
	draw_rect(local_rect, debug_fill_color, true)
	draw_rect(local_rect, debug_border_color, false, 1.0)

	if not is_editor or not show_shape_label:
		return

	var label_position := label_offset
	draw_string(
		ThemeDB.fallback_font,
		label_position,
		"BOX $%02X" % shape_id,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_font_size,
		label_color
	)
	draw_string(
		ThemeDB.fallback_font,
		label_position + Vector2(0, label_font_size + 4),
		"Z: %s ~ %s" % [str(_z_bounds.x), str(_z_bounds.y)],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_font_size,
		label_color
	)
