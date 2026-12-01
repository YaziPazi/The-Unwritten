extends Node
## Dialogue (autoload): a placeholder text box at the bottom of the screen.
## Dialogue.show_lines("Bartender", ["Hello.", "Second line."]) opens it; each interact press
## (handled by Inky's scripts) calls advance(), which shows the next line or closes the box.
## The look (colours, default font) is placeholder until the real dialogue box art exists.

signal opened(speaker: String)
signal closed

var is_open := false
var speaker := ""
var current_line := ""

var _lines: PackedStringArray = []
var _index := 0
var _layer: CanvasLayer
var _name_label: Label
var _text_label: Label


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 50
	_layer.visible = false
	add_child(_layer)

	var box := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color8(12, 10, 24)
	style.border_color = Color8(222, 212, 214)
	style.set_border_width_all(1)
	style.set_corner_radius_all(0)
	style.anti_aliasing = false
	box.add_theme_stylebox_override("panel", style)
	box.position = Vector2(8, 176)
	box.size = Vector2(304, 56)
	_layer.add_child(box)

	_name_label = _make_label(Color8(246, 218, 144))
	_name_label.position = Vector2(6, 2)
	box.add_child(_name_label)

	_text_label = _make_label(Color8(246, 240, 232))
	_text_label.position = Vector2(6, 17)
	_text_label.size = Vector2(292, 38)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text_label)


func show_lines(who: String, lines: PackedStringArray) -> void:
	if lines.is_empty():
		return
	speaker = who
	_lines = lines
	_index = 0
	_name_label.text = who
	_show_current()
	_layer.visible = true
	is_open = true
	opened.emit(who)


func advance() -> void:
	_index += 1
	if _index < _lines.size():
		_show_current()
	else:
		close()


func close() -> void:
	_layer.visible = false
	is_open = false
	speaker = ""
	current_line = ""
	closed.emit()


func _show_current() -> void:
	current_line = _lines[_index]
	_text_label.text = current_line


func _make_label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", color)
	return l
