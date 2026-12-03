class_name BartenderNpc
extends Node2D
## The bartender behind the counter, facing south: the idle loop (two breaths, the liquid sloshing, a
## bubble, one blink; 24 frames) and, while his talk line types, the talk loop (cork rattle, quicker bob).
## `mood` picks the liquid: "" (calm), "cheerful", "charmed" or "sour".
## Sheets: art/characters/bar_duo/anims_v2/ (bartender_anims_v2.json), 56x56 cells, pivot (28,53) on his
## feet. Drawn at 3x in the warm tint; he gets no rim (FRAME.md).
## A 2 native px dark band is drawn where the counter's back edge meets him.

const ANIMS := "res://art/characters/bar_duo/anims_v2/bartender_anims_v2.json"
const PIVOT := Vector2(28, 53)
const BAND_COLOUR := Color8(12, 6, 8, 179)
const BAND_HALF_WIDTH := 16  # native px either side of his centre

var counter_y := 0.0  # native y of the counter's back edge
var room: Room
var mood := ""

var _sprite: LitSprite
var _anim: SheetAnim
var _feet := Vector2.ZERO


func setup(feet: Vector2) -> void:
	_feet = feet
	position = feet * Room.S


func _ready() -> void:
	_sprite = LitSprite.new()
	_sprite.offset = -PIVOT
	add_child(_sprite)
	room.light_sprite(_sprite, _feet, 1.0, false)
	_anim = SheetAnim.new(_sprite, ANIMS)
	_anim.play("idle_south")
	queue_redraw()


func _process(delta: float) -> void:
	var kind := "talk" if Talk.speaking() == "bartender" else "idle"
	var name := "%s_%s_south" % [kind, mood] if mood != "" else "%s_south" % kind
	_anim.play(name if _anim.has(name) else "%s_south" % kind)
	_anim.advance(delta)


func _draw() -> void:
	var s := Room.S
	var y := (counter_y - _feet.y - 2) * s
	draw_rect(Rect2(-BAND_HALF_WIDTH * s, y, BAND_HALF_WIDTH * 2 * s, 2 * s), BAND_COLOUR)
