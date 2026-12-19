class_name MatchHUD
extends Control

@onready var time_label: Label = $BottomBar/MarginContainer/Panels/CenterPanel/VBoxContainer/TimeLabel
@onready var minimap: TextureRect = $BottomBar/MarginContainer/Panels/CenterPanel/VBoxContainer/Minimap
@onready var ball_icon: TextureRect = $BottomBar/MarginContainer/Panels/CenterPanel/VBoxContainer/Minimap/BallIcon
var _remaining_seconds: int = 0
var _team1_score: int = 0
var _team2_score: int = 0
var _showing_score: bool = false
const UI_GOAL_BANNER = preload("uid://dm084jehep27o")
const UI_KICKOFF_BANNER = preload("uid://cad521ev85pon")


func set_match_time(remaining_seconds: int) -> void:
	_remaining_seconds = maxi(0, remaining_seconds)
	if not _showing_score:
		_refresh_top_label()


func set_score(team1_score: int, team2_score: int) -> void:
	_team1_score = team1_score
	_team2_score = team2_score
	if _showing_score:
		_refresh_top_label()


## 手动切换（比如按 Select 键）或由进球/开球自动切。
func set_showing_score(show_score: bool) -> void:
	_showing_score = show_score
	_refresh_top_label()
	if _showing_score:
		_start_score_blink()
	else:
		_stop_score_blink()


func toggle_display_mode() -> void:
	set_showing_score(not _showing_score)

var _blink_tween: Tween = null
@onready var bar_content: MarginContainer = $BottomBar/MarginContainer

@onready var event_banner: TextureRect = $BottomBar/EventBanner


func show_goal_banner() -> void:
	event_banner.texture = UI_GOAL_BANNER
	bar_content.visible = false
	event_banner.visible = true

func show_kickoff_banner() -> void:
	event_banner.texture = UI_KICKOFF_BANNER
	bar_content.visible = false
	event_banner.visible = true
func hide_goal_banner() -> void:
	event_banner.visible = false
	bar_content.visible = true

## 进球后开始闪烁比分（FC 风格硬切，0.15 秒一闪）。
func _start_score_blink() -> void:
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_property(time_label, "modulate:a", 0.0, 0.0).set_delay(0.15)
	_blink_tween.tween_property(time_label, "modulate:a", 1.0, 0.0).set_delay(0.15)


## 停止闪烁并恢复不透明。
func _stop_score_blink() -> void:
	if _blink_tween != null:
		_blink_tween.kill()
		_blink_tween = null
	time_label.modulate.a = 1.0
func _refresh_top_label() -> void:
	if _showing_score:
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		time_label.text = "%d - %d" % [_team1_score, _team2_score]
	else:
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var minutes := int(_remaining_seconds / 60.0)
		var seconds := _remaining_seconds % 60
		time_label.text = "%d:%02d" % [minutes, seconds]

## 根据足球世界坐标，更新小地图里迷你球的位置。
func update_ball_position(ball_pos: Vector3) -> void:
	# 映射到小地图内部绿区（扣除四周 1px 白边：46×22）
	var inner_size := minimap.size - Vector2(2.0, 2.0)
	var ratio_x := clampf(ball_pos.x / float(Field.FIELD_WIDTH), 0.0, 1.0)
	var ratio_y := clampf(ball_pos.y / 352.0, 0.0, 1.0)

	var center := Vector2(1.0, 1.0) + Vector2(ratio_x * inner_size.x, ratio_y * inner_size.y)
	# 用 round() 对齐到整数像素，防止 8×8 小球出现半像素抖动
	ball_icon.position = (center - ball_icon.size * 0.5).round()
