extends CanvasLayer
## The current goal (autoload "Objective"): one short row at the top left of the screen in rooms, in the
## UI font at 2x. The text comes from data/objectives.json, picked from the story flags (Story). When it
## changes, the new goal steps in (6 alpha steps, like the fades) with a small crescent mark.
## Hidden outside rooms (title, film, end card), during talks and while paused.

const DATA_PATH := "res://data/objectives.json"
const POS := Vector2(8, 7)
const TEXT := Color("f2e6c8")
const SHADOW := Color("120c16")
const MARK := Color("e8c66a")
const STEPS := 6
const STEP_TIME := 0.05

var text := ""
var _entries: Array = []
var _alpha_step := 0
var _t := 0.0
var _ui: Node2D


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui = Node2D.new()
	_ui.scale = Vector2(2, 2)
	add_child(_ui)
	_ui.draw.connect(_draw_ui)
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_entries = d.get("objectives", [])
	Story.flag_changed.connect(func(_n, _v): refresh())
	refresh()


## The objective the flags point to now ("" = none).
func current() -> String:
	for e in _entries:
		var ok := not Story.has_flag(str(e.get("until", "")))
		for n in e.get("need", []):
			ok = ok and Story.has_flag(str(n))
		if ok:
			return str(e.get("text", ""))
	return ""


func refresh() -> void:
	var t := current()
	if t != text:
		text = t
		_alpha_step = 0


func _visible_now() -> bool:
	var scene := get_tree().current_scene
	return text != "" and scene != null and scene.is_in_group("pausable") and not Talk.active \
			and not get_tree().paused and not (scene.has_method("hide_objective") and scene.hide_objective())


func _process(delta: float) -> void:
	var show := _visible_now()
	_t += delta
	if _t >= STEP_TIME:
		_t = 0.0
		_alpha_step = clampi(_alpha_step + (1 if show else -1), 0, STEPS)
	_ui.queue_redraw()


func _draw_ui() -> void:
	if _alpha_step == 0:
		return
	var a := float(_alpha_step) / STEPS
	# A small crescent (2 arcs of pixels) before the text: the moon motif of the menus.
	for p in [Vector2(1, 0), Vector2(2, 0), Vector2(0, 1), Vector2(0, 2), Vector2(0, 3), Vector2(0, 4),
			Vector2(1, 5), Vector2(2, 5), Vector2(1, 1), Vector2(1, 4)]:
		_ui.draw_rect(Rect2(POS + p + Vector2(0, 1), Vector2.ONE), Color(SHADOW, a), true)
		_ui.draw_rect(Rect2(POS + p, Vector2.ONE), Color(MARK, a), true)
	PixelText.draw(_ui, POS + Vector2(6, 0), text, Color(TEXT, a), Color(SHADOW, a))
