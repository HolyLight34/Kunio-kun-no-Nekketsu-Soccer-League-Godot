class_name PlayerContactHandler
extends Node


@export var player: Player
var _action_window_active: bool = false
var current_action: Types.PlayerContactAction
var _hit_targets: Array[Player] = []


func initialize(owner_player: Player) -> void:
	player = owner_player


func open_action_window(action: Types.PlayerContactAction) -> void:
	current_action = action
	_action_window_active = true
	_hit_targets.clear()


func close_action_window() -> void:
	_action_window_active = false
	_hit_targets.clear()


func logic_tick() -> void:
	if not _action_window_active:
		return

	for target in player.player_contact_box.get_contacting_targets():
		if target is not Player:
			continue
		var target_player := target as Player
		if _hit_targets.has(target_player):
			continue
		_handle_contact(target_player)
		_hit_targets.append(target_player)


func _handle_contact(target_player: Player) -> void:
	match current_action:
		Types.PlayerContactAction.NORMAL_ATTACK:
			target_player.resolve_strike(_create_strike_data(2))
		Types.PlayerContactAction.SPECIAL_ATTACK:
			target_player.resolve_special_attack(_create_strike_data(2))
			player.endurance -= 1
		Types.PlayerContactAction.TEAM_UP:
			pass
		Types.PlayerContactAction.SLIDE_TACKLE:
			#target_player.resolve_tackle(_create_tackle_data())
			pass


func _create_strike_data(damage: int) -> StrikeData:
	var data := StrikeData.new()
	data.attacker = player
	data.attack_direction = player.facing_direction
	data.endurance = player.endurance
	data.damage = damage
	return data


#func _create_tackle_data() -> TackleData:
	#var data := TackleData.new()
	#data.attacker = player
	#data.attack_direction = player.facing_direction
	#return data
