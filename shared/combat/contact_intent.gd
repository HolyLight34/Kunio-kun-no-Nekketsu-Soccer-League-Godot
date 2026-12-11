class_name ContactIntent
extends RefCounted

var attacker: Player
var target: Player
var action: Types.PlayerContactAction


static func create(
	p_attacker: Player,
	p_target: Player,
	p_action: Types.PlayerContactAction
) -> ContactIntent:
	var intent := ContactIntent.new()
	intent.attacker = p_attacker
	intent.target = p_target
	intent.action = p_action
	return intent
