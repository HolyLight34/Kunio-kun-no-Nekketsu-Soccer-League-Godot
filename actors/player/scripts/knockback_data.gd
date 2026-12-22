class_name KnockbackData
extends RefCounted

var attack_direction: Vector2 = Vector2.RIGHT
var z_velocity: float = 80.0


static func create(direction: Vector2, vz: float = 80.0) -> KnockbackData:
	var data := KnockbackData.new()
	data.attack_direction = direction
	data.z_velocity = vz
	return data
