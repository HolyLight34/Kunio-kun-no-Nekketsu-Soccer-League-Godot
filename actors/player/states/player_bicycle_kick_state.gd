extends PlayerState

const BICYCLE_JUMP_SPEED: float = 80.0
const NO_BALL_RELEASE_TIME: float = 0.45   # 原步 10 -> (10-1)*0.05 = 0.45s
const WITH_BALL_RELEASE_TIME: float = 0.40 # 原步 9  -> (9-1)*0.05  = 0.40s（对齐 frame 56）

var _has_ball: bool = false
var _action_triggered: bool = false


func enter(_data) -> void:
	get_tree().paused = true
	_has_ball = player.carried_ball != null
	_action_triggered = false
	h_move.stop_immediately()
	z_move.jump(BICYCLE_JUMP_SPEED)

	if _has_ball:
		play_anim(&"bicycle_kick_with_ball")
		player.carried_ball.receive_bicycle_kick_flick()
	else:
		play_anim(&"bicycle_kick")


func physics_step(_delta: float) -> void:
	# 提前落地：立刻打断切 LAND（还原 FC $8750/$8768）
	if not player.is_in_air():
		request_state(PlayerState.State.LAND)
		return

	if not _action_triggered:
		if _has_ball:
			if state_time >= WITH_BALL_RELEASE_TIME:
				_action_triggered = true
				if player.carried_ball != null:
					player.carried_ball.receive_kick(_create_kick_data())
		else:
			if state_time >= NO_BALL_RELEASE_TIME:
				_action_triggered = true
				if player.carried_ball != null:
					player.carried_ball.receive_kick(_create_kick_data())
				else:
					player.set_pending_ball_launch(_create_kick_data())

	if is_anim_finished():
		var next_state := PlayerState.State.AIR_RECOVER if player.is_in_air() else PlayerState.State.IDLE
		request_state(next_state)


func exit() -> void:
	player.clear_pending_ball_launch()
	# 若提前落地打断且球还停在倒钩挑球态，释放回自由球
	if player.carried_ball != null:
		player.release_ball()


func _create_kick_data() -> BallKickData:
	var data := BallKickData.new()
	data.kick_direction = player.facing_direction
	data.endurance = player.endurance
	data.kicker = player
	return data
