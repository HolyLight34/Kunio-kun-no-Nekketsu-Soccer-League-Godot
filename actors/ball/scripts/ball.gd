class_name Ball
extends CharacterBody2D


# ==============================================================================
# 信号
# ==============================================================================

signal possession_changed(
	source_ball: Ball,
	new_carrier: Player
)

signal stomp_changed(
	new_stomper: Player
)


# ==============================================================================
# 枚举与常量
# ==============================================================================

## 足球湿度等级。
enum Wetness {
	DRY,
	LIGHT_WET,
	HEAVY_WET,
}

## 角色接触足球时的接球判定类型。
enum ReceiveType {
	NONE,
	GROUND_FREE,
	AIR_FREE,
	STATIONARY_FLICK,
	SHOT_HIT,
	CARRIED,
}

const LEFT_GOAL_TARGET := Vector2(64, 192)
const RIGHT_GOAL_TARGET := Vector2(832, 192)

## 湿度阈值与上限（在积水区域每个逻辑帧 +1，离开后不自动减少）。
const LIGHT_WET_THRESHOLD: int = 0x40
const HEAVY_WET_THRESHOLD: int = 0x80
const MAX_WETNESS_VALUE: int = 0xFF

## 轻湿 / 重湿球调色板颜色。
const LIGHT_WET_WHITE := Color8(236, 238, 236)
const LIGHT_WET_BLACK := Color8(0, 102, 120)
const LIGHT_WET_RED := Color8(56, 180, 204)

const HEAVY_WET_WHITE := Color8(160, 214, 228)
const HEAVY_WET_BLACK := Color8(0, 102, 120)
const HEAVY_WET_RED := Color8(56, 180, 204)


# ==============================================================================
# 节点引用
# ==============================================================================

@onready var ball_sprite: Sprite2D = $Visual/Sprite2D
@onready var state_machine: StateMachine = $StateMachine
@onready var ball_horizontal_movement: BallHorizontalMovement = $Components/BallHorizontalMovement
@onready var ball_z_movement: BallZMovement = $Components/BallZMovement
@onready var step_animation_component: StepAnimationComponent = $Components/StepAnimationComponent
@onready var entity_position_visual_component: EntityPositionVisualComponent = $Components/EntityPositionVisualComponent
@onready var player_contact_box: ContactBox = $PlayerContactBox
@onready var ball_player_contact_handler: BallPlayerContactHandler = $Components/BallPlayerContactHandler
@onready var fc_logic_clock: FCLogicClock = $"../FCLogicClock"


# ==============================================================================
# 核心状态
# ==============================================================================
enum NetImpactType {
	BOUNCE,    ## 不鼓包，直接反弹
	BULGE,     ## 球网鼓包，兜球几步后再弹回
	BREAK_NET, ## 直接破网穿出
}

func get_net_impact_type() -> NetImpactType:
	if not state_machine.is_in_state(BallState.State.SHOT):
		return NetImpactType.BULGE

	# 普通射门（damage < 7）：直接反弹（想让普通射门也鼓包就把这里改成 BULGE）
	if current_attack_data.damage < 7:
		return NetImpactType.BOUNCE

	# 必杀射门：有 Z 速度 -> 破网；平飞（VZ == 0）-> 鼓包
	if not is_zero_approx(get_z_velocity()):
		return NetImpactType.BREAK_NET
	return NetImpactType.BULGE
## 当前脚下地面类型（由 SoccerMatch 每帧通过 logic_tick 传入）。
var current_ground_type: Types.GroundType = Types.GroundType.NORMAL
var current_attack_data: BallAttackData = null
## 是否开启与角色的接触交互。
var player_interaction_enabled: bool = true:
	set(value):
		player_interaction_enabled = value
		if is_instance_valid(player_contact_box):
			player_contact_box.set_interaction_enabled(value)

## 当前持球角色（变化时自动同步弹跳开关并广播球权信号）。
var carrier: Player = null:
	set(value):
		if carrier == value:
			return
		carrier = value
		if is_instance_valid(ball_z_movement):
			ball_z_movement.bounce_enabled = (carrier == null)
		possession_changed.emit(self, carrier)

## 当前踩球角色（变化时广播踩球状态信号）。
var stomper: Player = null:
	set(value):
		if stomper == value:
			return
		stomper = value
		stomp_changed.emit(stomper)

## 当前湿度等级（变化时自动刷新调色板 Shader）。
var wetness: Wetness = Wetness.DRY:
	set(value):
		if wetness == value:
			return
		wetness = value
		_apply_wetness_shader()

## 当前累计湿度值（0 ~ 255）。
var _wetness_value: int = 0
## 是否锁住水平与 Z 轴位移（例如被鼓包球网兜住时：位置不动，但旋转动画照常播放）。
var movement_locked: bool = false
## 原地挑球是否尚未第一次落地。
var stationary_flick_active: bool = false

var action_calculator: BallActionCalculator
## 仅同步足球的 3D 位置与视觉（不改变速度，供鼓包兜球等场合使用）。
func set_ball_position(target_pos: Vector3) -> void:
	ball_horizontal_movement.set_horizontal_position(Vector2(target_pos.x, target_pos.y))
	ball_z_movement.set_z_height(target_pos.z)
	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
	_update_visual()
## 撞击球网 / 门框等平面后的位置夹回与速度反射。
func apply_surface_bounce(
	clamped_pos: Vector3,
	hit_x: bool,
	hit_y: bool,
	hit_z: bool,
) -> void:
	const NET_BOUNCE_X_DAMPING: float = 0.5
	# 1. 如果还在射门状态，撞网后切回自由球并恢复正常重力，让球自然弹跳滚停
	if state_machine.is_in_state(BallState.State.SHOT):
		state_machine.change_state(BallState.State.FREE)

	# 2. 位置夹回碰撞面（防穿模 / 卡网抽搐）
	ball_horizontal_movement.set_horizontal_position(Vector2(clamped_pos.x, clamped_pos.y))
	ball_z_movement.set_z_height(clamped_pos.z)

	# 3. 严格按 FC 原版：撞哪个轴只反转该轴，只要撞网就只衰减 X 速度
	var h_vel := ball_horizontal_movement.get_horizontal_velocity()
	if hit_x:
		h_vel.x = -h_vel.x
	if hit_y:
		h_vel.y = -h_vel.y
	if hit_x or hit_y or hit_z:
		h_vel.x *= NET_BOUNCE_X_DAMPING
	ball_horizontal_movement.set_horizontal_velocity(h_vel)

	if hit_z:
		ball_z_movement.set_z_velocity(-ball_z_movement.get_z_velocity())

	# 4. 立即补刷一次视觉位置，避免本帧先闪出网外再拉回
	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
	_update_visual()
# ==============================================================================
# 生命周期
# ==============================================================================

func _ready() -> void:
	state_machine.initialize(self)
	ball_z_movement.launch(160)
	
## 撞击门柱 / 横梁后的弹性反弹（硬铁柱：vx 满速反向不减半，并退出射门状态）。
func apply_goal_frame_bounce(clamped_pos: Vector3) -> void:
	if state_machine.is_in_state(BallState.State.SHOT):
		current_attack_data = null
		ball_z_movement.gravity_enabled = true
		ball_z_movement.bounce_enabled = true
		state_machine.change_state(BallState.State.FREE)

	ball_horizontal_movement.set_horizontal_position(Vector2(clamped_pos.x, clamped_pos.y))
	ball_z_movement.set_z_height(clamped_pos.z)

	var h_vel := ball_horizontal_movement.get_horizontal_velocity()
	h_vel.x = -h_vel.x
	ball_horizontal_movement.set_horizontal_velocity(h_vel)

	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
	_update_visual()

# ==============================================================================
# Logic Tick
# ==============================================================================
#func _physics_process(delta: float) -> void:
#	var ground_type: Types.GroundType = Types.GroundType.NORMAL
#	var ball_wetness: Ball.Wetness = Ball.Wetness.DRY
#	ball_z_movement.physics_step(delta,ground_type,ball_wetness)
#	$Visual/Sprite2D.position.y = -ball_z_movement.get_z_height()
#	pass
## 60Hz 固定物理帧：只推进现代浮点位移、重力与画面同步。
func physics_step(delta: float, ground_type: Types.GroundType) -> void:
	current_ground_type = ground_type
	if not movement_locked:
		ball_z_movement.physics_step(delta, current_ground_type, wetness)
		ball_horizontal_movement.physics_step(delta, is_free_on_ground(), current_ground_type, wetness)
	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
	_update_visual()


## 过渡期 20Hz 逻辑步：只跑状态机、像素动画、接触检测与湿度。
func logic_tick(ground_type: Types.GroundType) -> void:
	current_ground_type = ground_type
	state_machine.logic_tick()
	step_animation_component.logic_tick()
	ball_player_contact_handler.logic_tick()
	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
	_update_visual()
	_update_wetness(current_ground_type)


# ==============================================================================
# 基础状态与坐标查询
# ==============================================================================

func get_logical_position() -> Vector2:
	return ball_horizontal_movement.get_horizontal_position()


func get_horizontal_position_integer() -> Vector2:
	return ball_horizontal_movement.get_horizontal_position_integer()


func get_horizontal_velocity() -> Vector2:
	return ball_horizontal_movement.get_horizontal_velocity()


func get_z_height() -> float:
	return ball_z_movement.get_z_height()


func get_z_height_integer() -> int:
	return ball_z_movement.get_z_height_integer()


func get_z_velocity() -> float:
	return ball_z_movement.get_z_velocity()


func get_ball_position() -> Vector3:
	return Vector3(
		get_logical_position().x,
		get_logical_position().y,
		get_z_height()
	)


func get_ball_velocity() -> Vector3:
	return Vector3(
		get_horizontal_velocity().x,
		get_horizontal_velocity().y,
		get_z_velocity()
	)


func get_goal_target_position(flight_direction: Vector2) -> Vector2:
	return LEFT_GOAL_TARGET if flight_direction.x < 0.0 else RIGHT_GOAL_TARGET


func is_in_air() -> bool:
	return ball_z_movement.is_in_air()


func is_ground_carry() -> bool:
	return state_machine.is_in_state(BallState.State.CARRIED)


func can_be_received() -> bool:
	return carrier == null


func is_free_on_ground() -> bool:
	return carrier == null and ball_z_movement.is_on_ground()


func set_player_interaction_enabled(enabled: bool) -> void:
	player_interaction_enabled = enabled


## 根据足球当前状态与高度，判断角色接触时应触发的接球类型。
func get_receive_type() -> ReceiveType:
	if carrier != null:
		if state_machine.is_in_state(BallState.State.CARRIED):
			return ReceiveType.CARRIED
		return ReceiveType.NONE

	if state_machine.is_in_state(BallState.State.SHOT): # 比原来的 name == "Shot" 更安全
		return ReceiveType.SHOT_HIT

	if stationary_flick_active:
		return ReceiveType.STATIONARY_FLICK

	if is_free_on_ground():
		return ReceiveType.GROUND_FREE

	if is_in_air():
		return ReceiveType.AIR_FREE

	return ReceiveType.NONE


# ==============================================================================
# 球权与接球接口
# ==============================================================================

func receive_ground_pickup(player: Player) -> void:
	carrier = player
	state_machine.change_state(BallState.State.CARRIED)

## 射门被体力扛住时弹开（FC Ball Action $17：反向半圆 8 档角度 + 水平速度 2.0 + VZ 5.0）。
func receive_deflect() -> void:
	var reverse_x := -current_attack_data.attack_direction.x
	if reverse_x == 0.0:
		reverse_x = 1.0

	var slot := randi() % 8
	var angle := deg_to_rad(-90.0 + slot * 22.5)
	var dir := Vector2(cos(angle) * reverse_x, sin(angle))

	ball_horizontal_movement.set_horizontal_velocity(dir * 40)
	ball_z_movement.launch(100)
	state_machine.change_state(BallState.State.FREE)

func receive_air_catch(player: Player) -> void:
	# 在 receive_air_catch 里
	print("before set: ball.carrier=", carrier, " target=", player)
	carrier = player
	state_machine.change_state(BallState.State.CATCH_ALIGNING)
	print("after change_state: ball.carrier=", carrier, " player.carried_ball=", player.carried_ball)


func receive_stomp(player: Player) -> void:
	carrier = player
	state_machine.change_state(BallState.State.STOMPED)


func receive_juggle(player: Player) -> void:
	carrier = player
	state_machine.change_state(BallState.State.JUGGLE)


func receive_bicycle_kick_flick() -> void:
	state_machine.change_state(BallState.State.BICYCLE_KICK_FLICK)

func reset_to_position(target_pos: Vector2) -> void:
	carrier = null
	stomper = null
	stationary_flick_active = false
	current_attack_data = null
	ball_horizontal_movement.clear_position_sync()
	ball_horizontal_movement.set_horizontal_position(target_pos)
	ball_horizontal_movement.stop_immediately()
	ball_z_movement.reset()
	state_machine.change_state(BallState.State.FREE)
	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
	_update_visual()
func receive_bicycle_kick_capture(player: Player) -> void:
	carrier = player
	state_machine.change_state(BallState.State.BICYCLE_KICK_FLICK)


func receive_stationary_flick() -> void:
	stationary_flick_active = true
	release_from_carrier()
	ball_horizontal_movement.stop_immediately()
	ball_z_movement.launch(140 if wetness == Wetness.HEAVY_WET else 160)
	state_machine.change_state(BallState.State.FREE)


func set_carry_offset(offset: Vector3i) -> void:
	if state_machine.is_in_state(BallState.State.STOMPED):
		state_machine.change_state(BallState.State.CARRIED)
	if not state_machine.is_in_state(BallState.State.CARRIED):
		return
	state_machine.current_state.set_carry_offset(offset)

func receive_moving_flick(kicker: Player) -> void:
	release_from_carrier()
	state_machine.change_state(BallState.State.FREE)
	ball_horizontal_movement.set_horizontal_velocity(45 * kicker.facing_direction)
	ball_z_movement.launch(160 if wetness == Wetness.HEAVY_WET else 180)

func release_from_carrier() -> void:
	if carrier == null:
		return
	carrier = null


# ==============================================================================
# 动作结算接口（射门 / 传球 / 抢断 / 空中操控）
# ==============================================================================

func can_receive_y_control() -> bool:
	return state_machine.is_in_state(BallState.State.SHOT)


## 射门期间允许角色控制足球的空中 Y 轴方向。
func apply_y_control(direction: int) -> void:
	if not can_receive_y_control():
		return
	#ball_horizontal_movement.apply_air_steering(direction)


func receive_kick(data: BallKickData) -> void:
	release_from_carrier()
	state_machine.change_state(BallState.State.SHOT, data)


func receive_pass(data: BallPassData) -> void:
	release_from_carrier()

	var target_position: Vector2
	match data.target_type:
		BallPassData.TargetType.POSITION:
			target_position = data.target_position
		BallPassData.TargetType.OFFSET:
			var ball_position_integer := FixedPoint.vector_to_integer(get_logical_position())
			target_position = Vector2(ball_position_integer + data.target_offset)

	var pass_velocity := PassTrajectoryCalculator.calculate(
		get_logical_position(),
		get_z_height(),
		target_position
	)
	release_from_carrier()
	ball_horizontal_movement.set_horizontal_velocity(Vector2(pass_velocity.x, pass_velocity.y))
	ball_z_movement.launch(pass_velocity.z)

	if pass_velocity.z > 0:
		player_interaction_enabled = false

	state_machine.change_state(BallState.State.FREE)

func receive_launch(data: BallLaunchData) -> void:
	if data is BallKickData:
		receive_kick(data)
	elif data is BallPassData:
		receive_pass(data)

## 清除足球累计湿度（仅在已确认会清除湿度的规则中调用）。
func clear_wetness() -> void:
	_wetness_value = 0
	wetness = Wetness.DRY


# ==============================================================================
# 内部辅助与回调
# ==============================================================================

func _resolve_ball(data: BallData) -> void:
	if data.attack_direction.x != 0:
		ball_horizontal_movement.set_horizontal_velocity(Vector2(data.attack_direction.x * 2.25, 0))
	else:
		ball_horizontal_movement.set_horizontal_velocity(Vector2(0, data.attack_direction.y * 1.125))
	ball_z_movement.launch(1)





func _update_visual() -> void:
	entity_position_visual_component.set_shadow_visible(is_in_air())


func _update_wetness(ground_type: Types.GroundType) -> void:
	if ground_type != Types.GroundType.PUDDLE:
		return

	_wetness_value = mini(_wetness_value + 1, MAX_WETNESS_VALUE)

	if _wetness_value >= HEAVY_WET_THRESHOLD:
		wetness = Wetness.HEAVY_WET
	elif _wetness_value >= LIGHT_WET_THRESHOLD:
		wetness = Wetness.LIGHT_WET
	else:
		wetness = Wetness.DRY


func _apply_wetness_shader() -> void:
	var material: = ball_sprite.material as ShaderMaterial

	match wetness:
		Wetness.DRY:
			material.set_shader_parameter("palette_enabled", false)

		Wetness.LIGHT_WET:
			material.set_shader_parameter("palette_enabled", true)
			material.set_shader_parameter("white_color", LIGHT_WET_WHITE)
			material.set_shader_parameter("black_color", LIGHT_WET_BLACK)
			material.set_shader_parameter("red_color", LIGHT_WET_RED)

		Wetness.HEAVY_WET:
			material.set_shader_parameter("palette_enabled", true)
			material.set_shader_parameter("white_color", HEAVY_WET_WHITE)
			material.set_shader_parameter("black_color", HEAVY_WET_BLACK)
			material.set_shader_parameter("red_color", HEAVY_WET_RED)


func _on_ball_z_movement_landed() -> void:
	if stationary_flick_active:
		stationary_flick_active = false
	ball_horizontal_movement.apply_landing_decay(current_ground_type, wetness)
