class_name PlayerForcedHitState
extends PlayerGroupState

## 【HFSM 父状态：受击失控】
## 包含子状态：Rebond / Knockback / Downed
## 职责：进入受击态时自动释放球权，彻底屏蔽所有玩家输入；
##       同时让外部代码可以通过 state_machine.is_in_branch(&"ForcedHit") 判断受击失控态。


func enter(_data) -> void:
	player.release_ball()
