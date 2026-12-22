class_name Player
extends CharacterBody2D

# ==============================================================================
# 1. 配置
# ==============================================================================
var soccer_match: SoccerMatch
var fc_logic_clock: FCLogicClock
@export var team_id: Types.Team
@export var player_id: int = 1

@export var endurance: int:
	set(value):
		endurance = max(0, value)

		if is_inside_tree() and has_node("Label"):
			$Label.text = str(endurance)


# ==============================================================================
# 2. 常量
# ==============================================================================

## 当前角色所属队伍的进攻方向。
@export var team_attack_direction: Types.TeamAttackDirection = Types.TeamAttackDirection.RIGHT


func get_team_attack_direction() -> Types.TeamAttackDirection:
	return team_attack_direction
# ==============================================================================
# 3. 节点引用
# ==============================================================================

@onready var state_machine: StateMachine = $Components/StateMachine
@onready var input_component: InputComponent = $Components/InputComponent

@onready var player_horizontal_movement: PlayerHorizontalMovement = (
	$Components/PlayerHorizontalMovement
)

@onready var player_z_movement: PlayerZMovement = (
	$Components/PlayerZMovement
)

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var facing_root: Node2D = $FacingRoot

@onready var entity_position_visual_component: EntityPositionVisualComponent = $Components/EntityPositionVisualComponent

@onready var ball_contact_box: ContactBox = $FacingRoot/BallContactBox

@onready var endurance_label: Label = $Label

@onready var pass_target_detector: PassTargetDetector = $PassTargetDetector

@onready var player_composite_sprite: PlayerCompositeSprite = $VisualRoot/PlayerCompositeSprite

@onready var player_contact_handler: PlayerContactHandler = $Components/PlayerContactHandler
@onready var player_contact_box: ContactBox = $FacingRoot/PlayerContactBox

@export var speed_grade: Types.SpeedGrade = Types.SpeedGrade.B 
# ==============================================================================
# 4. 运行状态
# ==============================================================================

var carried_ball: Ball = null

var ball_possession: Types.BallPossession

var is_stomping_ball: bool = false:
	set(value):
		if is_stomping_ball == value:
			return
		is_stomping_ball = value
		if is_instance_valid(player_z_movement):
			player_z_movement.set_rest_height(13 if value else 0)

var facing_direction := Vector2.LEFT:
	set(value):
		if facing_direction == value:
			return

		facing_direction = value
## 获取角色面朝方向
func get_facing_direction() -> Vector2:
	return facing_direction
# ==============================================================================
# 5. 生命周期 / 初始化
# ==============================================================================
var input_matcher := InputCommandMatcher.new()
func _ready() -> void:
	
	_initialize_components()
	endurance_label.text = str(endurance)
## 60Hz 固定物理帧：推进现代浮点位移与画面同步。
func physics_step(delta: float, ground_type: Types.GroundType) -> void:
	_update_environment(ground_type)
	player_z_movement.physics_step(delta)
	player_horizontal_movement.physics_step(delta)
	sync_visuals()
func reset_to_position(target_pos: Vector2, facing_dir: Vector2) -> void:
	player_horizontal_movement.set_horizontal_position(target_pos)
	player_horizontal_movement.stop_immediately()
	player_z_movement.reset()
	set_facing_direction(facing_dir)
	state_machine.change_state(Types.PlayerStateType.IDLE)
	sync_visuals()
func _initialize_components() -> void:
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	player_horizontal_movement.set_horizontal_position(
		position
	)

	state_machine.initialize(self)

func _physics_process(_delta: float) -> void:
	_update_pass_search_direction()


# ==============================================================================
# 6. Logic Tick
# ==============================================================================
func _update_environment(ground_type: Types.GroundType) -> void:
	player_horizontal_movement.current_ground_type = ground_type
	player_z_movement.current_ground_type = ground_type
const CHEST_TRAP_ALLOWED_STATES := [
	Types.PlayerStateType.IDLE,
	Types.PlayerStateType.WALK,
	Types.PlayerStateType.ORDER,
	Types.PlayerStateType.BRAKE,
	Types.PlayerStateType.LAND,
]

func can_chest_trap() -> bool:
	var current_state_id := state_machine.get_current_state_id()
	return current_state_id in CHEST_TRAP_ALLOWED_STATES
const BALL_RECEIVE_STATES := {
	Ball.ReceiveType.GROUND_FREE: [
		Types.PlayerStateType.IDLE,
		Types.PlayerStateType.WALK,
		Types.PlayerStateType.RUN,
		Types.PlayerStateType.DASH,
		Types.PlayerStateType.JUMP,
		Types.PlayerStateType.TACKLE,
		Types.PlayerStateType.LAND,
		Types.PlayerStateType.BRAKE,
		Types.PlayerStateType.ORDER,
		Types.PlayerStateType.AIR_RECOVER
	],
	Ball.ReceiveType.AIR_FREE: [
		Types.PlayerStateType.IDLE,
		Types.PlayerStateType.WALK,
		Types.PlayerStateType.RUN,
		Types.PlayerStateType.DASH,
		Types.PlayerStateType.JUMP,
		Types.PlayerStateType.LAND,
		Types.PlayerStateType.TACKLE,
		Types.PlayerStateType.BRAKE,
		Types.PlayerStateType.ORDER,
		Types.PlayerStateType.AIR_RECOVER
	],
	Ball.ReceiveType.STATIONARY_FLICK: [
		Types.PlayerStateType.WALK,
		Types.PlayerStateType.RUN,
		Types.PlayerStateType.DASH,
		Types.PlayerStateType.JUMP,
		Types.PlayerStateType.AIR_RECOVER
	],
}

func can_receive_ball(receive_type: Ball.ReceiveType) -> bool:
	var allowed_states: Array = BALL_RECEIVE_STATES.get(receive_type, [])
	var current_state_id := state_machine.get_current_state_id() as Types.PlayerStateType
	return current_state_id in allowed_states
func can_juggle() -> bool:
	return (state_machine.is_in_state(Types.PlayerStateType.RUN)
	or state_machine.is_in_state(Types.PlayerStateType.DASH))


func can_bicycle_kick_capture() -> bool:
	if not state_machine.is_in_state(Types.PlayerStateType.BICYCLE_KICK):
		return false
	return carried_ball == null and state_machine.current_state.state_tick < 10


func on_juggle() -> void:
	state_machine.change_state(Types.PlayerStateType.JUGGLE)
func can_be_hit() -> bool:
	return true
func on_ball_hit(data: BallAttackData) -> void:
	endurance -= data.damage
	state_machine.change_state(
		Types.PlayerStateType.KNOCKBACK,
		KnockbackData.create(data.attack_direction,data.knockback_z_velocity)
	)
func can_stomp_ball() -> bool:
	return player_z_movement.is_falling()
# Player.gd
var _pending_ball_launch: BallLaunchData = null

func set_pending_ball_launch(data: BallLaunchData) -> void:
	_pending_ball_launch = data

func clear_pending_ball_launch() -> void:
	_pending_ball_launch = null

func try_consume_ball_launch() -> BallLaunchData:
	var data := _pending_ball_launch
	_pending_ball_launch = null
	return data
const STEAL_BALL_STATES := [
	Types.PlayerStateType.TACKLE,
]
func get_player_contact_action() -> Types.PlayerContactAction:
	var current_state := state_machine.current_state as PlayerState
	return current_state.player_contact_action
func _sync_contact_shapes() -> void:
	var anim_name := StringName(animation_player.assigned_animation)
	# 
	var tick := maxi(1, state_machine.current_state.state_tick)
	ball_contact_box.shape_id = PlayerContactShapes.get_ball_shape(anim_name, tick)
	player_contact_box.shape_id = PlayerContactShapes.get_player_shape(anim_name, tick)
func can_steal_ball() -> bool:
	var current_state_id := state_machine.get_current_state_id() as Types.PlayerStateType
	return current_state_id in STEAL_BALL_STATES
func on_chest_trap() -> void:
	state_machine.change_state(Types.PlayerStateType.CHEST_TRAP)
var current_command_ctx: PlayerCommandContext = PlayerCommandContext.new()
func _build_command_context() -> PlayerCommandContext:
	var frame := input_component.create_input_frame()
	input_matcher.process_frame(frame)

	var commands := input_matcher.get_recognized_commands()
	var nearest_ally := soccer_match.get_nearest_player_to_ball(self)
	var is_nearest := (nearest_ally == self)

	return PlayerCommandContext.create(
		commands,
		frame.input_direction,
		ball_possession,
		facing_direction,
		is_nearest
	)
func sync_visuals() -> void:
	entity_position_visual_component.set_shadow_visible(is_in_air())
	entity_position_visual_component.update_position(
		get_logical_position(),
		get_z_height()
	)
func collect_contact_intents(out_intents: Array[ContactIntent]) -> void:
	player_contact_handler.collect_intents(out_intents)
func tick_simulation(ground_type: Types.GroundType) -> void:
	_update_environment(ground_type)
	current_command_ctx = _build_command_context()
	state_machine.dispatch_command(current_command_ctx)
	state_machine.logic_tick()
	_update_facing(current_command_ctx.input_direction.x)
	_sync_contact_shapes()
	sync_visuals()  # 把最新逻辑 XY 同步到 Player.position，保证 Phase 2 的 ContactBox 坐标是最新的！




# ==============================================================================
# 7. 基础查询
# ==============================================================================

func get_logical_position() -> Vector2:
	return player_horizontal_movement.get_horizontal_position()


func get_z_height() -> float:
	return player_z_movement.get_z_height()


func get_z_velocity() -> float:
	return player_z_movement.get_z_velocity()
func get_player_velocity() -> Vector3:
	return Vector3(
		get_horizontal_velocity().x,
		get_horizontal_velocity().y,
		get_z_velocity()
	)
func get_player_position() -> Vector3:
	return Vector3(
		get_logical_position().x,
		get_logical_position().y,
		get_z_height()
	)

func get_horizontal_velocity() -> Vector2:
	return player_horizontal_movement.get_horizontal_velocity()

func get_horizontal_position_integer() -> Vector2:
	return player_horizontal_movement.get_horizontal_position_integer()
func get_z_height_integer() -> int:
	return player_z_movement.get_z_height_integer()


func is_in_air() -> bool:
	return player_z_movement.is_in_air


# ==============================================================================
# 8. 朝向
# ==============================================================================

func _update_facing(
	move_input_x: float
) -> void:
	if move_input_x == 0.0:
		return

	var current_state := (
		state_machine.current_state as EntityState
	)

	if current_state == null:
		return

	if (
		current_state.facing_mode
		== PlayerState.FacingMode.LOCK
	):
		return

	var new_facing := (
		Vector2.RIGHT
		if move_input_x > 0.0
		else Vector2.LEFT
	)

	set_facing_direction(new_facing)
func _update_facing_root() -> void:
	if facing_direction.x < 0:
		facing_root.scale.x = 1.0

	elif facing_direction.x > 0:
		facing_root.scale.x = -1.0
## 泥坑边缘拦截：拉回上一步的 XY 位置并抬腿 +2 像素。
func pull_back_from_swamp_edge(prev_pos: Vector2) -> void:
	player_horizontal_movement.set_horizontal_position(prev_pos)
	player_z_movement.pull_up_from_swamp(2.0)

	# 顺手刷新一次视觉位置，防止拉回那一帧画面闪出泥坑外
	entity_position_visual_component.update_position(
		player_horizontal_movement.get_horizontal_position(),
		player_z_movement.get_z_height()
	)
func set_facing_direction(new_facing: Vector2) -> void:
	if new_facing == facing_direction:
		return

	facing_direction = new_facing

	# 更新视觉朝向
	entity_position_visual_component.set_facing_direction(
		facing_direction
	)

	# 更新方向相关检测区域
	_update_facing_root()
## 角色接球时面向足球。
func _face_ball() -> void:
	var player_x := get_logical_position().x
	var ball_x := carried_ball.get_logical_position().x

	if ball_x < player_x:
		set_facing_direction(Vector2.LEFT)
	elif ball_x > player_x:
		set_facing_direction(Vector2.RIGHT)


# ==============================================================================
# 10. 球权
# ==============================================================================

func _on_ball_possession_changed(source_ball: Ball, new_carrier: Player) -> void:
	carried_ball = null
	if new_carrier == null:
		ball_possession = Types.BallPossession.NONE
	elif new_carrier == self:
		carried_ball = source_ball
		ball_possession = Types.BallPossession.MYSELF
	elif new_carrier.team_id == team_id:
		ball_possession = Types.BallPossession.TEAMMATE
	else:
		ball_possession = Types.BallPossession.OPPONENT


func _on_ball_stomp_changed(new_stomper: Player) -> void:
	is_stomping_ball = (new_stomper == self)


func release_ball() -> void:
	if carried_ball == null:
		return

	if carried_ball.carrier != self:
		return

	carried_ball.release_from_carrier()


# ==============================================================================
# 11. 足球接触
# ==============================================================================

# ==============================================================================
# 12. 足球 Shot 控制
# ==============================================================================

func _process_ball_control() -> void:
	if carried_ball == null:
		return

	if not carried_ball.can_receive_y_control():
		return

	var move_direction := (
		input_component.get_input_direction()
	)

	carried_ball.apply_y_control(
		signi(int(move_direction.y))
	)


# ==============================================================================
# 13. 传球目标搜索
# ==============================================================================

func _update_pass_search_direction() -> void:

	if input_component.input_direction != Vector2.ZERO:
		pass_target_detector.set_search_direction(
			input_component.input_direction
		)
	else:
		pass_target_detector.set_search_direction(
			facing_direction
		)
	




# ==============================================================================
# 17. Strike 处理
# ==============================================================================

func on_tackled(attack_direction: Vector2) -> void:
	if not (state_machine.is_in_state(Types.PlayerStateType.RUN) 
	or state_machine.is_in_state(Types.PlayerStateType.DASH)
	):
		return
	state_machine.change_state(Types.PlayerStateType.REBOUND, attack_direction)
func on_strike(data: StrikeData) -> void:
	if data.endurance + data.endurance_bonus >= endurance:
		state_machine.change_state(
			Types.PlayerStateType.KNOCKBACK,
			KnockbackData.create(data.attack_direction)
		)
	else:
		state_machine.change_state(
			Types.PlayerStateType.REBOUND,
			data.attack_direction
		)
		data.attacker.on_rebound()

	endurance -= data.damage
# ==============================================================================
# Ball_Attack 处理
# ==============================================================================
func _resolve_ball_attack(
	data: BallAttackData
) -> void:
	endurance -= data.damage
	state_machine.change_state(
			Types.PlayerStateType.KNOCKBACK,
			data.attack_direction
		)
# ==============================================================================
# 18. 外部受伤结果接口
# ==============================================================================
## 让当前角色执行反弹。
##
## 反弹方向由角色自身当前朝向决定，
## 调用方不需要知道具体反弹方向规则。
func on_rebound() -> void:
	state_machine.change_state(
		Types.PlayerStateType.REBOUND,
		-facing_direction
	)
