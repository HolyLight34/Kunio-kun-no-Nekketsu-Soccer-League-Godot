@tool
class_name HitBox
extends Area2D


# ==============================================================================
# HitBox
#
# 职责：
# 1. 根据 FC Shape ID 更新 CollisionShape2D（用于实时矩形计算与编辑器/调试显示）。
# 2. 根据朝向更新 XY 碰撞区域。
# 3. 在统一逻辑步中直接用 Rect2 实时查询所有 XY 重叠对象（无 PhysicsServer2D 延迟）。
# 4. 在统一逻辑步中逐个检查 Z 轴重叠。
# 5. 三轴接触开始和结束时分别发出信号（支持多目标同时接触）。
# 6. 在编辑器中显示 HIT Shape 标签和 Z 轴区间。
# ==============================================================================


const HIT_BOX_GROUP := &"fc_hit_boxes"


# ==============================================================================
# 信号
# ==============================================================================

## XY 与 Z 轴首次同时满足接触条件时发出。
signal contact_started(target: Node)

## 已经成立的三轴接触不再成立时发出。
signal contact_ended(target: Node)


# ==============================================================================
# 配置
# ==============================================================================

## 发出这个 HitBox 的对象。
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


## 当前使用的 FC Shape 编号。
## -1 表示没有检测区域。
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
# 节点
# ==============================================================================

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


# ==============================================================================
# 状态
# ==============================================================================

## 当前监听的 FC Shape 资源。
var _connected_shape: FCShape = null


## 当前 HitBox 的 Z 轴区间。
var hit_z_bounds: Vector2 = Vector2.ZERO


## 当前已经确认三轴接触的所有对方对象。
var _contact_targets: Array[Node] = []


# ==============================================================================
# 生命周期
# ==============================================================================

func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(HIT_BOX_GROUP)
	_connect_shape()
	_apply_shape()


func _exit_tree() -> void:
	_disconnect_shape()


## 开启或关闭交互。
func set_interaction_enabled(value: bool) -> void:
	monitorable = value
	monitoring = value


# ==============================================================================
# Shape 资源监听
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

	if not _connected_shape.changed.is_connected(
		_on_shape_changed
	):
		_connected_shape.changed.connect(
			_on_shape_changed
		)


func _disconnect_shape() -> void:
	if _connected_shape == null:
		return

	if _connected_shape.changed.is_connected(
		_on_shape_changed
	):
		_connected_shape.changed.disconnect(
			_on_shape_changed
		)

	_connected_shape = null


func _on_shape_changed() -> void:
	_apply_shape()


# ==============================================================================
# Z 轴与世界矩形判定
# ==============================================================================

## 判断双方的实际 Z 轴区间是否重叠。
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


## 实时计算当前 HitBox 的世界 XY 矩形（兼容 FacingRoot.scale.x = -1 翻转）。
func get_world_rect() -> Rect2:
	if collision_shape == null or collision_shape.shape == null:
		return Rect2()

	var rect_shape := collision_shape.shape as RectangleShape2D
	if rect_shape == null:
		return Rect2()

	var scale_abs := collision_shape.global_scale.abs()
	var world_size := rect_shape.size * scale_abs
	return Rect2(
		collision_shape.global_position - world_size * 0.5,
		world_size
	)


# ==============================================================================
# 接触状态查询
# ==============================================================================

## 返回当前是否存在至少一个已确认的三轴接触。
func is_contacting() -> bool:
	return not _contact_targets.is_empty()


func get_z_bounds() -> Vector2:
	if shape_library == null or shape_id < 0:
		return Vector2.ZERO
	var shape: FCShape = shape_library.get_shape(shape_id)
	if shape == null:
		return Vector2.ZERO
	return FCShapeParser.get_z_bounds(shape)


# ==============================================================================
# 接触检测
# ==============================================================================

## 每个 FC Logic Tick 调用一次。
func logic_tick() -> void:
	if not monitoring:
		_clear_target()
		return

	var next_targets := _find_contacting_targets()

	# 1. 结束已离开或失效的接触
	for previous_target in _contact_targets.duplicate():
		if not is_instance_valid(previous_target):
			_contact_targets.erase(previous_target)
			continue
		if not next_targets.has(previous_target):
			_contact_targets.erase(previous_target)
			contact_ended.emit(previous_target)

	# 2. 建立本帧新增的三轴接触
	for target in next_targets:
		if not _contact_targets.has(target):
			_contact_targets.append(target)
			contact_started.emit(target)


# ==============================================================================
# 实时 XY + Z 查询（纯数学 Rect2，0 帧延迟）
# ==============================================================================

func _find_contacting_targets() -> Array[Node]:
	var targets: Array[Node] = []
	if not is_inside_tree() or not is_instance_valid(source):
		return targets

	var my_rect := get_world_rect()
	if my_rect.size.x <= 0.0 or my_rect.size.y <= 0.0:
		return targets

	var source_height: int = source.get_z_height_integer()

	for node in get_tree().get_nodes_in_group(HIT_BOX_GROUP):
		if node == self or node is not HitBox:
			continue

		var other := node as HitBox
		if not other.monitorable:
			continue

		# 保持与 Area2D 完全一致的 Layer / Mask 过滤规则。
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
		if not overlaps_z(source_height, hit_z_bounds, target_height, other_z):
			continue

		if not targets.has(target):
			targets.append(target)

	return targets


# ==============================================================================
# 接触清除
# ==============================================================================

## 清除当前所有接触状态。
func _clear_target() -> void:
	if _contact_targets.is_empty():
		return

	var previous_targets := _contact_targets.duplicate()
	_contact_targets.clear()

	for previous_target in previous_targets:
		if is_instance_valid(previous_target):
			contact_ended.emit(previous_target)


# ==============================================================================
# Shape 应用
# ==============================================================================

func _apply_shape() -> void:
	queue_redraw()

	if not is_node_ready():
		return

	if shape_library == null or shape_id < 0:
		_disable_detection()
		return

	var fc_shape: FCShape = shape_library.get_shape(shape_id)

	if fc_shape == null or not fc_shape.is_valid():
		push_warning(
			"HitBox: FC Shape not found: $%02X" % shape_id
		)
		_disable_detection()
		return

	var data: Dictionary = FCShapeParser.get_rectangle_data(
		fc_shape,
		not facing_left
	)

	var rectangle_position: Vector2 = data["position"]
	var rectangle_size: Vector2 = data["size"]

	if rectangle_size.x <= 0.0 or rectangle_size.y <= 0.0:
		_disable_detection()
		return

	hit_z_bounds = FCShapeParser.get_z_bounds(fc_shape)

	var rectangle := RectangleShape2D.new()
	rectangle.size = rectangle_size

	collision_shape.shape = rectangle
	collision_shape.position = rectangle_position

	monitoring = true


## 关闭检测并清除接触状态。
func _disable_detection() -> void:
	_clear_target()

	hit_z_bounds = Vector2.ZERO

	if not is_node_ready():
		return

	collision_shape.shape = null
	monitoring = false


# ==============================================================================
# 编辑器标签
# ==============================================================================

func _draw() -> void:
	if not Engine.is_editor_hint():
		return

	if not show_shape_label:
		return

	if shape_library == null or shape_id < 0:
		return

	var fc_shape: FCShape = shape_library.get_shape(shape_id)

	if fc_shape == null or not fc_shape.is_valid():
		return

	var label_position: Vector2 = label_offset

	draw_string(
		ThemeDB.fallback_font,
		label_position,
		"HIT $%02X" % shape_id,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_font_size,
		label_color
	)

	var z_bounds: Vector2 = FCShapeParser.get_z_bounds(
		fc_shape
	)

	var z_label_position := label_position + Vector2(
		0,
		label_font_size + 4
	)

	draw_string(
		ThemeDB.fallback_font,
		z_label_position,
		"Z: %s ~ %s" % [
			str(z_bounds.x),
			str(z_bounds.y)
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		label_font_size,
		label_color
	)
