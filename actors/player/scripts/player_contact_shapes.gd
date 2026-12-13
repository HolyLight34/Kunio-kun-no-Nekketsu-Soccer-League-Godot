class_name PlayerContactShapes
extends RefCounted


## 动画名 -> { 逻辑帧号(从 1 开始): BallContactBox shape_id }
## 未列出的帧号自动保持上一个关键帧的 shape_id；-1 表示关闭检测框。
const BALL_SHAPES: Dictionary = {
	# 基础移动
	&"idle": { 1: 1 },
	&"walk": { 1: 1 },
	&"run": { 1: 1 },
	&"dash": { 1: 1 },
	&"brake": { 1: 21 },
	&"jump": { 1: 19 },
	&"land": { 1: 1 },
	&"order": { 1: 1 },

	# 踢球 / 传球 / 挑球 / 倒钩
	&"kick": { 1: 5, 4: 6, 5: 7 },
	&"kick_with_ball": { 1: -1, 5: 6, 7: 7 },
	&"air_kick": { 1: -1, 3: 5, 6: 6, 7: 7 },       # $33：步1~2关，步3~5用5，步6用6，步7~13用7
	&"air_kick_with_ball": { 1: -1 },                # $37：持球空中踢全程关闭，到帧直接出球
	&"pass": { 1: 22, 5: 23 },
	&"pass_with_ball": { 1: -1, 5: 23 },
	&"air_header": { 1: -1, 2: 8, 9: 9 },            # $34/$35：步1关，步2~8用8，步9~12用9
	&"air_header_with_ball": { 1: -1 },              # $3A：持球高位空中头传全程 -1
	&"air_pass_with_ball": { 1: -1 },                # $39：持球低位空中脚传全程 -1
	&"flying_kick": { 1: -1, 12: 1 },
	&"bicycle_kick": { 1: -1, 3: 10, 7: 11, 8: 12, 10: 13, 12: 14, 13: -1 }, # $32 ($40)
	&"bicycle_kick_with_ball": { 1: -1 },
	&"stationary_flick": { 1: 1 },
	&"moving_flick": { 1: -1 },

	# 进攻 / 铲球 / 必杀盘带
	&"tackle": { 1: 16 },
	&"elbow_strike": { 1: 15 },
	&"burst_attack": { 1: -1 },
	&"special_dribble1": { 1: -1, 3: 1 },
	&"special_dribble2": { 1: -1, 3: 1 },
	&"diving_header": { 1: 15, 7: 4 },

	# 停球 / 颠球
	&"chest_trap_a": { 1: -1 },
	&"chest_trap_b": { 1: -1 },
	&"juggle_a": { 1: -1 },
	&"juggle_b": { 1: -1 },

	# 受击 / 倒地 / 爬行
	&"hurt_knockback_front": { 1: -1 },
	&"hurt_rebound_front": { 1: -1 },
	&"hurt_back": { 1: -1 },
	&"down_front": { 1: -1 },
	&"down_back": { 1: -1 },
	&"crawl": { 1: 3 },
	&"crawl_horizontal": { 1: 4 },
	&"crawl_roll": { 1: 3 },
}


## 动画名 -> { 逻辑帧号(从 1 开始): PlayerContactBox shape_id }
const PLAYER_SHAPES: Dictionary = {
	# 基础移动
	&"idle": { 1: 1 },
	&"walk": { 1: 1 },
	&"run": { 1: 1 },
	&"dash": { 1: 1 },
	&"brake": { 1: 1 },
	&"jump": { 1: 1 },
	&"land": { 1: 2 },
	&"order": { 1: 1 },

	# 踢球 / 传球 / 挑球 / 倒钩
	&"kick": { 1: 1 },
	&"kick_with_ball": { 1: 1 },
	&"air_kick": { 1: 1 },
	&"air_kick_with_ball": { 1: 1 },
	&"pass": { 1: 1 },
	&"pass_with_ball": { 1: 1 },
	&"air_header": { 1: 1 },
	&"air_header_with_ball": { 1: 1 },
	&"air_pass_with_ball": { 1: 1 },
	&"flying_kick": { 1: -1, 5: 20, 9: -1},
	&"bicycle_kick": { 1: 1 },
	&"bicycle_kick_with_ball": { 1: 1 },
	&"stationary_flick": { 1: 1 },
	&"moving_flick": { 1: 1 },

	# 进攻 / 铲球 / 必杀盘带
	&"tackle": { 1: 16 },
	&"elbow_strike": { 1: 15 },
	&"burst_attack": { 1: 15 },
	&"special_dribble1": { 1: 1 },
	&"special_dribble2": { 1: 1 },
	&"diving_header": { 1: 15, 7: 4 },

	# 停球 / 颠球
	&"chest_trap_a": { 1: 1 },
	&"chest_trap_b": { 1: 1 },
	&"juggle_a": { 1: -1 },
	&"juggle_b": { 1: -1 },

	# 受击 / 倒地 / 爬行
	&"hurt_knockback_front": { 1: -1 },
	&"hurt_rebound_front": { 1: -1 },
	&"hurt_back": { 1: -1 },
	&"down_front": { 1: -1 },
	&"down_back": { 1: -1 },
	&"crawl": { 1: 3 },
	&"crawl_horizontal": { 1: 4 },
	&"crawl_roll": { 1: 3 },
}


static func get_ball_shape(anim_name: StringName, tick: int) -> int:
	return _sample(BALL_SHAPES, anim_name, tick, 1)


static func get_player_shape(anim_name: StringName, tick: int) -> int:
	return _sample(PLAYER_SHAPES, anim_name, tick, 1)


static func _sample(
	table: Dictionary,
	anim_name: StringName,
	tick: int,
	fallback: int
) -> int:
	var frames: Dictionary = table.get(anim_name, {})
	if frames.is_empty():
		return fallback

	var best_tick: int = -1
	var result: int = fallback
	for key_tick: int in frames.keys():
		if key_tick <= tick and key_tick > best_tick:
			best_tick = key_tick
			result = frames[key_tick]
	return result
