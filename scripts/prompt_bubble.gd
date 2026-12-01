extends Node2D
## Small "F" prompt shown above doors and NPCs. Built from the dialogue box art (9-slice) with the
## key letter in the game's bitmap font. Its bottom-centre sits on this node's position.
## PLACEHOLDER look: swap for a dedicated interact-tag sprite when one exists (only this script draws it).

@export var text := "F"

const BOX_TEX := preload("res://art/ui/dialogue/dialogue_box_9slice_48.png")
const INK := Color("2a1c2a")
const MARGIN := 4

var _box: NinePatchRect
var _label: Control


func _ready() -> void:
	z_index = 20
	visible = false
	var w := PixelFont.text_width(text) + 8
	var h := 15
	_box = NinePatchRect.new()
	_box.texture = BOX_TEX
	_box.patch_margin_left = MARGIN
	_box.patch_margin_top = MARGIN
	_box.patch_margin_right = MARGIN
	_box.patch_margin_bottom = MARGIN
	_box.size = Vector2(w, h)
	_box.position = Vector2(-floori(w / 2.0), -h)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_label = preload("res://scripts/ui/pixel_text.gd").new()
	_label.color = INK
	_label.wrap_width = 200
	_label.text = text
	_label.position = _box.position + Vector2(4, 4)
	add_child(_label)
