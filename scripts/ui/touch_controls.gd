extends CanvasLayer
## TouchControls (autoload): on-screen buttons for touchscreens (iPad Safari), drawn at 1x in the
## game's style: cream buttons (the dialogue box 9-slice) with a dark outline and ink symbols.
##   D-pad bottom-left  -> move_left / move_right / move_up / move_down (+ crouch on down), 8-way
##   Jump bottom-right  -> jump (HKM rooms only; hidden in the top-down lobby)
##   Talk "F"           -> interact (also advances dialogue)
## Buttons send InputEventAction events, so everything that reads the keyboard actions works the same.
## Shown in rooms when the device reports a touchscreen, after the first touch, or with `-- --touch`
## (hidden on the title screen, where the menu rows are tapped directly).
## During a conversation only the Talk button stays (the D-pad and Jump hide).
## All buttons sit outside the dialogue box area (x 6-203, y 180-234) except the D-pad, which hides
## while the box is up.

const BOX_TEX := preload("res://art/ui/dialogue/dialogue_box_9slice_48.png")
const INK := Color("2a1c2a")
const PRESSED_TINT := Color(0.72, 0.68, 0.74)
## Idle buttons are see-through so they don't hide Inky (the Bar's exit door is under the D-pad).
const IDLE_TINT := Color(1, 1, 1, 0.7)

const DPAD_CENTER := Vector2(36, 206)
const DPAD_CELL := 20
const DPAD_REACH := 34.0          # touches within this distance of the centre steer the D-pad
const JUMP_RECT := Rect2(252, 212, 30, 22)
const TALK_RECT := Rect2(286, 186, 28, 22)

var active := false
var _touches := {}                # touch index -> position (canvas pixels)
var _held := {}                   # action -> bool, what we currently press
var _root: Node2D
var _dpad: Node2D
var _dpad_parts := {}             # "up"/"down"/"left"/"right" -> NinePatchRect
var _jump: NinePatchRect
var _talk: NinePatchRect


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Node2D.new()
	add_child(_root)
	_build()
	var forced := "--touch" in OS.get_cmdline_user_args()
	set_active(forced or DisplayServer.is_touchscreen_available())


func set_active(on: bool) -> void:
	active = on
	_root.visible = on
	if not on:
		_release_all()


func _build() -> void:
	_dpad = Node2D.new()
	_root.add_child(_dpad)
	var c := DPAD_CENTER - Vector2(DPAD_CELL, DPAD_CELL) / 2
	var cells := {
		"up": c + Vector2(0, -DPAD_CELL + 1), "down": c + Vector2(0, DPAD_CELL - 1),
		"left": c + Vector2(-DPAD_CELL + 1, 0), "right": c + Vector2(DPAD_CELL - 1, 0),
	}
	# Centre hub first so the four arms overlap its outline.
	_button(_dpad, Rect2(c, Vector2(DPAD_CELL, DPAD_CELL)))
	for dir in cells:
		var b := _button(_dpad, Rect2(cells[dir], Vector2(DPAD_CELL, DPAD_CELL)))
		_dpad_parts[dir] = b
		var arrow := _ArrowGlyph.new()
		arrow.dir = dir
		arrow.position = Vector2(DPAD_CELL, DPAD_CELL) / 2
		b.add_child(arrow)
	_jump = _button(_root, JUMP_RECT, "Jump")
	_talk = _button(_root, TALK_RECT, "F")


func _button(parent: Node, rect: Rect2, label := "") -> NinePatchRect:
	var b := NinePatchRect.new()
	b.texture = BOX_TEX
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		b.set_patch_margin(side, 4)
	b.position = rect.position
	b.size = rect.size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.modulate = IDLE_TINT
	parent.add_child(b)
	if label != "":
		var t: Control = preload("res://scripts/ui/pixel_text.gd").new()
		t.color = INK
		t.wrap_width = 200
		t.text = label
		t.position = Vector2(floori((rect.size.x - PixelFont.text_width(label)) / 2.0), floori((rect.size.y - 7) / 2.0))
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
	return b


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not active:
			set_active(true)
		if not _root.visible and event.pressed:
			return
		var pos := _to_canvas(event.position)
		if event.pressed:
			_touches[event.index] = pos
		else:
			_touches.erase(event.index)
		_update_actions()
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = _to_canvas(event.position)
		_update_actions()


## Touch positions already arrive in 320x240 canvas pixels (the root viewport applies the stretch).
func _to_canvas(p: Vector2) -> Vector2:
	return p


func _process(_delta: float) -> void:
	if not active:
		return
	# Only in rooms (Inky exists): on the title screen the menu is tapped directly.
	var in_room := SceneManager.get_player() != null
	_root.visible = in_room
	if not in_room and not _held.is_empty():
		_release_all()
	var talking: bool = Dialogue.is_open
	var hkm := in_room and "crouching" in SceneManager.get_player()   # Jump only exists in HKM rooms
	_dpad.visible = not talking
	_jump.visible = not talking and hkm
	if talking and (_held.get("move_left") or _held.get("move_right") or _held.get("move_up") \
			or _held.get("move_down") or _held.get("jump")):
		_update_actions()


func _update_actions() -> void:
	var want := {}
	var talking: bool = Dialogue.is_open
	for pos in _touches.values():
		if not talking:
			var d: Vector2 = pos - DPAD_CENTER
			if d.length() <= DPAD_REACH and d.length() >= 3.0:
				# 8-way: an axis counts if the touch leans that way by more than ~22 degrees.
				var n := d.normalized()
				if n.x < -0.38: want["move_left"] = true
				if n.x > 0.38: want["move_right"] = true
				if n.y < -0.38: want["move_up"] = true
				if n.y > 0.38:
					want["move_down"] = true
					want["crouch"] = true
			if _jump.visible and JUMP_RECT.grow(3).has_point(pos):
				want["jump"] = true
		if TALK_RECT.grow(3).has_point(pos):
			want["interact"] = true
	for action in ["move_left", "move_right", "move_up", "move_down", "crouch", "jump", "interact"]:
		var on: bool = want.get(action, false)
		if on != _held.get(action, false):
			_held[action] = on
			var e := InputEventAction.new()
			e.action = action
			e.pressed = on
			Input.parse_input_event(e)
	_dpad_parts["left"].modulate = PRESSED_TINT if want.has("move_left") else IDLE_TINT
	_dpad_parts["right"].modulate = PRESSED_TINT if want.has("move_right") else IDLE_TINT
	_dpad_parts["up"].modulate = PRESSED_TINT if want.has("move_up") else IDLE_TINT
	_dpad_parts["down"].modulate = PRESSED_TINT if want.has("move_down") else IDLE_TINT
	_jump.modulate = PRESSED_TINT if want.has("jump") else IDLE_TINT
	_talk.modulate = PRESSED_TINT if want.has("interact") else IDLE_TINT


func _release_all() -> void:
	_touches.clear()
	_update_actions()


## For tests: which actions the touch controls are holding down.
func held_actions() -> Array:
	return _held.keys().filter(func(a): return _held[a])


## Ink arrow (5 px wide triangle) for the D-pad arms.
class _ArrowGlyph extends Node2D:
	var dir := "up"

	func _draw() -> void:
		var ink := Color("2a1c2a")
		for i in 3:
			var w := 5 - i * 2
			match dir:
				"up": draw_rect(Rect2(-2 + i, 1 - i, w, 1), ink)
				"down": draw_rect(Rect2(-2 + i, -1 + i, w, 1), ink)
				"left": draw_rect(Rect2(1 - i, -2 + i, 1, w), ink)
				"right": draw_rect(Rect2(-1 + i, -2 + i, 1, w), ink)
