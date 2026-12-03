class_name LibrarianNpc
extends Node2D
## The Librarian behind their desk, reading: page flip (4 frames), the reading idle (3 s), then a small
## beat (blink, the spectacles slipping, a glance up), idle again; the loop is flip, idle, blink, idle,
## flip, idle, spectacle_slip, idle, flip, idle, glance_up, idle. Timings in librarian_reading_loop.json
## and librarian_reading_beats_v2.json. 136x116 frames, feet on row ground_y.
## glance() makes them look up from the page now (Inky made a noise).
## Drawn at 3x in the warm tint with a lamp-side rim; the desk (library_front.png) covers their legs.

const LOOP: JSON = preload("res://art/characters/librarian/librarian_reading_loop.json")
const BEATS_DATA: JSON = preload("res://art/characters/librarian/librarian_reading_beats_v2.json")
const FLIP := preload("res://art/characters/librarian/librarian_page_flip.png")
const READ := preload("res://art/characters/librarian/librarian_reading_idle.png")
const BEATS := preload("res://art/characters/librarian/librarian_reading_beats_v2.png")
const SHADOW_WIDTH := 30
const ORDER := ["blink", "spectacle_slip", "glance_up"]

var room: Room

var _steps: Array = []  # [texture, frame, ms] for one full loop
var _beat_at := {}  # beat name -> its first step
var _step := 0
var _t := 0.0
var _cell := Vector2i(136, 116)
var _sprite: LitSprite
var _feet := Vector2.ZERO


func setup(feet: Vector2) -> void:
	_feet = feet
	position = feet * Room.S


func _ready() -> void:
	var d: Dictionary = LOOP.data
	_cell = Vector2i(d["cell"][0], d["cell"][1])
	var beats: Dictionary = BEATS_DATA.data["beats"]
	for beat in ORDER:
		for i in d["page_flip_ms"].size():
			_steps.append([FLIP, i, float(d["page_flip_ms"][i])])
		_add_idle(d)
		_beat_at[beat] = _steps.size()
		var b: Dictionary = beats[beat]
		for i in b["frames"].size():
			_steps.append([BEATS, int(b["frames"][i]), float(b["ms"][i])])
		_add_idle(d)
	add_child(ContactShadow.new(SHADOW_WIDTH))
	_sprite = LitSprite.new()
	_sprite.offset = -Vector2(_cell.x / 2.0, float(d["ground_y"]) + 1.0)
	add_child(_sprite)
	room.light_sprite(_sprite, _feet)
	_show()


func _add_idle(d: Dictionary) -> void:
	for i in d["reading_idle_ms"].size():
		_steps.append([READ, i, float(d["reading_idle_ms"][i])])


## Looks up from the page now.
func glance() -> void:
	_step = _beat_at["glance_up"]
	_t = 0.0
	_show()


func _process(delta: float) -> void:
	_t += delta * 1000.0
	while _t >= _steps[_step][2]:
		_t -= _steps[_step][2]
		_step = (_step + 1) % _steps.size()
		_show()


func _show() -> void:
	var s: Array = _steps[_step]
	_sprite.show_frame(s[0], Rect2(int(s[1]) * _cell.x, 0, _cell.x, _cell.y))
