class_name InputHint
extends Node2D
## A small key icon (no text) that teaches one control: it appears after `delay` seconds without
## any of its `actions` being used, bobs 1 UI pixel (stepped), and hides as soon as one is used.
## With `once` (default) it never comes back after that; otherwise it waits another `delay`.
##
## Put it anywhere (above Inky's head, over a door): the node's position is the bottom-centre of
## the icon. The icon is UI art (320x240 space) and always shows at 2x screen pixels, whatever the
## parent's scale, with nearest filtering. It only reads input (Input polling), never consumes it.
##
##     var hint := InputHint.new()
##     hint.actions = [&"move_left", &"move_right"]  # icon AUTO picks the left/right keys
##     hint.position = Vector2(0, -34 * Room.S)      # above Inky's head (Inky's node is at his feet)
##     inky.add_child(hint)
##
## Set `armed = false` to pause it (hidden, timer held at 0), then `arm()` when the beat starts.

signal shown
signal dismissed  # one of the actions was used while armed (fires whether or not it was showing)

enum Icon { AUTO, LEFT_RIGHT, UP, DOWN, LEFT, RIGHT, JUMP, INTERACT, FOUR_WAY, ATTACK, BLOCK, COUNTER }

const UI_SCALE := 2.0
const BOB_STEP := 0.4  # seconds per bob position (stepped, not tweened)
const ICONS := {
	Icon.LEFT_RIGHT: preload("res://art/ui/hints/hint_left_right.png"),
	Icon.UP: preload("res://art/ui/hints/hint_up.png"),
	Icon.DOWN: preload("res://art/ui/hints/hint_down.png"),
	Icon.LEFT: preload("res://art/ui/hints/hint_left.png"),
	Icon.RIGHT: preload("res://art/ui/hints/hint_right.png"),
	Icon.JUMP: preload("res://art/ui/hints/hint_jump.png"),
	Icon.INTERACT: preload("res://art/ui/hints/hint_interact.png"),
	Icon.FOUR_WAY: preload("res://art/ui/hints/hint_four_way.png"),
	Icon.ATTACK: preload("res://art/ui/hints/hint_attack.png"),  # J (combat)
	Icon.BLOCK: preload("res://art/ui/hints/hint_block.png"),  # K
	Icon.COUNTER: preload("res://art/ui/hints/hint_counter.png"),  # L
}

@export var actions: Array[StringName] = [&"interact"]
@export var icon := Icon.AUTO
@export var delay := 3.0  # seconds without input before the icon shows
@export var once := true  # after the first use, never show again
@export var armed := true:
	set(v):
		armed = v
		_idle = 0.0
		_set_visible(false)

var showing := false
var used := false  # true once an action was used while armed (with `once`, the hint is done)

var _idle := 0.0
var _bob_t := 0.0
var _tex: Texture2D


func _ready() -> void:
	z_index = 100  # above room layers, lamp glow (20) and characters
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex = ICONS[_resolved_icon()]  # load outside _draw (HANDOFF gotcha)
	_set_visible(false)


## Starts (or restarts) the countdown, e.g. when a tutorial beat begins.
func arm() -> void:
	used = false
	armed = true


func _resolved_icon() -> Icon:
	if icon != Icon.AUTO:
		return icon
	var a := actions.duplicate()
	if a.has(&"move_left") and a.has(&"move_right"):
		return Icon.FOUR_WAY if a.has(&"move_up") and a.has(&"move_down") else Icon.LEFT_RIGHT
	match a[0] if not a.is_empty() else &"":
		&"move_up": return Icon.UP
		&"move_down": return Icon.DOWN
		&"move_left": return Icon.LEFT
		&"move_right": return Icon.RIGHT
		&"jump": return Icon.JUMP
		&"attack": return Icon.ATTACK
		&"block": return Icon.BLOCK
		&"counter": return Icon.COUNTER
	return Icon.INTERACT


func _process(delta: float) -> void:
	_match_ui_scale()
	if not armed or (once and used):
		return
	if _any_action():
		_idle = 0.0
		used = true
		if showing:
			_set_visible(false)
		dismissed.emit()
		return
	_idle += delta
	if not showing and _idle >= delay:
		_set_visible(true)
		shown.emit()
	if showing:
		var step := int(_bob_t / BOB_STEP)
		_bob_t += delta
		if int(_bob_t / BOB_STEP) != step:
			queue_redraw()


func _any_action() -> bool:
	for a in actions:
		if InputMap.has_action(a) and (Input.is_action_pressed(a) or Input.is_action_just_pressed(a)):
			return true
	return false


func _set_visible(v: bool) -> void:
	showing = v
	_bob_t = 0.0
	visible = v
	queue_redraw()


## Cancels the parent chain's scale so 1 icon pixel is always UI_SCALE screen pixels.
func _match_ui_scale() -> void:
	var parent := get_parent() as CanvasItem
	var s := parent.get_global_transform_with_canvas().get_scale() if parent else Vector2.ONE
	if s.x != 0.0 and s.y != 0.0:
		scale = Vector2(UI_SCALE / s.x, UI_SCALE / s.y)


func _draw() -> void:
	if not showing or _tex == null:
		return
	var size := _tex.get_size()
	var bob := -1.0 if int(_bob_t / BOB_STEP) % 2 == 1 else 0.0
	draw_texture(_tex, Vector2(-floorf(size.x / 2.0), -size.y + bob))
