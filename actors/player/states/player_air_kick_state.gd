extends PlayerState


func enter(_data) -> void:
	step_anim.play(default_anim)
	player.player_z_movement.jump(1.5)


func logic_tick() -> void:
	# 提前落地：立刻打断切 LAND（还原 FC $8768）
	if not player.is_in_air():
		request_state(Types.PlayerStateType.LAND)
		return

	# 空中播完攻击段：切回 JUMP 普通下落（不再带攻击判定）
	if step_anim.is_finished():
		request_state(Types.PlayerStateType.AIR_RECOVER)
