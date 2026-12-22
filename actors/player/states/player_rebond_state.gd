extends PlayerState


const REBOUND_SPEED: float = 120.0

func enter(attack_direction: Vector2) -> void:
	#player.fc_logic_clock.pause()
	player.player_horizontal_movement.set_horizontal_velocity(attack_direction * REBOUND_SPEED)

	if _is_hit_from_front(attack_direction):
		play_anim(default_anim)
	else:
		play_anim("hurt_back")

	pass
func _is_hit_from_front(attack_direction) -> bool:
	return player.facing_direction != attack_direction
func exit() -> void:
	pass

func physics_step(delta: float) -> void:
	h_move.decelerate(Types.PlayerDecelMode.MODE_5, delta)
	if is_anim_finished():
		request_state(Types.PlayerStateType.IDLE)
