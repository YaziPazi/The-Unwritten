class_name FloatingBooks
extends Node2D
## The library's floating books, cut out of the backgrounds by
## art/rooms/library_v2/source/cut_floating_books.gd. Each one hovers up and down by 1 native px on its
## own period and phase, stepped at 8 updates/s like the rest of the game's animation.
## Add it right after the room background so the characters and the desk stay in front.

const DATA: JSON = preload("res://art/rooms/library_v2/floating_books/floating_books.json")
const DIR := "res://art/rooms/library_v2/floating_books/"
const STEP := 1.0 / 8.0
const PERIOD_MIN := 2.4  # seconds for one full up-and-down
const PERIOD_MAX := 3.4

var _books: Array = []  # [sprite, period, phase, base_y]
var _t := 0.0
var _shown_t := -1.0


func _init(room: String) -> void:
	var list: Array = DATA.data["rooms"].get(room, [])
	for i in list.size():
		var b: Dictionary = list[i]
		var s := Sprite2D.new()
		s.texture = load(DIR + b["file"])
		s.centered = false
		s.scale = Vector2(Room.S, Room.S)
		s.position = Vector2(b["native_pos"][0], b["native_pos"][1]) * Room.S
		add_child(s)
		# Spread periods and phases evenly so neighbouring books never move together.
		var k := float(i) / maxf(list.size(), 1.0)
		var period := lerpf(PERIOD_MIN, PERIOD_MAX, fmod(k * 2.618, 1.0))
		_books.append([s, period, k * TAU, s.position.y])


func _process(delta: float) -> void:
	_t += delta
	var stepped := floorf(_t / STEP) * STEP
	if stepped == _shown_t:
		return
	_shown_t = stepped
	for b in _books:
		var lift := roundf(sin(TAU * stepped / float(b[1]) + float(b[2])))  # -1, 0 or 1 native px
		b[0].position.y = float(b[3]) - lift * Room.S
