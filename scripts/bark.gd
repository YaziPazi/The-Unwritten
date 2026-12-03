class_name Bark
extends Node2D
## One short line floating over a character (no box, no control loss): types out in the UI font at 2x
## with a dark outline, holds, then steps away. Add it to a room at a native point (its bottom centre).
## `follow` (optional, anything with `feet`) keeps it over a moving speaker's head.

const TEXT := Color("f2e6c8")
const OUTLINE := Color("120c16")
const CPS := 30.0
const HOLD := 1.6
const FADE_STEPS := 4
const WRAP := 110

var text := ""
var at := Vector2.ZERO  # native px, bottom centre of the text
var follow: Node2D
var follow_offset := Vector2(0, -36)

var _t := 0.0
var _rows: Array[String] = []


func _init(line := "", native_at := Vector2.ZERO) -> void:
	text = line
	at = native_at
	z_index = 50


func _ready() -> void:
	_rows = PixelText.wrap_rows(text, WRAP)
	_place()


func _place() -> void:
	if follow != null and is_instance_valid(follow):
		at = follow.feet + follow_offset
	position = at.round() * Room.S  # on the room's 3 px grid, so it lands on whole screen px at any camera scale


func _process(delta: float) -> void:
	_t += delta
	_place()
	if _t > text.length() / CPS + HOLD + FADE_STEPS * 0.06:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var shown := int(_t * CPS)
	var over := _t - text.length() / CPS - HOLD
	var a := 1.0 if over <= 0.0 else clampf(1.0 - ceilf(over / 0.06) / FADE_STEPS, 0.0, 1.0)
	# UI pixels (2 screen px), cancelling the room's own scale (2/3 when the room is zoomed out)
	var k := get_global_transform_with_canvas().get_scale().x
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2) / (k if k > 0.0 else 1.0))
	var y := -11.0 * _rows.size()
	for row in _rows:
		var part := row.left(maxi(shown, 0))
		shown -= row.length() + 1
		var w := PixelText.width(PixelText.smart(row))
		PixelText.draw(self, Vector2(-floorf(w / 2.0), y), part, Color(TEXT, a), Color(OUTLINE, a))
		y += 11.0
