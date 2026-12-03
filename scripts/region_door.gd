class_name RegionDoor
extends Node2D
## PLACEHOLDER ART (drawn by code): the door to region 1 in the library's right wall. Hidden until it is
## open; then a dark doorway with a cool moonlit glow and a frame in the library's wood tones, drawn in
## 3x3 pixels. Replace with painted art when the environment artist delivers a door.

const WOOD := Color("562716")
const WOOD_LIT := Color("8a4a24")
const WOOD_DARK := Color("361914")
const NIGHT := [Color("14122a"), Color("1e2148"), Color("2e3a78"), Color("46599a")]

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


func _draw() -> void:
	if _step == 0:
		return
	var a := _step / 6.0
	var s := Room.S
	var r := Rect2(zone.position.x + 2, zone.position.y + 6, zone.size.x - 4, zone.size.y - 6)
	draw_rect(Rect2((r.position - Vector2(2, 2)) * s, (r.size + Vector2(4, 2)) * s), Color(WOOD_DARK, a))
	draw_rect(Rect2((r.position - Vector2(1, 1)) * s, (r.size + Vector2(2, 1)) * s), Color(WOOD, a))
	draw_rect(Rect2((r.position - Vector2(1, 1)) * s, Vector2(1, r.size.y + 1) * s), Color(WOOD_LIT, a))
	draw_rect(Rect2((r.position - Vector2(1, 1)) * s, Vector2(r.size.x + 2, 1) * s), Color(WOOD_LIT, a))
	# The night outside: bands getting lighter toward the ground, a few leaf-dark pixels.
	var bands := NIGHT.size()
	for i in bands:
		var y0 := r.position.y + floorf(r.size.y * i / bands)
		var y1 := r.position.y + floorf(r.size.y * (i + 1) / bands)
		draw_rect(Rect2(Vector2(r.position.x, y0) * s, Vector2(r.size.x, y1 - y0) * s), Color(NIGHT[i], a))
	for p in [Vector2(2, 30), Vector2(3, 31), Vector2(9, 33), Vector2(11, 28), Vector2(12, 29), Vector2(6, 36)]:
		draw_rect(Rect2((r.position + p) * s, Vector2(s, s)), Color(NIGHT[0], a))
	draw_rect(Rect2((r.position + Vector2(10, 6)) * s, Vector2(2, 2) * s), Color("e4ebff", a))  # the moon, far up
