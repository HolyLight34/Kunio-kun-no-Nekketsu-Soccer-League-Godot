class_name BallPlayerContactHandler
extends Node


# ==============================================================================
# 依赖与接触状态
# ==============================================================================

## 负责组装本组件的足球。
var ball: Ball

## 当前与足球保持接触的所有角色。
var _contacting_players: Array[Player] = []


# ==============================================================================
# 初始化
# ==============================================================================

## 由 Ball 统一初始化。
func initialize(owner_ball: Ball) -> void:
	ball = owner_ball


# ==============================================================================
# 接触状态
# ==============================================================================

## 由 HitBox / HurtBox 接触开始信号调用。
func _on_contact_started(target: Node) -> void:
	if target is not Player:
		return
	var player := target as Player
	if not _contacting_players.has(player):
		_contacting_players.append(player)


## 由 HitBox / HurtBox 接触结束信号调用。
func _on_contact_ended(target: Node) -> void:
	if target is not Player:
		return
	_contacting_players.erase(target as Player)


# ==============================================================================
# 逻辑步
# ==============================================================================

## 由统一逻辑步调度器调用。
##
## 遍历当前所有接触中的角色，直到某名角色成功触发交互为止；
## 条件不满足时继续检查下一个重叠角色。
func logic_tick() -> void:
	if _contacting_players.is_empty():
		return

	var receive_type := ball.get_receive_type()
	if receive_type == Ball.ReceiveType.NONE:
		return

	for target_player in _contacting_players.duplicate():
		if _try_handle_player_contact(target_player, receive_type):
			return


# ==============================================================================
# 足球接触处理
# ==============================================================================

func _try_handle_player_contact(
	target_player: Player,
	receive_type: Ball.ReceiveType
) -> bool:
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


func _create_strike_data(
	damage: int
) -> StrikeData:
	var data := StrikeData.new()

	data.attacker = ball.carrier
	data.attack_direction = Vector2.RIGHT
	data.endurance = 255
	data.damage = damage

	return data
