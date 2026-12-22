extends PlayerState
var is_decelerate: bool = true
func enter(_data) -> void:
	#player.fc_logic_clock.pause()
	play_anim(default_anim)
	

func exit() -> void:
	pass


func physics_step(delta: float) -> void:
	if is_decelerate:
		h_move.decelerate(Types.PlayerDecelMode.MODE_1, delta)
	if is_anim_finished():
		if cmd_ctx.input_direction.x != 0:
			play_anim(default_anim)
			return
		request_state(Types.PlayerStateType.CRAWL)
		

const CRAWL_SPEED: float = 80.0

func on_set_move_velocity() -> void:
	player.player_horizontal_movement.set_move_velocity(CRAWL_SPEED, cmd_ctx.input_direction)
	pass
