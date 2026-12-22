extends PlayerState

const BICYCLE_JUMP_SPEED: float = 80.0
const NO_BALL_RELEASE_TICK := 10        # 无球倒钩 $32：步 10（完全倒立出脚 frame 56）统一射出或开窗
const WITH_BALL_RELEASE_TICK := 9       # 持球倒钩 $46：步 9 ($F0,$05) 射门出球

var _has_ball: bool = false


func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	_has_ball = player.carried_ball != null
	h_move.stop_immediately()
	z_move.jump(BICYCLE_JUMP_SPEED)

	if _has_ball:
		play_anim(&"bicycle_kick_with_ball")
		player.carried_ball.receive_bicycle_kick_flick()
	else:
		play_anim(&"bicycle_kick")


func logic_tick() -> void:
	# 提前落地：立刻打断切 LAND（还原 FC $8750/$8768）
	if not player.is_in_air():
		request_state(Types.PlayerStateType.LAND)
		return

	if _has_ball:
		if state_tick == WITH_BALL_RELEASE_TICK and player.carried_ball != null:
			player.carried_ball.receive_kick(_create_kick_data())
	else:
		if state_tick == NO_BALL_RELEASE_TICK:
			if player.carried_ball != null:
				# 前段（步 3~9）已吸住球，到步 10 倒立瞬间抽射出去
				player.carried_ball.receive_kick(_create_kick_data())
			else:
				# 前段未碰到球，步 10~12 撞入即当帧射出
				player.set_pending_ball_launch(_create_kick_data())
				pass

	if is_anim_finished():
		var next_state := Types.PlayerStateType.AIR_RECOVER if player.is_in_air() else Types.PlayerStateType.IDLE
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
