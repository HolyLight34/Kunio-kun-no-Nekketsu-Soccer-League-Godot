@tool
class_name ContactBox
extends Area2D


# ==============================================================================
# ContactBox
#
# 职责：
# 1. 根据 FC Shape ID 更新 CollisionShape2D（用于实时矩形计算与编辑器/调试显示）。
# 2. 实时计算当前世界 XY 矩形与 Z 轴区间（无 PhysicsServer2D 同步延迟）。
# 3. 对外提供无状态查询接口 get_contacting_targets()。
# 4. 在编辑器中显示 Shape 标签和 Z 轴区间。
# ==============================================================================


const CONTACT_BOX_GROUP := &"contact_boxes"


# ==============================================================================
# 配置
# ==============================================================================

## 拥有这个 ContactBox 的实体对象。
@export var source: CharacterBody2D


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
# 标签显示配置
# ==============================================================================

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
# 节点与状态
# ==============================================================================

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _connected_shape: FCShape = null
var _z_bounds: Vector2 = Vector2.ZERO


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
	monitorable = value
	monitoring = value


# ==============================================================================
# 实时三轴接触查询（纯数学 Rect2 + Z，0 帧延迟）
# ==============================================================================

## 返回此刻所有与本 ContactBox 在 Layer/Mask、XY、Z 均重叠的对方实体。
func get_contacting_targets() -> Array[Node]:
	var targets: Array[Node] = []
	if not monitoring or not is_inside_tree() or not is_instance_valid(source):
		return targets

	var my_rect := get_world_rect()
	if my_rect.size.x <= 0.0 or my_rect.size.y <= 0.0:
		return targets

	var source_height: int = source.get_z_height_integer()

	for node in get_tree().get_nodes_in_group(CONTACT_BOX_GROUP):
		if node == self or node is not ContactBox:
			continue

		var other := node as ContactBox
		if not other.monitorable:
			continue

		if (other.collision_layer & collision_mask) == 0:
			continue

		var target: Node = other.source
		if target == source or not is_instance_valid(target):
			continue

		var other_rect := other.get_world_rect()
		if other_rect.size.x <= 0.0 or other_rect.size.y <= 0.0:
			continue

		if not my_rect.intersects(other_rect, true):
			continue

		var target_height: int = target.get_z_height_integer()
		var other_z: Vector2 = other.get_z_bounds()
		if not overlaps_z(source_height, _z_bounds, target_height, other_z):
			continue

		if not targets.has(target):
			targets.append(target)

	return targets


## 实时计算当前世界 XY 矩形（兼容 FacingRoot.scale.x = -1 翻转）。
func get_world_rect() -> Rect2:
	if collision_shape == null or collision_shape.shape == null:
		return Rect2()

	var rect_shape := collision_shape.shape as RectangleShape2D
	if rect_shape == null:
		return Rect2()

	var world_size := rect_shape.size * collision_shape.global_scale.abs()
	return Rect2(
		collision_shape.global_position - world_size * 0.5,
		world_size
	)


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
	queue_redraw()
	if not is_node_ready():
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

	_z_bounds = FCShapeParser.get_z_bounds(fc_shape)

	var rectangle := RectangleShape2D.new()
	rectangle.size = rectangle_size
	collision_shape.shape = rectangle
	collision_shape.position = rectangle_position
	monitoring = true


func _disable_detection() -> void:
	_z_bounds = Vector2.ZERO
	if not is_node_ready():
		return
	collision_shape.shape = null
	monitoring = false


# ==============================================================================
# 编辑器标签
# ==============================================================================

func _draw() -> void:
	if not Engine.is_editor_hint() or not show_shape_label:
		return
	if shape_library == null or shape_id < 0:
		return

	var fc_shape: FCShape = shape_library.get_shape(shape_id)
	if fc_shape == null or not fc_shape.is_valid():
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

	var z_bounds: Vector2 = FCShapeParser.get_z_bounds(fc_shape)
	draw_string(
		ThemeDB.fallback_font,
		label_position + Vector2(0, label_font_size + 4),
		"Z: %s ~ %s" % [str(z_bounds.x), str(z_bounds.y)],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_font_size,
		label_color
	)
