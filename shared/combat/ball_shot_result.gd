
class_name BallShotResult
extends RefCounted


## 根据足球 Z 高度选择的射门计算分支。
enum ShotHeightCategory {
	BELOW_GROUND,
	GROUND,
	LOW_AIR,
	HIGH_AIR,
}


var is_valid: bool = true

## 射门分类。
var height_category: ShotHeightCategory = ShotHeightCategory.GROUND
var shot_mode: Types.ShotMode = Types.ShotMode.NORMAL

## 水平运动。
var direction: Vector2 = Vector2.ZERO
var horizontal_velocity: Vector2 = Vector2.ZERO
var initial_position: Vector2 = Vector2.ZERO

## Z 轴运动（px, px/s）。
var initial_z_height: float = 0.0
var z_velocity: float = 0.0

## 扣除预推进后的持续时间（20Hz 逻辑步）。
var duration_ticks: int = 0

## 攻击参数。
var power: int = 0
## 伤害参数
var damage: int = 5
## 击飞 Z 速度（px/s）
var knockback_z_velocity: float = 80.0
