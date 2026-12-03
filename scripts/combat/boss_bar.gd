class_name BossBar
extends CanvasLayer
## The boss health bar: pixel art at UI scale (320x240 space shown 2x, nearest), bottom centre, with the
## boss's name in the game's font. Frame art: art/combat/hud/boss_bar_frame.png (212x15, a bone rail with
## book-corner caps and a tick at 50 % = the phase marker); the game draws inside its 200x5 trough:
## - the fill (paper colours in phase 1, the moon splinter's colours in phase 2),
## - a pale "damage ghost" that holds for a moment after a hit, then drains in steps,
## - the 50 % notch.
## It inks in when the intro ends (the rail opens from the centre, then the fill sweeps up), and breaks
## apart when the boss dies (the rail falls in pieces). Everything is stepped: no smooth tweens, no fades.

const FRAME := preload("res://art/combat/hud/boss_bar_frame.png")
const W := 212
const H := 15
const TROUGH := Rect2(6, 5, 200, 5)
const POS := Vector2(54, 214)  # top-left of the rail in UI px (centred: (320 - 212) / 2)
const INK := Color8(0x0c, 0x0a, 0x14)
const PAPER := [Color8(0xf6, 0xeb, 0xc9), Color8(0xd8, 0xc0, 0x8a), Color8(0xb7, 0x9c, 0x74)]
const MOON := [Color8(0xe4, 0xeb, 0xff), Color8(0xa9, 0xb8, 0xf2), Color8(0x6f, 0x74, 0xc8)]
const GHOST := Color8(0xfc, 0xf9, 0xf0)
const GHOST_HOLD_F := 28
const GHOST_STEP := 2.0  # px per tick once it drains

enum St { HIDDEN, OPENING, FILLING, SHOWN, BREAKING, GONE }

var title := "Penance"
var pos := POS  # top-left of the rail in UI px; a room may move it (the zoomed-out hall puts it under the floor line)
var name_left := false  # draw the name to the left of the rail instead of above it (keeps it off the fighters)
var state := St.HIDDEN
var frac := 1.0  # health 0..1
var phase := 1
var marker := 0.5

var _shown := 0.0  # px of fill on show
var _ghost := 0.0  # px of the ghost's right edge
var _ghost_wait := 0
var _open := 0  # half-width of the rail on show while it opens
var _t := 0
var _hit_flash := 0
var _pieces: Array = []  # break-apart: {rect, pos, vel}
var _ui: Node2D


func _ready() -> void:
	layer = 21
	_ui = Node2D.new()
	_ui.scale = Vector2(2, 2)
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ui)
	_ui.draw.connect(_draw_ui)


func ink_in() -> void:
	if state != St.HIDDEN:
		return
	state = St.OPENING
	_open = 0
	_shown = 0.0
	_ghost = 0.0


func set_health(f: float, p_phase: int) -> void:
	f = clampf(f, 0.0, 1.0)
	if f < frac - 0.0001:
		_ghost_wait = GHOST_HOLD_F
		_hit_flash = 3
	frac = f
	phase = p_phase


func break_apart() -> void:
	if state == St.BREAKING or state == St.GONE or state == St.HIDDEN:
		return
	state = St.BREAKING
	_t = 0
	_pieces.clear()
	var cuts := [0, 30, 62, 104, 108, 146, 180, 212]
	for i in cuts.size() - 1:
		var x0: int = cuts[i]
		var w: int = cuts[i + 1] - x0
		_pieces.append({"rect": Rect2(x0, 0, w, H), "pos": Vector2(x0, 0),
				"vel": Vector2((i - 3) * 0.35, -1.2 - (i % 3) * 0.5)})


## Once per world step (it keeps running during hitstop: it is HUD).
func tick() -> void:
	_t += 1
	if _hit_flash > 0:
		_hit_flash -= 1
	match state:
		St.OPENING:
			_open = mini(_open + 14, W / 2)
			if _open >= W / 2:
				state = St.FILLING
		St.FILLING:
			_shown = minf(_shown + 10.0, TROUGH.size.x * frac)
			_ghost = _shown
			if _shown >= TROUGH.size.x * frac:
				state = St.SHOWN
		St.SHOWN:
			_shown = roundf(TROUGH.size.x * frac)
			if _ghost < _shown:
				_ghost = _shown
			elif _ghost_wait > 0:
				_ghost_wait -= 1
			elif _ghost > _shown:
				_ghost = maxf(_shown, _ghost - GHOST_STEP)
		St.BREAKING:
			for p in _pieces:
				var v: Vector2 = p["vel"]
				v.y += 0.22
				p["vel"] = v
				p["pos"] = Vector2(p["pos"]) + v
			if _t > 50:
				state = St.GONE
	if state != St.HIDDEN and state != St.GONE:
		_ui.queue_redraw()
	elif _t % 30 == 0:
		_ui.queue_redraw()


func _draw_ui() -> void:
	if state == St.HIDDEN or state == St.GONE:
		return
	if state == St.BREAKING:
		for p in _pieces:
			if _t > 34 and (_t / 2) % 2 == 0:
				continue  # blinks out at the end (stepped, no fade)
			var at: Vector2 = (pos + Vector2(p["pos"])).round()
			_ui.draw_texture_rect_region(FRAME, Rect2(at, Rect2(p["rect"]).size), p["rect"])
		return
	var half := _open if state == St.OPENING else W / 2
	# the rail, opened from the centre
	var src := Rect2(W / 2 - half, 0, half * 2, H)
	_ui.draw_texture_rect_region(FRAME, Rect2(pos + Vector2(W / 2 - half, 0), src.size), src)
	if state == St.OPENING:
		return
	var o := pos + TROUGH.position
	var ramp: Array = MOON if phase >= 2 else PAPER
	# damage ghost: the pale strip between the health now and the health a moment ago
	if _ghost > _shown:
		_ui.draw_rect(Rect2(o + Vector2(_shown, 1), Vector2(_ghost - _shown, TROUGH.size.y - 1)), GHOST)
	if _shown > 0.0:
		var w := _shown
		_ui.draw_rect(Rect2(o + Vector2(0, 1), Vector2(w, 1)), ramp[0])
		_ui.draw_rect(Rect2(o + Vector2(0, 2), Vector2(w, 2)), ramp[1])
		_ui.draw_rect(Rect2(o + Vector2(0, 4), Vector2(w, 1)), ramp[2])
		if _hit_flash > 0:  # the leading edge blinks when it is hit
			_ui.draw_rect(Rect2(o + Vector2(maxf(w - 2.0, 0.0), 1), Vector2(minf(2.0, w), TROUGH.size.y - 1)), GHOST)
	# the 50 % notch inside the trough (the rail's tick sits above and below it)
	var mx := roundf(TROUGH.size.x * marker)
	_ui.draw_rect(Rect2(o + Vector2(mx - 1, 0), Vector2(2, TROUGH.size.y)), INK)
	# the name, above the rail's left end
	if state == St.SHOWN or state == St.FILLING:
		if name_left:
			CombatText.draw(_ui, pos + Vector2(-CombatText.width(title) - 4, 4), title, PAPER[0])
		else:
			CombatText.draw(_ui, pos + Vector2(9, -9), title, PAPER[0])
