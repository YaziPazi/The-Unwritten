class_name InkyUdlr
extends Node2D
## Inky in UDLR (top-down) mode, drawn at 3x in the lobby.
## Sheet: art/characters/inky/inky_udlr_sheet.png, 96x256, 24x32 cells.
## Rows 0-3: walk down/left/right/up (4 frames). Rows 4-7: idle down/left/right/up (2 frames).
## 64 native px/s, 8 directions, instant start/stop. `feet` is in native px; the node snaps to the
## 3 px grid. He collides with native rectangles (`solids`) through a small feet box.

const SHEET := preload("res://art/characters/inky/inky_udlr_sheet.png")
const CELL := Vector2i(24, 32)
const ANCHOR := Vector2(12, 31)  # the bottom of feet row 30 sits on the node
const SPEED := 64.0
const WALK_FPS := 8.0
const IDLE_FPS := 2.0
const DIRS := ["down", "left", "right", "up"]
const FEET_BOX := Vector2(10, 4)  # native, centred on x, its bottom on the feet

var feet := Vector2.ZERO
var facing := "down"
var solids: Array[Rect2] = []
var room: Room

var _sprite: LitSprite
var _anim_t := 0.0
var _walking := false


func _ready() -> void:
	add_child(ContactShadow.new(12))
	_sprite = LitSprite.new()
	_sprite.offset = -ANCHOR
	add_child(_sprite)
	_show()


func place(p: Vector2) -> void:
	feet = p
	_sync()


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if not room.input_blocked():
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector2(signf(input.x), signf(input.y))
	_walking = dir != Vector2.ZERO
	if _walking:
		# On diagonals keep the current facing if it is one of the pressed directions.
		var h := "right" if dir.x > 0 else ("left" if dir.x < 0 else "")
		var v := "down" if dir.y > 0 else ("up" if dir.y < 0 else "")
		if facing != h and facing != v:
			facing = h if h != "" else v
		var step := dir.normalized() * SPEED * delta
		_move_axis(Vector2(step.x, 0))
		_move_axis(Vector2(0, step.y))
	_anim_t += delta
	_sync()


## Moves along one axis, stopping flush against the first solid in the way.
func _move_axis(step: Vector2) -> void:
	var next := feet + step
	var box := _box(next)
	for r in solids:
		if box.intersects(r):
			if step.x > 0:
				next.x = r.position.x - FEET_BOX.x / 2.0
			elif step.x < 0:
				next.x = r.end.x + FEET_BOX.x / 2.0
			elif step.y > 0:
				next.y = r.position.y
			elif step.y < 0:
				next.y = r.end.y + FEET_BOX.y
			box = _box(next)
	feet = next


func _box(p: Vector2) -> Rect2:
	return Rect2(p.x - FEET_BOX.x / 2.0, p.y - FEET_BOX.y, FEET_BOX.x, FEET_BOX.y)


## True if the feet box overlaps the native rect `r`.
func touches(r: Rect2) -> bool:
	return _box(feet).intersects(r, true)


func _sync() -> void:
	position = feet.round() * Room.S
	_show()


func _show() -> void:
	if _sprite == null:
		return
	var i := DIRS.find(facing)
	var row := i if _walking else 4 + i
	var count := 4 if _walking else 2
	var fps := WALK_FPS if _walking else IDLE_FPS
	var col := int(_anim_t * fps) % count
	_sprite.show_frame(SHEET, Rect2(col * CELL.x, row * CELL.y, CELL.x, CELL.y))
	if room:
		room.light_sprite(_sprite, feet)
