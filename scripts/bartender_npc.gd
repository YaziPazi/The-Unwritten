class_name BartenderNpc
extends Node2D
## The bartender behind the counter: idle south loop from bar_duo_v3_anims.json (8 frames, 130 ms),
## 56x56 cells, pivot (28,53) on his feet. Drawn at 3x in the warm tint; he gets no rim (FRAME.md).
## A 2 native px dark band is drawn where the counter's back edge meets him.

const ANIMS: JSON = preload("res://art/characters/bar_duo/bar_duo_v3_anims.json")
const BASE := "res://art/characters/bar_duo/"
const BAND_COLOUR := Color8(12, 6, 8, 179)
const BAND_HALF_WIDTH := 16  # native px either side of his centre

var counter_y := 0.0  # native y of the counter's back edge
var room: Room

var _frames: Array[Texture2D] = []
var _ms: Array = []
var _frame := 0
var _t := 0.0
var _sprite: LitSprite
var _feet := Vector2.ZERO


func setup(feet: Vector2) -> void:
	_feet = feet
	position = feet * Room.S


func _ready() -> void:
	var data: Dictionary = ANIMS.data["bartender"]
	var anim: Dictionary = data["animations"]["idle_south"]
	for f in anim["frames"]:
		_frames.append(load(BASE + f))
	_ms = anim["ms"]
	var pivot: Array = data["pivot"]
	_sprite = LitSprite.new()
	_sprite.offset = -Vector2(pivot[0], pivot[1])
	add_child(_sprite)
	room.light_sprite(_sprite, _feet, 1.0, false)
	_sprite.show_frame(_frames[0])
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta * 1000.0
	while _t >= float(_ms[_frame]):
		_t -= float(_ms[_frame])
		_frame = (_frame + 1) % _frames.size()
		_sprite.show_frame(_frames[_frame])


func _draw() -> void:
	var s := Room.S
	var y := (counter_y - _feet.y - 2) * s
	draw_rect(Rect2(-BAND_HALF_WIDTH * s, y, BAND_HALF_WIDTH * 2 * s, 2 * s), BAND_COLOUR)
