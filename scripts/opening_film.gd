extends Node2D
## PLACEHOLDER for the opening film (the Film builder's scene replaces this file and scene): a black
## screen that types the film's captions one after another (the real timings are not used, so nobody
## waits a minute on black), then hands over. Hold F / Enter / Space for 0.6 s to skip.
## Contract: call Story.film_finished(skipped) exactly once.

const GAP := 2.4
const CPS := 30.0
const SKIP_HOLD := 0.6
const TEXT := Color("f2e6c8")
const DIM := Color("8a7f9a")

var _lines: Array = []
var _i := 0
var _t := 0.0
var _hold := 0.0
var _done := false


func _ready() -> void:
	scale = Vector2(2, 2)
	var caps: Array = Story.captions().values()
	caps.sort_custom(func(a, b): return float(a.get("at", 0)) < float(b.get("at", 0)))
	_lines = [{"text": "A rooftop, under a broken moon. The Librarian is drawing someone."}]
	_lines.append_array(caps)


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var held := Input.is_action_pressed("interact") or Input.is_action_pressed("ui_accept")
	_hold = _hold + delta if held and not SceneManager.busy else 0.0
	if _hold >= SKIP_HOLD:
		_finish(true)
	elif _t >= str(_lines[_i]["text"]).length() / CPS + GAP:
		_t = 0.0
		_i += 1
		if _i >= _lines.size():
			_i = _lines.size() - 1
			_finish(false)
	queue_redraw()


func _finish(skipped: bool) -> void:
	_done = true
	Story.film_finished(skipped)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), Color.BLACK)
	if _done and _hold >= SKIP_HOLD:
		return
	var line: Dictionary = _lines[_i]
	var text := str(line["text"]).left(int(_t * CPS))
	var rows := PixelText.wrap_rows(str(line["text"]), 240)
	var y := 196.0
	var left := text.length()
	for row in rows:
		var w := PixelText.width(PixelText.smart(row))
		PixelText.draw(self, Vector2(floorf((320 - w) / 2.0), y), row.left(maxi(left, 0)), TEXT)
		left -= row.length() + 1
		y += 11.0
	PixelText.draw(self, Vector2(8, 8), "opening film: placeholder", DIM)
	PixelText.draw(self, Vector2(236, 8), "hold F to skip", DIM)
	if _hold > 0.0:
		draw_rect(Rect2(236, 19, 70.0 * minf(_hold / SKIP_HOLD, 1.0), 1), TEXT)
