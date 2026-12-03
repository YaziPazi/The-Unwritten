class_name Region1Backdrop
extends Node2D
## PLACEHOLDER ART, drawn by code in 3x3 pixels: the moonlit forest ("forest") and the abandoned ruin
## ("ruin", "hall") behind the region-1 rooms, plus their props (warning board, moon sliver, notice,
## note on a door, scrape marks, reading lamp) and the root tangle that closes a room's east side.
## The environment artist's painted layers replace this node.

const SKY := [Color("0d0b1c"), Color("141230"), Color("1b1a44"), Color("242a5c"), Color("2e3a78")]
const MOON := [Color("e4ebff"), Color("a9b8f2"), Color("6f74c8")]
const TREE := [Color("0a1216"), Color("10201e"), Color("183029")]
const GROUND := [Color("1a2a22"), Color("12201c"), Color("0c1614")]
const STONE := [Color("3a3648"), Color("2a2738"), Color("1c1a28"), Color("121019")]
const WOOD := [Color("8a4a24"), Color("562716"), Color("361914")]
const PAPER := [Color("f6ebc9"), Color("d8c08a"), Color("b79c74")]
const ROOT := [Color("2c2018"), Color("1c1410")]

var theme := "forest"
var size := Vector2(284, 160)
var props: Array = []  # [kind, x]
var gate_x := -1.0  # < 0: no gate
var _gate_step := 6
var _t := 0.0


func _init(room_theme: String, native_size: Vector2) -> void:
	theme = room_theme
	size = native_size


func open_gate() -> void:
	for i in range(5, -1, -1):
		await get_tree().create_timer(0.1).timeout
		_gate_step = i
		queue_redraw()
	gate_x = -1.0


func _process(delta: float) -> void:
	var before := int(_t * 3.0)
	_t += delta
	if int(_t * 3.0) != before:
		queue_redraw()


func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * Room.S, y * Room.S, w * Room.S, h * Room.S), c)


func _draw() -> void:
	var w := size.x
	for i in SKY.size():
		_r(0, i * 24, w, 24 if i < SKY.size() - 1 else 160, SKY[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme) + int(w)
	for i in int(w / 6):
		_r(rng.randi_range(0, int(w)), rng.randi_range(0, 70), 1, 1, MOON[rng.randi_range(1, 2)])
	if theme != "hall":
		_moon(w * 0.62, 18)
	if theme == "forest":
		for layer in 3:
			var x := float(rng.randi_range(0, 20))
			while x < w:
				var tw := rng.randi_range(5, 9) + layer * 3
				var top := rng.randi_range(8, 40) - layer * 8
				_r(x, top, tw, 141 - top, TREE[layer])
				_r(x - tw, top - 6, tw * 3, 14 + layer * 4, TREE[layer])  # canopy
				_r(x - tw + 3, top - 12, tw * 3 - 6, 8, TREE[layer])
				x += rng.randi_range(26, 54) - layer * 6
	else:
		# Broken walls and arches against the sky; the hall has a caved-in roof with the moon far up.
		if theme == "hall":
			_r(0, 0, w, 140, STONE[3])
			_r(70, 0, 80, 46, SKY[2])
			_r(78, 46, 60, 8, SKY[3])
			_moon(112, 16)
			for sx in [12.0, 169.0]:  # the two broken shelf tops (scenery here)
				_r(sx, 104, 32, 36, WOOD[2])
				_r(sx, 104, 32, 2, WOOD[1])
				for k in 5:
					_r(sx + 2 + k * 6, 108, 4, 12, STONE[1 + k % 2])
		var x := 10.0
		while x < w - 20 and theme == "ruin":
			var h := rng.randi_range(50, 96)
			_r(x, 140 - h, 14, h, STONE[2])
			_r(x, 140 - h, 14, 2, STONE[0])
			_r(x + 14, 140 - h + 10, 30, 6, STONE[2])  # a lintel, half fallen
			_r(x + 3, 140 - h + 16, 5, 8, SKY[0])  # a dark window
			x += rng.randi_range(48, 80)
	# Ground.
	_r(0, 140, w, 2, GROUND[0] if theme == "forest" else STONE[0])
	_r(0, 142, w, 18, GROUND[1] if theme == "forest" else STONE[2])
	for i in int(w / 9):
		_r(rng.randi_range(0, int(w)), rng.randi_range(143, 158), rng.randi_range(2, 5), 1,
				GROUND[2] if theme == "forest" else STONE[3])
	for p in props:
		_prop(str(p[0]), float(p[1]))
	if gate_x >= 0.0:
		for i in _gate_step:  # the root tangle, shrinking away when the room is cleared
			var gx := gate_x - 4 + (i % 3) * 4
			_r(gx, 140 - 12 - i * 9, 4, 12 + i * 9, ROOT[i % 2])
			_r(gx - 3, 140 - 20 - i * 7, 10, 3, ROOT[(i + 1) % 2])


func _moon(cx: float, cy: float) -> void:
	for dy in range(-7, 8):
		var half := floorf(sqrt(49.0 - dy * dy))
		_r(cx - half, cy + dy, half * 2, 1, MOON[0] if dy < 2 else MOON[1])
	_r(cx - 1, cy - 7, 1, 9, SKY[2])  # the crack
	_r(cx, cy + 1, 1, 4, SKY[2])
	_r(cx + 9, cy + 5, 2, 2, MOON[1])  # pieces drifting off
	_r(cx + 12, cy + 9, 1, 1, MOON[2])


func _prop(kind: String, x: float) -> void:
	var blink := int(_t * 3.0) % 2
	match kind:
		"board":
			_r(x - 1, 118, 2, 22, WOOD[2])
			_r(x - 10, 106, 20, 14, WOOD[1])
			_r(x - 9, 107, 18, 12, PAPER[2])
			for k in 3:
				_r(x - 7, 109 + k * 3, 12 - k * 3, 1, WOOD[2])
			_r(x + 2, 106, 8, 6, TREE[2])  # ivy
			_r(x + 5, 112, 4, 5, TREE[1])
		"shard":
			_r(x - 8, 136, 16, 4, ROOT[0])
			_r(x - 2, 128, 4, 10, MOON[1])
			_r(x - 1, 124, 2, 6, MOON[blink])
			_r(x - 5, 132 - blink, 1, 1, MOON[0])
			_r(x + 5, 126 + blink, 1, 1, MOON[0])
		"notice":
			_r(x - 9, 100, 18, 40, STONE[1])
			_r(x - 6, 106, 12, 15, PAPER[1])
			for k in 4:
				_r(x - 4, 108 + k * 3, 8, 1, STONE[2])
		"note":
			_r(x - 9, 102, 18, 38, WOOD[2])
			_r(x - 8, 103, 16, 37, WOOD[1])
			_r(x + 4, 122, 2, 2, WOOD[0])
			_r(x - 4, 110, 8, 7, PAPER[0])
			_r(x - 3, 112, 5, 1, STONE[2])
			_r(x - 3, 114, 4, 1, STONE[2])
		"scrapes":
			for k in 4:
				_r(x - 10 + k * 5, 141, 9, 1, STONE[3])
			_r(x - 6, 138, 4, 2, PAPER[1])
			_r(x + 5, 139, 3, 1, PAPER[0])
		"lamp", "lamp_dark":
			_r(x - 3, 138, 6, 2, WOOD[2])
			_r(x - 1, 116, 2, 22, WOOD[1])
			_r(x - 5, 108, 10, 8, Color("e8c66a") if kind == "lamp" else STONE[1])
			_r(x - 4, 109, 8, 6, Color("ffe9a8") if kind == "lamp" else STONE[2])
