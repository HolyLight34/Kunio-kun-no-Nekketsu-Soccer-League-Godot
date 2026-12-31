class_name PlayerController
extends Node


## 正常比赛帧：为指定球员生成本帧指令快照。
func build_command_context(_player: Player, _delta: float) -> PlayerCommandContext:
	return PlayerCommandContext.new()


## 开球等待帧：只放行开球白名单（A/B + UP/DOWN）；未触发时返回空指令。
func build_kickoff_command_context(_player: Player) -> PlayerCommandContext:
	return PlayerCommandContext.new()
