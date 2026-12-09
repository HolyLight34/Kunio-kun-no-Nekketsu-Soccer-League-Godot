class_name PlayerForcedHitState
extends PlayerGroupState

## 【HFSM 父状态：受击失控】
## 包含子状态：Rebond / Knockback / Downed
## 职责：彻底屏蔽所有玩家输入；同时让外部代码可以通过
##       state_machine.is_in_branch(&"ForcedHit") 一句话判断“角色当前是否处于受击失控态”。
