class_name PlaceholderFoe
extends Node2D
## PLACEHOLDER enemy (code-drawn, no AI, never hurts Inky) so the first mission can be played end to
## end before the combat build is merged: it takes `hp` hits from the room's attack and falls apart.
## kind "dogear": a folded page on two corner-feet. kind "overdue": the book heap (phase 2 at half hp
## shows the small glowing book in its chest). The combat programmer's real enemies replace this; the
## room only needs `feet`, `alive`, `hit()` and the signals.

signal defeated
signal phase2
signal low

const PAPER := [Color("f6ebc9"), Color("d8c08a"), Color("b79c74"), Color("94806c")]
const COVER := [Color("562716"), Color("472417"), Color("361914")]
const OUTLINE := Color("1c1418")
const MOON := [Color("e4ebff"), Color("a9b8f2"), Color("6f74c8")]

var kind := "dogear"
var feet := Vector2.ZERO  # native px
var hp := 3
var max_hp := 3
var alive := true
var reach := 14.0  # half-width of what a hit can reach

var _flash := 0.0
var _t := 0.0
var _die := -1.0
var _in_phase2 := false
var _low := false
var _awake := false


func _init(foe_kind := "dogear", at := Vector2.ZERO, hits := 3) -> void:
	kind = foe_kind
	feet = at
	hp = hits
	max_hp = hits
	reach = 26.0 if kind == "overdue" else 12.0


func _ready() -> void:
	position = feet * Room.S
	_awake = kind != "overdue"


## The boss heap stacks itself up (the intro).
func wake() -> void:
	_awake = true
	queue_redraw()


## One hit from Inky. `from_x` is where it came from (the knock goes the other way).
func hit(from_x: float) -> void:
	if not alive or not _awake:
		return
	hp -= 1
	_flash = 0.12
	if kind == "dogear":
		feet.x += 3.0 * signf(feet.x - from_x)
		position = feet * Room.S
	if hp <= 0:
		alive = false
		_die = 0.0
		defeated.emit()
	elif kind == "overdue":
		if not _in_phase2 and hp * 2 <= max_hp:
			_in_phase2 = true
			phase2.emit()
		elif not _low and hp * 5 <= max_hp:
			_low = true
			low.emit()


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta, 0.0)
	if _die >= 0.0:
		_die += delta
		if _die > 0.6 and kind == "dogear":
			queue_free()
	queue_redraw()


func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	var s := Room.S
	draw_rect(Rect2(x * s, y * s, w * s, h * s), Color.WHITE if _flash > 0.0 else c)


func _draw() -> void:
	var bob := float(int(_t * 3.0) % 2)  # stepped 1 px breathing
	if kind == "dogear":
		var sink := floorf(maxf(_die, 0.0) * 20.0)  # falls flat when beaten
		var h := maxf(12.0 - sink, 2.0)
		_px(-6, -h - 2 + bob, 12, h, OUTLINE)
		_px(-5, -h - 1 + bob, 10, h - 2, PAPER[0])
		_px(-5, -3 + (bob if h > 4 else 0.0), 10, 1, PAPER[1])
		if h > 6:
			_px(1, -h - 1 + bob, 4, 4, PAPER[2])  # the folded corner
			_px(2, -h + bob, 3, 3, PAPER[1])
			_px(-3, -h + 4 + bob, 1, 2, OUTLINE)  # eyes
			_px(0, -h + 4 + bob, 1, 2, OUTLINE)
			_px(-4, -2, 2, 2, OUTLINE)  # corner-feet
			_px(2, -2, 2, 2, OUTLINE)
		return
	# The Overdue: a hunched heap of swollen books; flat on the floor until it wakes, sagging when beaten.
	var squash := 1.0 if _awake else 0.35
	if _die >= 0.0:
		squash = maxf(1.0 - _die * 1.2, 0.3)
	var rows := [[-22, 44, COVER[2]], [-20, 40, PAPER[3]], [-21, 38, COVER[1]], [-17, 36, PAPER[2]],
			[-18, 32, COVER[0]], [-13, 30, PAPER[1]], [-14, 24, COVER[1]], [-9, 20, PAPER[2]]]
	var y := 0.0
	for i in rows.size():
		var hh := maxf(roundf(6.0 * squash), 2.0)
		y -= hh
		var lean := (bob if i > 3 and _awake and _die < 0.0 else 0.0)
		_px(rows[i][0] - 1 + lean, y - 1, rows[i][1] + 2, hh + 1, OUTLINE)
		_px(rows[i][0] + lean, y, rows[i][1], hh - 1, rows[i][2])
	if _awake and _die < 0.0:
		# The head: an open book, pages flapping like a jaw.
		var jaw := 2.0 + bob * 2.0
		_px(-25, y - 13, 20, 12 + jaw, OUTLINE)
		_px(-24, y - 12, 18, 5, PAPER[0])
		_px(-24, y - 6 + jaw, 18, 4, PAPER[1])
		_px(-21, y - 10, 2, 2, OUTLINE)
		_px(-15, y - 10, 2, 2, OUTLINE)
	if _in_phase2 or _die >= 0.0:
		# The small book in its chest, a splinter of moon in its spine.
		var by := -8.0 if _die > 0.5 else y + 22.0
		var glow: Color = MOON[int(_t * 4.0) % 2] if _die < 0.0 else MOON[2 if int(_t * 1.5) % 2 == 0 else 1]
		_px(-6, by - 1, 12, 9, OUTLINE)
		_px(-5, by, 10, 7, COVER[0])
		_px(-1, by, 2, 7, glow)
