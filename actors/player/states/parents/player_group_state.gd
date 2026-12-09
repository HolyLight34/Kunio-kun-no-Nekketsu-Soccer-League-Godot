class_name PlayerGroupState
extends PlayerState

## 【HFSM 父状态基类】
## 纯分组/公共逻辑用的父状态，不对应具体的 Types.PlayerStateType 枚举值。
## 重写 get_state_id() 返回 -1，StateMachine 会把它注册为父容器而不占用状态编号。

func get_state_id() -> int:
	return -1
