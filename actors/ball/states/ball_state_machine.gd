class_name BallStateMachine
extends Node

@export var initial_state: BallState

var current_state: BallState
var _states: Dictionary = {}
var _ball: Ball


func initialize(ball_node: Ball) -> void:
	_ball = ball_node
	_states.clear()
	current_state = null

	for child in get_children():
		if not child is BallState:
			continue
		var state := child as BallState
		state.ball = _ball
		if not state.transition_requested.is_connected(_on_transition_requested):
			state.transition_requested.connect(_on_transition_requested)
		_states[state.ball_state_id] = state

	if initial_state:
		change_state(initial_state.ball_state_id)


func physics_step(delta: float) -> void:
	if current_state == null:
		return
	current_state.state_time += delta
	current_state.physics_step(delta)


func change_state(target_state_id: BallState.State, data: Variant = null) -> void:
	var target: BallState = _states.get(target_state_id)
	assert(target != null, "BallStateMachine: 找不到状态 %d" % target_state_id)
	if target == null or target == current_state:
		return

	var old_name = current_state.name if current_state else "NONE"
	if current_state:
		current_state.exit()

	current_state = target
	current_state.state_time = 0.0
	current_state.enter(data)

	Log.info(Log.Cat.STATE, "%s 状态切换: %s -> %s" % [_ball.name, old_name, current_state.name])


func is_in_state(target_state_id: BallState.State) -> bool:
	return current_state != null and current_state.ball_state_id == target_state_id


func get_current_state_id() -> int:
	return current_state.ball_state_id if current_state else -1


func _on_transition_requested(from: BallState, to: BallState.State, data: Variant) -> void:
	if from != current_state:
		return
	change_state(to, data)
