class_name InputFrame
extends RefCounted

enum PadButton {
	UP,
	DOWN,
	LEFT,
	RIGHT,
	A,
	B,
}

var held_buttons: Array[PadButton] = []
var pressed_events: Array[PadButton] = []
