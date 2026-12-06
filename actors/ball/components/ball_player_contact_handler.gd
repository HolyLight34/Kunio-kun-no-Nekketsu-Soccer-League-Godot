class_name BallPlayerContactHandler
extends Node


const LAUNCHABLE_RECEIVE_TYPES := [
	Ball.ReceiveType.GROUND_FREE,
	Ball.ReceiveType.AIR_FREE,
	Ball.ReceiveType.STATIONARY_FLICK,
]

@export var ball: Ball


func logic_tick() -> void:
	var receive_type := ball.get_receive_type()
	if receive_type == Ball.ReceiveType.NONE:
		return

	for target in ball.player_contact_detector.get_contacting_targets():
		if target is Player and _try_handle_player_contact(target as Player, receive_type):
			return


func _try_handle_player_contact(
	target_player: Player,
	receive_type: Ball.ReceiveType
) -> bool:
	if receive_type in LAUNCHABLE_RECEIVE_TYPES:
		var launch_data := target_player.try_consume_ball_launch()
		if launch_data != null:
			ball.receive_launch(launch_data)
			return true

	match receive_type:
		Ball.ReceiveType.SHOT_HIT:
			if target_player.can_be_hit():
				target_player.on_ball_hit(_create_strike_data(5))
				return true
			return false

		Ball.ReceiveType.CARRIED:
			if target_player.team_id != ball.carrier.team_id and target_player.can_steal_ball():
				ball.receive_ground_pickup(target_player)
				return true
			return false

		Ball.ReceiveType.GROUND_FREE:
			if not target_player.can_receive_ball(receive_type):
				return false
			if target_player.can_stomp_ball():
				ball.receive_stomp(target_player)
				target_player.on_stomp_ball()
				return true
			ball.receive_ground_pickup(target_player)
			return true

		Ball.ReceiveType.STATIONARY_FLICK, Ball.ReceiveType.AIR_FREE:
			if not target_player.can_receive_ball(receive_type):
				return false
			if target_player.can_juggle():
				ball.receive_juggle(target_player)
				target_player.on_juggle()
				return true
			ball.receive_air_catch(target_player)
			if target_player.can_chest_trap():
				target_player.on_chest_trap()
			return true

		_:
			return false


func _create_strike_data(damage: int) -> StrikeData:
	var data := StrikeData.new()
	data.attacker = ball.carrier
	data.attack_direction = Vector2.RIGHT
	data.endurance = 255
	data.damage = damage
	return data
