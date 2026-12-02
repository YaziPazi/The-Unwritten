class_name ContactShadow
extends Node2D
## A 2-row contact shadow under a character's feet, in 3x blocks: colour (12,6,8) at 70 %.
## The node sits on the feet point; `width` is in native (character) pixels.

const COLOUR := Color8(12, 6, 8, 179)

var width := 12


func _init(w := 12) -> void:
	width = w
	z_index = -1


func _draw() -> void:
	var s := Room.S
	# Row 1 (the feet row) full width, row 2 just below it 4 px narrower: a flat ellipse.
	var half := width >> 1
	draw_rect(Rect2(-half * s, -s, width * s, s), COLOUR)
	draw_rect(Rect2((2 - half) * s, 0, (width - 4) * s, s), COLOUR)
