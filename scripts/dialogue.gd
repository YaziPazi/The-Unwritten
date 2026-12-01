extends Node
## Dialogue (autoload): visual-novel talk scenes over the game.
##
##   Dialogue.start("bar_juice")   # id from data/conversations.json
##
## Each line is {speaker, portrait, text}; portraits are defined in data/portraits.json.
## The room dims, the speaker's big portrait slides in from the right (0.25 s, ease-out, whole
## pixels, bottom-anchored), and the text types out at 40 characters per second in the bitmap font
## inside the 9-slice box (in front of the portrait). Interact (F / Enter / pad X) calls advance():
## while typing it shows the whole line, when the line is complete it goes to the next line.
## There is only ever one portrait node, so only one portrait can be on screen: when the speaker's
## portrait changes, the old one slides out completely before the new one slides in.
## Inky's scripts read `is_open` and stand still until the conversation has fully closed.

signal line_started(index: int, line: Dictionary)
signal finished

const CONVERSATIONS := "res://data/conversations.json"
const PORTRAITS := "res://data/portraits.json"

# Layout measured from references/previews/rooms/talk_mockup_*_3x.png (1x screen pixels).
const BOX_RECT := Rect2i(6, 180, 190, 54)
const BOX_MARGIN := 8
const TAIL_POS := Vector2i(195, 194)
const TEXT_POS := Vector2i(15, 190)
const TEXT_WRAP := 172
const ARROW_POS := Vector2i(181, 224)
const INK := Color("2a1c2a")
const DIM_COLOR := Color("0b0810")
const DIM_ALPHA := 0.47
const DIM_STEPS := 6         # the dim fades in whole steps, not a smooth ramp
const SLIDE_TIME := 0.25
const CHARS_PER_SECOND := 40.0
const ARROW_FRAME_TIME := 0.25
const SCREEN_W := 320
const SCREEN_H := 240

enum State { CLOSED, OPENING, TYPING, WAITING, SWAP_OUT, SWAP_IN, CLOSING }

var state := State.CLOSED
var is_open := false          # true from start() until the closing slide has finished
var speaker := ""             # current line's speaker
var current_line := ""        # current line's text (after smart quotes)
var portrait_key := ""        # portrait currently loaded into the portrait node
var line_index := -1
var swap_count := 0           # portrait swaps in this conversation (for tests)
var last_swap_old_x := 0      # where the old portrait was when it was swapped out (for tests)

var _conversations := {}
var _portraits := {}
var _lines: Array = []
var _t := 0.0                 # time in the current slide / fade
var _from_x := 0
var _to_x := 0
var _chars := 0.0
var _arrow_t := 0.0
var _anim_frame := 0
var _anim_t := 0.0

var _layer: CanvasLayer
var _dim: ColorRect
var _portrait: Sprite2D
var _box: NinePatchRect
var _tail: TextureRect
var _text: Control
var _arrow: Sprite2D
var _arrow_tex: Array[Texture2D] = []


func _ready() -> void:
	_conversations = JSON.parse_string(FileAccess.get_file_as_string(CONVERSATIONS))
	_portraits = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS))

	_layer = CanvasLayer.new()
	_layer.layer = 50
	_layer.visible = false
	add_child(_layer)

	_dim = ColorRect.new()
	_dim.color = Color(DIM_COLOR, 0.0)
	_dim.size = Vector2(SCREEN_W, SCREEN_H)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_dim)

	_portrait = Sprite2D.new()
	_portrait.centered = false
	_portrait.visible = false
	_layer.add_child(_portrait)

	_box = NinePatchRect.new()
	_box.texture = preload("res://art/ui/dialogue/dialogue_box_9slice_48.png")
	_box.patch_margin_left = BOX_MARGIN
	_box.patch_margin_top = BOX_MARGIN
	_box.patch_margin_right = BOX_MARGIN
	_box.patch_margin_bottom = BOX_MARGIN
	_box.position = BOX_RECT.position
	_box.size = BOX_RECT.size
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_box)

	_tail = TextureRect.new()
	_tail.texture = preload("res://art/ui/dialogue/dialogue_tail.png")
	_tail.position = TAIL_POS
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_tail)

	_text = preload("res://scripts/ui/pixel_text.gd").new()
	_text.color = INK
	_text.wrap_width = TEXT_WRAP
	_text.position = TEXT_POS
	_text.size = Vector2(TEXT_WRAP, BOX_RECT.end.y - TEXT_POS.y)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_text)

	_arrow_tex = [preload("res://art/ui/dialogue/continue_arrow_0.png"),
			preload("res://art/ui/dialogue/continue_arrow_1.png")]
	_arrow = Sprite2D.new()
	_arrow.centered = false
	_arrow.position = ARROW_POS
	_arrow.texture = _arrow_tex[0]
	_layer.add_child(_arrow)
	_show_box(false)


## Starts conversation `id` from data/conversations.json.
func start(id: String) -> void:
	if is_open:
		return
	if not _conversations.has(id):
		push_error("Dialogue: no conversation '%s'" % id)
		return
	_lines = _conversations[id]
	if _lines.is_empty():
		return
	is_open = true
	line_index = 0
	swap_count = 0
	_layer.visible = true
	_show_box(false)
	_set_portrait(_lines[0]["portrait"])
	_begin_slide(SCREEN_W, _portrait_x())
	state = State.OPENING


## A tap or click anywhere on the text box advances too (touch screens send it as a mouse click).
func _input(event: InputEvent) -> void:
	if not is_open or not _box.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var box_area := Rect2(BOX_RECT.position, BOX_RECT.size + Vector2i(8, 0))   # box + tail
		if box_area.has_point(event.position) and (state == State.TYPING or state == State.WAITING):
			advance()
			get_viewport().set_input_as_handled()


## Interact pressed: finish the typing, or go to the next line / end the conversation.
func advance() -> void:
	match state:
		State.TYPING:
			_chars = _text.total_chars()
			_text.visible_chars = -1
			_line_complete()
		State.WAITING:
			_next_line()


func _next_line() -> void:
	_arrow.visible = false
	if line_index + 1 >= _lines.size():
		_show_box(false)
		_begin_slide(int(_portrait.position.x), SCREEN_W)
		state = State.CLOSING
		return
	line_index += 1
	if _lines[line_index]["portrait"] != portrait_key:
		# Speaker's portrait changes: slide the old one out first; the box stays, emptied.
		_text.text = ""
		_begin_slide(int(_portrait.position.x), SCREEN_W)
		state = State.SWAP_OUT
	else:
		_start_typing()


func _process(delta: float) -> void:
	if state == State.CLOSED:
		return
	_animate_portrait(delta)
	match state:
		State.OPENING, State.SWAP_IN:
			if _step_slide(delta, true):
				if state == State.OPENING:
					_show_box(true)
				_start_typing()
			if state == State.TYPING or state == State.OPENING:
				_set_dim(minf(_t / SLIDE_TIME, 1.0))
		State.SWAP_OUT:
			if _step_slide(delta, false):
				_set_portrait(_lines[line_index]["portrait"])
				_begin_slide(SCREEN_W, _portrait_x())
				state = State.SWAP_IN
		State.CLOSING:
			var done := _step_slide(delta, false)
			_set_dim(1.0 - minf(_t / SLIDE_TIME, 1.0))
			if done:
				_close()
		State.TYPING:
			_chars += delta * CHARS_PER_SECOND
			var total: int = _text.total_chars()
			if _chars >= total:
				_text.visible_chars = -1
				_line_complete()
			else:
				_text.visible_chars = int(_chars)
		State.WAITING:
			_arrow_t += delta
			_arrow.texture = _arrow_tex[int(_arrow_t / ARROW_FRAME_TIME) % 2]


func _start_typing() -> void:
	var line: Dictionary = _lines[line_index]
	speaker = line.get("speaker", "")
	_text.text = line["text"]
	current_line = _text.text
	_text.visible_chars = 0
	_chars = 0.0
	_arrow.visible = false
	state = State.TYPING
	line_started.emit(line_index, line)


func _line_complete() -> void:
	state = State.WAITING
	_arrow_t = 0.0
	_arrow.texture = _arrow_tex[0]
	_arrow.visible = true


func _close() -> void:
	state = State.CLOSED
	_portrait.visible = false
	_layer.visible = false
	_set_dim(0.0)
	_text.text = ""
	portrait_key = ""
	speaker = ""
	current_line = ""
	line_index = -1
	is_open = false
	finished.emit()


# --- Portrait ---

func _set_portrait(key: String) -> void:
	if portrait_key != "" and _portrait.visible:
		swap_count += 1
		last_swap_old_x = int(_portrait.position.x)
	var p: Dictionary = _portraits[key]
	portrait_key = key
	_portrait.texture = load(p["texture"])
	var scale_i := int(p.get("scale", 1))
	_portrait.scale = Vector2(scale_i, scale_i)
	_anim_frame = 0
	_anim_t = 0.0
	var frame_h: int
	if p.has("frame_size"):
		_portrait.region_enabled = true
		frame_h = int(p["frame_size"][1])
		_show_anim_frame()
	else:
		_portrait.region_enabled = false
		frame_h = _portrait.texture.get_height()
	var pad := int(p.get("bottom_pad", 0))
	_portrait.position = Vector2(SCREEN_W, SCREEN_H - (frame_h - pad) * scale_i)
	_portrait.visible = true


func _portrait_x() -> int:
	return int(_portraits[portrait_key].get("x", 0))


func _animate_portrait(delta: float) -> void:
	var p: Dictionary = _portraits.get(portrait_key, {})
	if not p.has("frame_size") or not _portrait.visible:
		return
	var ms: Array = p["ms"]
	_anim_t += delta * 1000.0
	while _anim_t >= ms[_anim_frame]:
		_anim_t -= ms[_anim_frame]
		_anim_frame = (_anim_frame + 1) % int(p["frames"])
	_show_anim_frame()


func _show_anim_frame() -> void:
	var p: Dictionary = _portraits[portrait_key]
	var w := int(p["frame_size"][0])
	var h := int(p["frame_size"][1])
	_portrait.region_rect = Rect2(_anim_frame * w, 0, w, h)


# --- Slides and dim (whole pixels, stepped dim) ---

func _begin_slide(from_x: int, to_x: int) -> void:
	_from_x = from_x
	_to_x = to_x
	_t = 0.0


## Advances the portrait slide. `ease_out` for sliding in, ease-in for sliding out. Returns true when done.
func _step_slide(delta: float, ease_out: bool) -> bool:
	_t += delta
	var k := minf(_t / SLIDE_TIME, 1.0)
	var e := 1.0 - (1.0 - k) * (1.0 - k) if ease_out else k * k
	_portrait.position.x = roundi(lerpf(_from_x, _to_x, e))
	return k >= 1.0


func _set_dim(k: float) -> void:
	var stepped := roundf(clampf(k, 0.0, 1.0) * DIM_STEPS) / DIM_STEPS
	_dim.color.a = DIM_ALPHA * stepped


func _show_box(on: bool) -> void:
	_box.visible = on
	_tail.visible = on
	_text.visible = on
	_arrow.visible = false


# --- For tests ---

## How many portraits are drawn inside the screen right now (0 or 1).
func portraits_on_screen() -> int:
	return 1 if _portrait.visible and _portrait.position.x < SCREEN_W else 0


func portrait_position() -> Vector2:
	return _portrait.position


func dim_alpha() -> float:
	return _dim.color.a


func shown_chars() -> int:
	return _text.visible_chars if _text.visible_chars >= 0 else _text.total_chars()


func text_lines() -> int:
	return _text.line_count()


func arrow_visible() -> bool:
	return _arrow.visible
