class_name BallAttackData
extends RefCounted

var kicker: Player          # 射门者（不打自己）
var attack_direction: Vector2 # 球的水平方向（LEFT / RIGHT）
var power: int              # 球剩余威力（初始 = 射门威力/体力，每撞一人 -8）
var damage: int             # 普通射门 5 / 必杀 7 / 强必杀 9
var knockback_z_velocity: float = 80.0
