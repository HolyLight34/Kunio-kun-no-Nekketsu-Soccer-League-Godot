class_name PlayerContactHandler
extends Node


@export var player: Player

var _last_action: Types.PlayerContactAction = Types.PlayerContactAction.NONE
var _hit_targets: Array[Player] = []

## Phase 2：只扫描并收集攻击意图，不修改任何人的状态
func collect_intents(out_intents: Array[ContactIntent]) -> void:
	var action := player.get_player_contact_action()
	if action != _last_action:
		_hit_targets.clear()
		_last_action = action

	if action == Types.PlayerContactAction.NONE:
		return

	for target in player.player_contact_box.get_contacting_targets():
		if target is not Player:
			continue

		var target_player := target as Player
		if target_player.team_id == player.team_id:
			continue
		if _hit_targets.has(target_player):
			continue

		out_intents.append(ContactIntent.create(player, target_player, action))


## Phase 3：由裁判洗牌后回调，真正执行命中结算
func apply_contact(target_player: Player, action: Types.PlayerContactAction) -> void:
	if player.get_player_contact_action() != action:
		return
	if _hit_targets.has(target_player):
		return

	_handle_contact(target_player, action)
	_hit_targets.append(target_player)
func _handle_contact(
	target_player: Player,
	action: Types.PlayerContactAction
) -> void:
	match action:
		Types.PlayerContactAction.NORMAL_ATTACK:
			target_player.on_strike(_create_strike_data(2, 8))   # 自伤 0，体力加成 +8

		Types.PlayerContactAction.SPECIAL_ATTACK:
			target_player.on_strike(_create_strike_data(2, 18))  # 自伤 1，体力加成 +18
			player.endurance -= 1

		Types.PlayerContactAction.SLIDE_TACKLE:
			target_player.on_tackled(player.facing_direction)


func _create_strike_data(damage: int, endurance_bonus: int) -> StrikeData:
	var data := StrikeData.new()
	data.attacker = player
	data.attack_direction = player.facing_direction
	data.endurance = player.endurance
	data.endurance_bonus = endurance_bonus
	data.damage = damage
	return data
