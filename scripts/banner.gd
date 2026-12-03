class_name Banner
extends CanvasLayer
## A big line of lettering across the screen (the boss's name card, BOOK RECOVERED): the UI font at 4x
## on a dark band with thin gold rules, stepped in and out (6 steps). Frees itself; await `done`.
## Banner.show_on(node, "TEXT", seconds, y) adds it to the tree and returns it.

signal done

const BAND := Color("0b0810")
const TEXT := Color("f2e6c8")
const RULE := Color("e8c66a")
const STEPS := 6
const STEP_TIME := 0.05

var text := ""
var hold := 2.0
var y := 150.0  # top of the band, in 320x240 UI px

var _a := 0.0
var _ui: Node2D


static func show_on(parent: Node, line: String, seconds := 2.0, band_y := 150.0) -> Banner:
	var b := Banner.new()
	b.text = line
	b.hold = seconds
	b.y = band_y
	parent.add_child(b)
	return b


func _ready() -> void:
	layer = 35
	_ui = Node2D.new()
	_ui.scale = Vector2(2, 2)
	add_child(_ui)
	_ui.draw.connect(_draw_ui)
	_run()


func _run() -> void:
	for i in range(1, STEPS + 1):
		await get_tree().create_timer(STEP_TIME).timeout
		_a = float(i) / STEPS
		_ui.queue_redraw()
	await get_tree().create_timer(hold).timeout
	for i in range(STEPS - 1, -1, -1):
		await get_tree().create_timer(STEP_TIME).timeout
		_a = float(i) / STEPS
		_ui.queue_redraw()
	done.emit()
	queue_free()


func _draw_ui() -> void:
	_ui.draw_rect(Rect2(0, y, 320, 26), Color(BAND, 0.8 * _a))
	_ui.draw_rect(Rect2(0, y + 1, 320, 1), Color(RULE, 0.7 * _a))
	_ui.draw_rect(Rect2(0, y + 24, 320, 1), Color(RULE, 0.7 * _a))
	var w := PixelText.width(text) * 2
	_ui.draw_set_transform(Vector2(floorf((320 - w) / 2.0), y + 5), 0.0, Vector2(2, 2))
	PixelText.draw(_ui, Vector2.ZERO, text, Color(TEXT, _a))
	_ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
