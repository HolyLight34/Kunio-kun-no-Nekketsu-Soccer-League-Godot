class_name PlayerActionBusyState
extends PlayerGroupState

## 【HFSM 父状态：出招硬直 / 动作执行中】
## 包含子状态：Kick / Pass / Tackle / Brake / Dash / StationaryFlick / MovingFlick / ...
## 职责：默认不响应任何玩家按键（handle_command 直接返回 false）。
##
## 【学习提示】
## 以后如果要做“原地挑球中途按 A 打断进 $0D 顶球”，
## 只需要在 StationaryFlick 自己的脚本里重写 handle_command(ctx) 即可！
## 因为事件冒泡先问叶状态，叶状态返回 true 就能直接切走，完全不用改这个父状态。
