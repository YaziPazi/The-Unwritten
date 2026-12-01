extends Node2D
## Small placeholder prompt (dark box, 1 px border, default font) shown above doors and NPCs.
## Centred on this node's position. Swap for real UI art later; only this script draws it.

@export var text := "":
	set(value):
		text = value
		if _label:
			_layout()

var _panel: Panel
var _label: Label


func _ready() -> void:
	z_index = 20
	visible = false
	_panel = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color8(12, 10, 24, 230)
	style.border_color = Color8(246, 218, 144)
	style.set_border_width_all(1)
	style.anti_aliasing = false
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color8(246, 240, 232))
	_panel.add_child(_label)
	_layout()


func _layout() -> void:
	_label.text = text
	_label.reset_size()
	var size := (_label.get_minimum_size() + Vector2(6, 0)).ceil()
	_panel.size = size
	_panel.position = (-size / 2).floor()
	_label.position = Vector2(3, 0)
