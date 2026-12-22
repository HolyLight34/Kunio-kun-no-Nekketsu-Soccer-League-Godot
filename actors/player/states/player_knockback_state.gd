extends PlayerState


const KNOCKBACK_SPEED: float = 40.0

func enter(data: KnockbackData) -> void:
	#player.fc_logic_clock.pause()
	var attack_direction = data.attack_direction
	if player.facing_direction != attack_direction:
		play_anim(default_anim)
	else :
		play_anim("hurt_back")
	player.player_z_movement.jump(data.z_velocity)
	var knockback_direction: Vector2
	knockback_direction = _calculate_knockback_direction(
		attack_direction,
		player.input_component.last_input_direction
	)
	player.player_horizontal_movement.set_horizontal_velocity(
		knockback_direction * KNOCKBACK_SPEED
	)
	await player.player_z_movement.landed
	request_state(Types.PlayerStateType.DOWNED,attack_direction)
	
func _calculate_knockback_direction(
	attack_direction: Vector2,
	last_move_direction: Vector2
) -> Vector2:
	var knockback_direction: Vector2

	# 上一次移动方向为斜向
	if (
		last_move_direction.x != 0.0
		and last_move_direction.y != 0.0
	):
		var is_same_horizontal_direction := (
			last_move_direction.x * attack_direction.x > 0.0
		)

		if is_same_horizontal_direction:
			knockback_direction = last_move_direction
		else:
			knockback_direction = -last_move_direction

		return knockback_direction

	# 上一次只进行水平移动
	if last_move_direction.x != 0.0:
		knockback_direction = attack_direction
		return knockback_direction

	# 上一次只进行垂直移动
	if last_move_direction.y != 0.0:
		if attack_direction.x > 0.0:
			knockback_direction = Vector2.UP
		else:
			knockback_direction = Vector2.DOWN

		return knockback_direction
	# 没有上一次移动方向
	knockback_direction = attack_direction
	return knockback_direction
func exit() -> void:
	pass


func physics_step(delta: float) -> void:
	if is_anim_finished():
		request_state(Types.PlayerStateType.LAND)
	pass
func handle_intent(_intent: int) -> void:
	pass
