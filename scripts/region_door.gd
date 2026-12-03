class_name RegionDoor
extends Node2D
## PLACEHOLDER ART (drawn by code): the door to region 1 in the library's right wall. Hidden until it is
## open; then a dark doorway with a cool moonlit glow and a frame in the library's wood tones, drawn in
## 3x3 pixels. Replace with painted art when the environment artist delivers a door.

const WOOD := Color("562716")
const WOOD_LIT := Color("8a4a24")
const WOOD_DARK := Color("361914")
const NIGHT := [Color("0d0b1c"), Color("141230"), Color("1b1a44"), Color("28306a")]
const TRUNK := Color("0a1216")
const GROUND := Color("12201c")

var zone: Rect2
var is_open := false
var _step := 6


func _init(r: Rect2, open_now: bool) -> void:
	zone = r
	is_open = open_now
	_step = 6 if open_now else 0


## Steps the doorway in (6 steps).
func open() -> void:
	if is_open:
		return
	is_open = true
	for i in range(1, 7):
		await get_tree().create_timer(0.08).timeout
		_step = i
		queue_redraw()


func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * Room.S, y * Room.S, w * Room.S, h * Room.S), Color(c, c.a * _step / 6.0))


func _draw() -> void:
	if _step == 0:
		return
	var x0 := zone.position.x + 2
	var y0 := zone.position.y + 6
	var w := zone.size.x - 4
	var h := zone.size.y - 6
	# The frame: an arched doorway in the library's wood, lit on its left and top edges.
	_px(x0 - 2, y0, w + 4, h, WOOD_DARK)
	_px(x0 - 1, y0 - 2, w + 2, 2, WOOD_DARK)
	_px(x0 - 1, y0 + 1, w + 2, h - 1, WOOD)
	_px(x0, y0 - 1, w, 2, WOOD)
	_px(x0 - 1, y0 + 2, 1, h - 2, WOOD_LIT)
	_px(x0 + 1, y0 - 1, w - 2, 1, WOOD_LIT)
	# The night outside, darkest at the top; the bands meet in a checker row so they do not read as stripes.
	var bands := NIGHT.size()
	for yy in int(h) - 1:
		var k := float(yy) / (h - 1.0) * (bands - 1)
		for xx in int(w):
			var arch := (yy == 0 and (xx < 2 or xx >= w - 2)) or (yy == 1 and (xx < 1 or xx >= w - 1))
			if arch:
				continue
			var i := int(k)
			if k - i > 0.6 and (xx + yy) % 2 == 0:
				i += 1
			_px(x0 + xx, y0 + 1 + yy, 1, 1, NIGHT[mini(i, bands - 1)])
	# Two trunks, a low branch, the ground and the moon far up between them.
	_px(x0 + 2, y0 + 8, 3, h - 8, TRUNK)
	_px(x0 + 1, y0 + h - 6, 5, 6, TRUNK)
	_px(x0 + 11, y0 + 3, 2, h - 3, TRUNK)
	_px(x0 + 5, y0 + 14, 4, 1, TRUNK)
	_px(x0 + 8, y0 + 13, 2, 1, TRUNK)
	_px(x0, y0 + h - 3, w, 3, GROUND)
	_px(x0 + 6, y0 + h - 4, 4, 1, GROUND)
	_px(x0 + 7, y0 + 5, 2, 2, Color("e4ebff"))
	_px(x0 + 8, y0 + 5, 1, 1, Color("a9b8f2"))
	# Cool light spilling onto the library floor.
	for i in 3:
		_px(x0 - 3 - i * 2, zone.end.y + 1 + i, w + 2 + i * 2, 1, Color(NIGHT[3], 0.22 - i * 0.06))
