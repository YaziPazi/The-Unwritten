class_name LampGlow
extends Node2D
## A soft emissive glow around a room's lamps, candles and lanterns, kept pixel-art: each halo is three
## rings drawn in whole room pixels (3x3 screen px), added on top of everything (additive blend), so the
## art underneath is only brightened, never blurred or changed. Each flame flickers slightly, stepped at
## 8 updates/s like the rest of the animation; lamps and lanterns flicker less than open candles.
## Glows are [x, y, radius, kind] in native px; kind is "candle" or "lamp".

const COLOUR := Color(1.0, 0.72, 0.4)
const BANDS := [[0.45, 0.16], [0.72, 0.085], [1.0, 0.04]]  # [fraction of the radius, strength]
const STEP := 1.0 / 8.0
const FLICKER := {"candle": 0.18, "lamp": 0.06}  # how far the strength may dip

var _glows: Array = []  # [centre, radius, kind, strength]
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _init(glows: Array) -> void:
	z_index = 20  # above the characters and props, below the UI layers
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	for g in glows:
		_glows.append([Vector2(g[0], g[1]), float(g[2]), g[3], 1.0])


func _process(delta: float) -> void:
	_t += delta
	if _t < STEP:
		return
	_t = fmod(_t, STEP)
	for g in _glows:
		g[3] = 1.0 - _rng.randf() * float(FLICKER[g[2]])
	queue_redraw()


func _draw() -> void:
	var s := Room.S
	for g in _glows:
		var c: Vector2 = g[0]
		var r: float = g[1]
		var ri := int(ceilf(r))
		for dy in range(-ri, ri + 1):
			for dx in range(-ri, ri + 1):
				var d := Vector2(dx, dy).length() / r
				if d > 1.0:
					continue
				var a := 0.0
				for b in BANDS:  # the innermost band the pixel falls in wins
					if d <= b[0]:
						a = b[1]
						break
				draw_rect(Rect2((c.x + dx) * s, (c.y + dy) * s, s, s), Color(COLOUR, a * float(g[3])))
