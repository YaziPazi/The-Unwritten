class_name CutsceneLibrarian
extends Node2D
## The standing Librarian of the opening (film and Moon Roof): whole-pose frames on a 200x150 canvas, feet
## line y 146, drawn at 3x. Frames are single PNGs in art/cutscene/librarian/, listed per sequence in
## film_frames.json (frame names + ms), so the artist can replace any frame by saving a file with the
## same name. A frame may have "<name>_front.png": the fingers that go in front of whatever they hold; it
## is drawn by `front`, a sibling the room puts above Inky.
## The art is drawn facing left with its moonlight already painted in.

signal sequence_finished(seq: String)

const DIR := "res://art/cutscene/librarian/"
const MANIFEST := DIR + "film_frames.json"

var front := Sprite2D.new()  # add it to the room above Inky
var sequence := ""
var frame := 0
var points := {}  # frame name -> {"palm": [x, y], "nib": [x, y] | null, "eye": [x, y]}

var _body := Sprite2D.new()
var _seqs := {}
var _tex := {}
var _t := 0.0
var _loop := false
var _next := ""  # sequence to loop once the current one-shot ends
var _playing := false


func _init() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if data is Dictionary:
		_seqs = data.get("sequences", {})
		points = data.get("points", {})
	for s in _seqs:
		for n in _seqs[s]["frames"]:
			for suffix in ["", "_front"]:
				var path: String = DIR + n + suffix + ".png"
				if not _tex.has(n + suffix) and ResourceLoader.exists(path):
					_tex[n + suffix] = load(path)  # loaded here, not in a draw call (HANDOFF gotcha)
	for s: Sprite2D in [_body, front]:
		s.centered = false
		s.scale = Vector2(Room.S, Room.S)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_body)


## `left_x`: the canvas's left edge in room px (native); the canvas top is the room's top.
func setup(left_x: float) -> void:
	position = Vector2(left_x, 0) * Room.S
	front.position = position


func has_sequence(seq: String) -> bool:
	return _seqs.has(seq)


## Plays a sequence. One-shots hold their last frame, or go on to loop `then`.
func play(seq: String, loop := false, then := "") -> void:
	if not _seqs.has(seq):
		push_warning("CutsceneLibrarian: no sequence '%s'" % seq)
		return
	sequence = seq
	frame = 0
	_t = 0.0
	_loop = loop
	_next = then
	_playing = true
	_show()


## Holds one frame of a sequence (no playback).
func hold(seq: String, index: int) -> void:
	if not _seqs.has(seq):
		return
	sequence = seq
	frame = clampi(index, 0, _seqs[seq]["frames"].size() - 1)
	_playing = false
	_show()


func length(seq: String) -> float:
	var total := 0.0
	for ms in _seqs.get(seq, {}).get("ms", []):
		total += float(ms) / 1000.0
	return total


func frame_name() -> String:
	return _seqs[sequence]["frames"][frame] if _seqs.has(sequence) else ""


## A named point of the current frame ("palm", "nib", "eye") in room px (native); INF if it has none.
func point(which: String) -> Vector2:
	var p = points.get(frame_name(), {}).get(which)
	if p is Array and p.size() == 2:
		return Vector2(p[0], p[1]) + position / Room.S
	return Vector2.INF


func _process(delta: float) -> void:
	if not _playing:
		return
	var ms: Array = _seqs[sequence]["ms"]
	_t += delta * 1000.0
	var changed := false
	while _playing and _t >= float(ms[frame]):
		_t -= float(ms[frame])
		if frame + 1 < ms.size():
			frame += 1
			changed = true
		elif _loop:
			frame = 0
			changed = true
		else:
			_playing = false
			var done := sequence
			if _next != "":
				play(_next, true)
			sequence_finished.emit(done)
			return
	if changed:
		_show()


func _show() -> void:
	var n := frame_name()
	if _tex.has(n):
		_body.texture = _tex[n]
	front.texture = _tex.get(n + "_front")
	front.visible = front.texture != null
