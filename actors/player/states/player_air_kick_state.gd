extends PlayerState


const AIR_KICK_JUMP_SPEED: float = 30.0

func enter(_data) -> void:
	play_anim(default_anim)
	player.player_z_movement.jump(AIR_KICK_JUMP_SPEED)


func physics_step(delta: float) -> void:
	# 提前落地：立刻打断切 LAND（还原 FC $8768）
	if not player.is_in_air():
		request_state(Types.PlayerStateType.LAND)
		return

	# 空中播完攻击段：切回 JUMP 普通下落（不再带攻击判定）
	if is_anim_finished():
		request_state(Types.PlayerStateType.AIR_RECOVER)
