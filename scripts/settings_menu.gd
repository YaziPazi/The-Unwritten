extends CanvasLayer
## The Settings screen (autoload "SettingsMenu"), opened from the title screen's Settings and from
## the pause menu's Settings. Pages: Audio, Display, Text, Controls. Drawn at 1x on the 320x240 UI
## canvas (the Art node is scaled 2x) from art/settings/ (see make_settings_art.py there) plus the
## pause menu's palette, font, heading ornaments and moon phases, on a 30 fps stepped clock.
## It runs while the game is paused. Back returns to whichever menu opened it.
## Values live in the Settings autoload; this screen only shows and edits them.

signal closed

const ART := "res://art/settings/"
const PAUSE_LAYOUT: JSON = preload("res://art/pause/pause_layout.json")
const FONT_TEX: Texture2D = preload("res://art/title/ui_font.png")
const FONT: JSON = preload("res://data/ui_font.json")
const PEN: Texture2D = preload("res://art/pause/sprites/pen_cursor.png")
## The pause menu's ink sheet (40 frames, 161x133, 10 columns, 10 Hz). Two of its pools are drawn
## unchanged on the panel's top edge: [sheet rect, screen position]. In the sheet the pools sit on
## the Resume plaque's top outline at y 20; the panel's top outline is at y 58, so y 0 maps to 38.
const INK_SHEET: Texture2D = preload("res://art/pause/sprites/ink_sheet_161x133_x40_10hz.png")
const INK_FRAME := Vector2i(161, 133)
## The pause sky's two constellations (Big Dipper, Cassiopeia), drawn unchanged in the empty lower
## part of the panel on the Audio and Display pages: [layer rect, screen position].
const SKY: Texture2D = preload("res://art/pause/sprites/sky_constellations.png")
const SKY_PARTS := [[Rect2i(13, 27, 52, 30), Vector2i(34, 146)], [Rect2i(258, 27, 46, 30), Vector2i(244, 148)]]
## The crop ends at sheet y 33 (where the drips end on the plaque face), so falling drops stop
## above the first row instead of running over the text; the pools sit clear of the labels.
const INK_POOLS := [[Rect2i(4, 0, 48, 34), Vector2i(84, 38)], [Rect2i(117, 0, 42, 34), Vector2i(228, 38)]]
const BOX: Texture2D = preload("res://art/ui/dialogue/dialogue_box_9slice_48.png")
const VOICE_PREVIEW := "res://audio/_placeholders_noncommercial/shroomy_blip.ogg"
const FPS := 30.0
const FADE_FRAMES := 6
const PRESS_FRAMES := 2
const FEEDBACK_FRAMES := 36  # "Keys reset" shows as long as the pause menu's "Saved"
const SELECT_VOLUME := 0.6
const DIM_COLOR := Color("03020a")  # the pause veil's added tone (3, 2, 10)
const DIM_ALPHA := 0.55

# Pause palette (art/pause/sprites/plaque_*.png).
const C_OUTLINE := Color("0c0a14")
const C_LABEL := Color("c0c8f4")
const C_SELECTED := Color("ffffff")
const C_HEADING := Color("e4ebff")
const C_DIM := Color("6f74c8")
const C_DISABLED := Color("4a4c9a")
const C_GOLD := Color("e9bc52")
const C_KEY_INK := Color("1b1948")
const C_INK := Color("2a1c2a")  # talk box text (scripts/talk.gd)

# Layout, 320x240 pixels.
const HEAD_Y := 10
const TAB_Y := 25
const TAB_X := [22, 92, 162, 232]
const TAB_SIZE := Vector2i(64, 19)
const PANEL_POS := Vector2i(11, 53)  # sprite; its outline box starts at (14, 58)
const ROW_X := 24
const ROW_W := 272
const ROW_Y0 := 75
const ROW_PITCH := 20
const LABEL_X := 38
const CTRL_X := 168  # sliders, toggles and choices start here
const CTRL_W := 64
const KEYS_Y0 := 85
const KEYS_PITCH := 12
const KEY_COL_X := [156, 210]  # centres of the two key slots
const PAD_COL_X := 266
const BTN_Y := 214
const BACK_W := 72
const RESET_W := 96
const PREVIEW_RECT := Rect2i(36, 104, 248, 46)
const PREVIEW_TEXT := "Ink settles into the page, one letter at a time... there. Did you catch all of it?"

enum Page { AUDIO, DISPLAY, TEXT, CONTROLS }
const PAGE_NAMES := ["audio", "display", "text", "controls"]
const PAGE_LABELS := ["Audio", "Display", "Text", "Controls"]
const ROWS := {
	Page.AUDIO: [
		{"type": "slider", "key": "master", "label": "Master"},
		{"type": "slider", "key": "music", "label": "Music"},
		{"type": "slider", "key": "sfx", "label": "Sound effects"},
		{"type": "slider", "key": "voice", "label": "Voice blips"},
	],
	Page.DISPLAY: [
		{"type": "toggle", "key": "fullscreen", "label": "Fullscreen"},
		{"type": "choice", "key": "scale", "label": "Window size"},
		{"type": "toggle", "key": "vsync", "label": "VSync"},
	],
	Page.TEXT: [
		{"type": "choice", "key": "speed", "label": "Text speed"},
	],
}
const SECTION := {"master": "audio", "music": "audio", "sfx": "audio", "voice": "audio",
	"fullscreen": "display", "scale": "display", "vsync": "display", "speed": "text"}
const SPEED_LABELS := {"slow": "Slow", "normal": "Normal", "fast": "Fast", "instant": "Instant"}
const HINTS := ["Left / Right changes the volume", "Left / Right changes the setting", ""]

var is_open := false
var opened_from := ""  # "title" or "pause"
var page := Page.AUDIO
## Focus: item 0 = the tab row, 1..n = the page's rows, n + 1 = the button row.
var item := 1
var col := 0  # key slot on the Controls page; 0 = Reset, 1 = Back on the Controls button row
var listening := false  # waiting for a key to bind
var using_mouse := false
var frame := 0

var _clock := 0.0
var _fade := 0
var _closing := false
var _press_left := 0
var _pressed := ""  # "back" | "reset" | "tab"
var _feedback_left := 0
var _dragging := false
var _mouse_pos := Vector2i.ZERO
var _preview_t := 0.0
var _preview_layout: Array = []
var _glow: Array
var _tex := {}

@onready var _veil: ColorRect = $Veil
@onready var _dim: ColorRect = $Dim
@onready var _art: Node2D = $Art
@onready var _select_sfx: AudioStreamPlayer = $SelectSfx
@onready var _voice_sfx: AudioStreamPlayer = $VoiceSfx


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_glow = PAUSE_LAYOUT.data["final"]["selection_glow_per_frame_60"]
	for file in ResourceLoader.list_directory(ART):
		if file.ends_with(".png"):
			_tex[file.get_basename()] = load(ART + file)  # never first-load inside _draw
	_select_sfx.volume_db = linear_to_db(SELECT_VOLUME)
	if ResourceLoader.exists(VOICE_PREVIEW):  # placeholder blip, left out of export builds
		_voice_sfx.stream = load(VOICE_PREVIEW)
	_preview_layout = _layout_text(PREVIEW_TEXT, PREVIEW_RECT.size.x - 18)
	_art.draw.connect(_draw_art)
	_set_visible(false)


# --- open / close ------------------------------------------------------------------------------

## Opens the screen. `from` is "title" or "pause"; Back returns there and emits `closed`.
func open(from: String) -> void:
	if is_open:
		return
	is_open = true
	opened_from = from
	page = Page.AUDIO
	item = 1
	col = 0
	listening = false
	_closing = false
	_press_left = 0
	_pressed = ""
	_feedback_left = 0
	_dragging = false
	_preview_t = 0.0
	frame = 0
	_clock = 0.0
	# Over the pause menu the game is already veiled: start at the full veil so nothing flashes.
	_fade = FADE_FRAMES if from == "pause" else 0
	_set_visible(true)
	_update_veil()


func close() -> void:
	if not is_open or _closing:
		return
	listening = false
	_closing = true
	_art.visible = false
	if opened_from == "pause":
		_finish_close()  # the pause menu's own veil takes over at once


func _finish_close() -> void:
	is_open = false
	_closing = false
	_set_visible(false)
	closed.emit()


func _set_visible(on: bool) -> void:
	_veil.visible = on
	_dim.visible = on and opened_from == "title"
	_art.visible = on


func _update_veil() -> void:
	(_veil.material as ShaderMaterial).set_shader_parameter("amount", float(_fade) / FADE_FRAMES)
	# The pause veil is made for the dark rooms; over the bright title page the screen needs a
	# second, deeper wash so the parchment and its menu words don't show around the panel.
	_dim.color = Color(DIM_COLOR, DIM_ALPHA * _fade / FADE_FRAMES)


# --- clock -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open:
		return
	_clock += delta
	var step := 1.0 / FPS
	while _clock >= step and is_open:
		_clock -= step
		_step_frame()
	if page == Page.TEXT:
		_preview_t += delta
	_art.queue_redraw()


func _step_frame() -> void:
	if _closing:
		_fade -= 1
		_update_veil()
		if _fade <= 0:
			_finish_close()
		return
	_fade = mini(_fade + 1, FADE_FRAMES)
	_update_veil()
	frame = (frame + 1) % 120
	if _feedback_left > 0:
		_feedback_left -= 1
	if _press_left > 0:
		_press_left -= 1
		if _press_left == 0:
			_activate_button(_pressed)


# --- model -------------------------------------------------------------------------------------

func rows() -> Array:
	if page == Page.CONTROLS:
		return Settings.REBINDABLE
	return ROWS[page]


func button_item() -> int:
	return rows().size() + 1


func _row(i: int) -> Dictionary:
	return ROWS[page][i - 1]


func _value(key: String):
	return Settings.get_value(SECTION[key], key)


func _choices(key: String) -> Array:
	if key == "speed":
		return Settings.TEXT_SPEEDS
	return range(1, Settings.max_scale() + 1)


func _row_disabled(r: Dictionary) -> bool:
	return r["key"] == "scale" and (Settings.get_value("display", "fullscreen") or _choices("scale").size() < 2)


# --- input -------------------------------------------------------------------------------------

## _input, not _unhandled_input: the screen sits over the title or the pause menu and must take
## every event before they see it.
func _input(event: InputEvent) -> void:
	if not is_open:
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if listening:
		_listen_input(event)
		return
	if event is InputEventMouseMotion:
		using_mouse = true
		_mouse_pos = _local_mouse(event)
		if _dragging:
			_drag_slider(_mouse_pos)
		elif _press_left == 0:
			_hover(_mouse_pos)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		using_mouse = true
		_mouse_pos = _local_mouse(event)
		if event.pressed:
			_click(_mouse_pos)
		else:
			_dragging = false
		return
	if _press_left > 0:
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_set_page(posmod(page - 1, 4))
			return
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_set_page(posmod(page + 1, 4))
			return
	if event.is_action_pressed("menu_back") or event.is_action_pressed("pause"):
		using_mouse = false
		item = button_item()
		col = 1
		_press("back")
	elif event.is_action_pressed("menu_accept"):
		using_mouse = false
		_accept()
	elif event.is_action_pressed("move_up", true):
		_move(-1)
	elif event.is_action_pressed("move_down", true):
		_move(1)
	elif event.is_action_pressed("move_left", true):
		_side(-1)
	elif event.is_action_pressed("move_right", true):
		_side(1)


func _move(dir: int) -> void:
	using_mouse = false
	item = clampi(item + dir, 0, button_item())
	if page == Page.CONTROLS and item == button_item():
		col = 1  # land on Back
	elif page == Page.CONTROLS and item > 0:
		col = clampi(col, 0, 1)


func _side(dir: int) -> void:
	using_mouse = false
	if item == 0:
		_set_page(posmod(page + dir, 4))
	elif item == button_item():
		if page == Page.CONTROLS:
			col = clampi(col + dir, 0, 1)
	elif page == Page.CONTROLS:
		col = clampi(col + dir, 0, Settings.KEY_SLOTS - 1)
	else:
		_change(_row(item), dir, false)


func _accept() -> void:
	if item == 0:
		item = 1
		col = 0
		_play_select()
	elif item == button_item():
		_press("reset" if page == Page.CONTROLS and col == 0 else "back")
	elif page == Page.CONTROLS:
		_start_listen()
	else:
		var r := _row(item)
		match r["type"]:
			"toggle", "choice":
				_change(r, 1, true)
			"slider":
				_play_select()


## Changes the row's value by one step in `dir`. Choices wrap only when chosen with Confirm.
func _change(r: Dictionary, dir: int, wrap: bool) -> void:
	if _row_disabled(r):
		return
	var key: String = r["key"]
	match r["type"]:
		"slider":
			var v := clampf(snappedf(float(_value(key)) + dir * 0.1, 0.1), 0.0, 1.0)
			if v != float(_value(key)):
				Settings.set_value("audio", key, v)
				_preview_sound(key)
		"toggle":
			Settings.set_value(SECTION[key], key, not _value(key))
			_play_select()
		"choice":
			var list := _choices(key)
			var i := list.find(_value(key))
			var j := posmod(i + dir, list.size()) if wrap else clampi(i + dir, 0, list.size() - 1)
			if j != i:
				Settings.set_value(SECTION[key], key, list[j])
				_preview_t = 0.0
				_play_select()


## Lets the player hear the level they just set.
func _preview_sound(key: String) -> void:
	if key == "voice":
		if _voice_sfx.stream:
			_voice_sfx.play()
	elif key != "music":  # the menu music is the music preview
		_play_select()


func _set_page(p: int) -> void:
	if p == page:
		return
	page = p as Page
	item = 0
	col = 0
	_preview_t = 0.0


func _press(what: String) -> void:
	_pressed = what
	_press_left = PRESS_FRAMES
	_play_select()


func _activate_button(what: String) -> void:
	_pressed = ""
	match what:
		"back":
			close()
		"reset":
			Settings.reset_keys()
			_feedback_left = FEEDBACK_FRAMES


func _play_select() -> void:
	_select_sfx.play()


# --- rebinding ---------------------------------------------------------------------------------

func _start_listen() -> void:
	listening = true
	_play_select()


func _listen_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		listening = false
		if code == KEY_ESCAPE:
			return  # Esc cancels
		Settings.rebind(Settings.REBINDABLE[item - 1][0], col, code)
		_play_select()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		listening = false
	elif event is InputEventMouseButton and event.pressed:
		listening = false


# --- mouse -------------------------------------------------------------------------------------

func _local_mouse(event: InputEventMouse) -> Vector2i:
	return Vector2i((_art.get_global_transform().affine_inverse() * event.position).floor())


func _tab_rect(i: int) -> Rect2i:
	return Rect2i(TAB_X[i], TAB_Y, TAB_SIZE.x, TAB_SIZE.y)


func _row_rect(i: int) -> Rect2i:
	if page == Page.CONTROLS:
		return Rect2i(ROW_X, KEYS_Y0 + (i - 1) * KEYS_PITCH, ROW_W, KEYS_PITCH)
	return Rect2i(ROW_X, ROW_Y0 + (i - 1) * ROW_PITCH - 3, ROW_W, ROW_PITCH)


func _button_rect(which: String) -> Rect2i:
	if page != Page.CONTROLS:
		return Rect2i(160 - BACK_W / 2, BTN_Y, BACK_W, 21)
	var x0 := 160 - (RESET_W + 8 + BACK_W) / 2
	if which == "reset":
		return Rect2i(x0, BTN_Y, RESET_W, 21)
	return Rect2i(x0 + RESET_W + 8, BTN_Y, BACK_W, 21)


func _key_slot_rect(i: int, slot: int) -> Rect2i:
	var y := KEYS_Y0 + (i - 1) * KEYS_PITCH
	return Rect2i(KEY_COL_X[slot] - 24, y, 48, 12)


## What is under the pen: [item, col] or [] for nothing.
func _hit(p: Vector2i) -> Array:
	for i in 4:
		if _tab_rect(i).grow_individual(0, 3, 0, 3).has_point(p):
			return [0, i]
	if page == Page.CONTROLS:
		if _button_rect("reset").has_point(p):
			return [button_item(), 0]
		if _button_rect("back").has_point(p):
			return [button_item(), 1]
		for i in range(1, button_item()):
			for s in Settings.KEY_SLOTS:
				if _key_slot_rect(i, s).has_point(p):
					return [i, s]
			if _row_rect(i).has_point(p):
				return [i, -1]
	else:
		if _button_rect("back").grow_individual(0, 3, 0, 3).has_point(p):
			return [button_item(), 1]
		for i in range(1, button_item()):
			if _row_rect(i).has_point(p):
				return [i, -1]
	return []


func _hover(p: Vector2i) -> void:
	var h := _hit(p)
	if h.is_empty() or h[0] == 0:
		return  # tabs change the page only on a click; leaving everything keeps the selection
	item = h[0]
	if h[1] >= 0:
		col = h[1]


func _click(p: Vector2i) -> void:
	var h := _hit(p)
	if h.is_empty() or _press_left > 0:
		return
	item = h[0]
	if item == 0:
		if h[1] != page:
			_set_page(h[1])
			_play_select()
		return
	if item == button_item():
		col = h[1]
		_press("reset" if page == Page.CONTROLS and col == 0 else "back")
		return
	if page == Page.CONTROLS:
		if h[1] >= 0:
			col = h[1]
			_start_listen()
		return
	var r := _row(item)
	match r["type"]:
		"slider":
			if Rect2i(CTRL_X - 4, _row_rect(item).position.y, CTRL_W + 8, ROW_PITCH).has_point(p):
				_dragging = true
				_drag_slider(p)
		"toggle":
			_change(r, 1, true)
		"choice":
			if p.x < CTRL_X + CTRL_W / 2:
				_change(r, -1, false)
			else:
				_change(r, 1, false)


func _drag_slider(p: Vector2i) -> void:
	if page != Page.AUDIO or item < 1 or item >= button_item():
		return
	var key: String = _row(item)["key"]
	var v := clampf(snappedf(float(p.x - CTRL_X - 4) / float(CTRL_W - 9), 0.1), 0.0, 1.0)
	if v != float(_value(key)):
		Settings.set_value("audio", key, v)
		_preview_sound(key)


# --- text --------------------------------------------------------------------------------------

func _glyph(c: String) -> Array:
	var g: Dictionary = FONT.data["glyphs"]
	return g.get(c, g[FONT.data["fallback"]])


func text_width(s: String, spacing := 1) -> int:
	var w := 0
	for c in s:
		w += int(_glyph(c)[2]) + spacing
	return maxi(w - spacing, 0)


## Draws `s` with its cap top at `pos` (ui_font: blit each glyph at y - 2), with the pause menu's
## 1 px ink shadow down and right.
func _text(s: String, pos: Vector2i, color: Color, shadow := true, spacing := 1) -> void:
	for pass_i in (2 if shadow else 1):
		var x := pos.x
		var off := Vector2i(1, 1) if (shadow and pass_i == 0) else Vector2i.ZERO
		var col_now := C_OUTLINE if (shadow and pass_i == 0) else color
		for c in s:
			var g := _glyph(c)
			if c != " ":
				_art.draw_texture_rect_region(FONT_TEX, Rect2(x + off.x, pos.y - 2 + off.y, g[2], 10),
						Rect2(g[0], g[1], g[2], 10), col_now)
			x += int(g[2]) + spacing


func _text_centered(s: String, cx: int, y: int, color: Color, shadow := true) -> void:
	_text(s, Vector2i(cx - text_width(s) / 2, y), color, shadow)


## Word-wrapped layout for the speed preview: [char, x, y] per character.
func _layout_text(text: String, wrap: int) -> Array:
	var out := []
	var x := 0
	var y := 0
	var space := int(_glyph(" ")[2]) + 1
	for word in text.split(" "):
		var w := text_width(word) + 1
		if x > 0 and x + space + w - 1 > wrap:
			x = 0
			y += int(FONT.data["lineAdvance"])
		elif x > 0:
			out.append([" ", x, y])
			x += space
		for c in word:
			out.append([c, x, y])
			x += int(_glyph(c)[2]) + 1
	return out


# --- drawing -----------------------------------------------------------------------------------

func _t(name: String) -> Texture2D:
	return _tex[name]


func _glow_step() -> int:
	return int(_glow[frame % 60])


func _draw_art() -> void:
	_draw_heading()
	for i in 4:
		_draw_tab(i)
	_art.draw_texture(_t("panel"), Vector2(PANEL_POS))
	_draw_ink()
	match page:
		Page.CONTROLS:
			_draw_controls()
		_:
			for i in range(1, button_item()):
				_draw_row(i)
			if page == Page.TEXT:
				_draw_preview()
			else:
				for part in SKY_PARTS:
					var src: Rect2i = part[0]
					_art.draw_texture_rect_region(SKY, Rect2(part[1], src.size), Rect2(src))
				_text_centered(HINTS[page], 160, 190, C_DIM, false)
	_draw_buttons()
	if using_mouse:
		_art.draw_texture(PEN, Vector2(_mouse_pos))


func _draw_ink() -> void:
	var k := frame / 3  # 10 Hz, like the pause menu
	var origin := Vector2i(k % 10, k / 10) * INK_FRAME
	for pool in INK_POOLS:
		var src: Rect2i = pool[0]
		_art.draw_texture_rect_region(INK_SHEET, Rect2(pool[1], src.size), Rect2(Vector2i(origin + src.position), src.size))


func _draw_heading() -> void:
	var title := "SETTINGS"
	var w := text_width(title, 3)
	var x := 160 - (w + 1) / 2
	_text(title, Vector2i(x, HEAD_Y), C_HEADING, true, 3)
	# the pause heading's ornaments: crescents 8 px from the letters, dashes running outwards
	_art.draw_texture(_t("heading_left"), Vector2(x - 8 - 30, HEAD_Y - 2))
	_art.draw_texture(_t("heading_right"), Vector2(x + w + 1 + 7 - 1, HEAD_Y - 2))


func _draw_tab(i: int) -> void:
	var r := _tab_rect(i)
	var name: String = PAGE_NAMES[i]
	var state := "normal"
	var current := i == page
	if current:
		state = "selected_%d" % (_glow_step() if item == 0 and not using_mouse else 0)
	_art.draw_texture(_t("tab_%s_%s" % [name, state]), Vector2(r.position - Vector2i(3, 3)))
	var label: String = PAGE_LABELS[i]
	var w := 7 + 4 + text_width(label)
	var x := r.position.x + (r.size.x - w) / 2
	var y := r.position.y + 6
	_art.draw_texture(_t("moon_%d" % i), Vector2(x, y))
	_text(label, Vector2i(x + 11, y), C_SELECTED if current else C_LABEL)


func _draw_band(r: Rect2i) -> void:
	_three_slice(_t("band"), Rect2i(r.position.x, r.position.y, r.size.x, 13))


## Draws a 3-slice texture (3 px caps, a 1 px stretch column) across `r` (height = texture height).
func _three_slice(tex: Texture2D, r: Rect2i) -> void:
	var h := tex.get_height()
	var w := tex.get_width()
	_art.draw_texture_rect_region(tex, Rect2(r.position.x, r.position.y, 3, h), Rect2(0, 0, 3, h))
	_art.draw_texture_rect_region(tex, Rect2(r.position.x + 3, r.position.y, r.size.x - 6, h), Rect2(3, 0, 1, h))
	_art.draw_texture_rect_region(tex, Rect2(r.end.x - 3, r.position.y, 3, h), Rect2(w - 3, 0, 3, h))


func _cursor(x: int, y: int) -> void:
	# the crescent "writes" like the title's pen: 1 px left every other half second
	var nudge := 0 if (frame / 15) % 2 == 0 else -1
	_art.draw_texture(_t("cursor_crescent"), Vector2(x + nudge, y))


func _draw_row(i: int) -> void:
	var r := _row(i)
	var y := ROW_Y0 + (i - 1) * ROW_PITCH  # cap top of the label
	var sel := item == i
	var disabled := _row_disabled(r)
	if sel:
		_draw_band(Rect2i(ROW_X, y - 3, ROW_W, 13))
		_cursor(ROW_X + 5, y)
	var col_label := C_DISABLED if disabled else (C_SELECTED if sel else C_LABEL)
	_text(r["label"], Vector2i(LABEL_X, y), col_label)
	var cy := y + 3  # control centre line
	match r["type"]:
		"slider":
			_draw_slider(float(_value(r["key"])), cy, sel)
		"toggle":
			var on: bool = _value(r["key"])
			var tex := _t("toggle_%s%s" % ["on" if on else "off", "_selected" if sel else ""])
			_art.draw_texture(tex, Vector2(CTRL_X - (1 if sel else 0), cy - 5 - (1 if sel else 0)))
			_text("On" if on else "Off", Vector2i(CTRL_X + 30, y), col_label)
		"choice":
			_draw_choice(r, y, sel, disabled)


func _draw_slider(v: float, cy: int, sel: bool) -> void:
	var x := CTRL_X
	_art.draw_texture(_t("slider_track"), Vector2(x, cy - 3))
	var span := CTRL_W - 9  # knob centre travels from x + 4 to x + 4 + span
	var kx := x + 4 + int(roundf(v * span))
	var ink := _t("slider_ink")
	var fill_w := kx - (x + 2)
	if fill_w > 0:  # ink fills the groove (rows 1-4) up to the knob
		_art.draw_texture_rect_region(ink, Rect2(x + 2, cy - 2, fill_w, 4), Rect2(1 if sel else 0, 0, 1, 4))
		_art.draw_texture_rect_region(ink, Rect2(kx - 1, cy - 2, 1, 4), Rect2(2, 0, 1, 4))
	# ticks every 10 %, gold on the selected row
	for t in 11:
		var tx := x + 4 + int(roundf(t * span / 10.0))
		var tick_col := C_GOLD if sel and t * 0.1 <= v + 0.001 else (C_DIM if sel else C_DISABLED)
		_art.draw_rect(Rect2(tx, cy + 5, 1, 1 if t % 5 else 2), tick_col)
	if sel:
		_art.draw_texture(_t("slider_knob_selected"), Vector2(kx - 5, cy - 5))
	else:
		_art.draw_texture(_t("slider_knob"), Vector2(kx - 4, cy - 4))
	var pct := "%d%%" % int(roundf(v * 100))
	_text(pct, Vector2i(282 - text_width(pct), cy - 3), C_SELECTED if sel else C_LABEL)


func _draw_choice(r: Dictionary, y: int, sel: bool, disabled: bool) -> void:
	var key: String = r["key"]
	var list := _choices(key)
	var i := list.find(_value(key))
	if i < 0:
		i = clampi(list.find(clampi(int(_value(key)), 1, list.size())), 0, list.size() - 1) if key == "scale" else 0
	var label: String = SPEED_LABELS[list[i]] if key == "speed" else "%dx" % list[i]
	var can_l := not disabled and i > 0
	var can_r := not disabled and i < list.size() - 1
	var cy := y + 3
	_art.draw_texture(_t("arrow_left_%s" % _arrow_state(can_l, sel)), Vector2(CTRL_X, cy - 4))
	_art.draw_texture(_t("arrow_right_%s" % _arrow_state(can_r, sel)), Vector2(CTRL_X + CTRL_W - 5, cy - 4))
	var col_v := C_DISABLED if disabled else (C_SELECTED if sel else C_LABEL)
	_text_centered(label, CTRL_X + CTRL_W / 2, y, col_v)
	if key == "scale":
		var note := "Fullscreen" if Settings.get_value("display", "fullscreen") else "%dx%d" % [640 * list[i], 480 * list[i]]
		_text(note, Vector2i(CTRL_X + CTRL_W + 8, y), C_DISABLED if disabled else (C_LABEL if sel else C_DIM), false)


func _arrow_state(enabled: bool, sel: bool) -> String:
	if not enabled:
		return "disabled"
	return "selected" if sel else "normal"


func _draw_preview() -> void:
	var r := PREVIEW_RECT
	_nine_slice(BOX, r, 8)
	var cps := Settings.text_chars_per_second()
	var n := _preview_layout.size()
	var shown := n
	if cps > 0.0:
		var t := fmod(_preview_t, n / cps + 1.5)  # type the line, hold it 1.5 s, start again
		shown = mini(int(t * cps), n)
	for k in shown:
		var ch: Array = _preview_layout[k]
		if ch[0] == " ":
			continue
		var g := _glyph(ch[0])
		_art.draw_texture_rect_region(FONT_TEX, Rect2(r.position.x + 9 + ch[1], r.position.y + 9 + ch[2] - 2, g[2], 10),
				Rect2(g[0], g[1], g[2], 10), C_INK)
	_text_centered("This is how fast the talk box types.", 160, 164, C_DIM, false)


func _nine_slice(tex: Texture2D, r: Rect2i, m: int) -> void:
	var src: Vector2 = tex.get_size()
	var xs := [0, m, src.x - m, src.x]
	var ys := [0, m, src.y - m, src.y]
	var dx := [r.position.x, r.position.x + m, r.end.x - m, r.end.x]
	var dy := [r.position.y, r.position.y + m, r.end.y - m, r.end.y]
	for j in 3:
		for i in 3:
			_art.draw_texture_rect_region(tex, Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j]),
					Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]))


func _draw_controls() -> void:
	var hy := 73
	if listening:
		var a: String = Settings.REBINDABLE[item - 1][1]
		var blink := (frame / 8) % 2 == 0
		_text_centered("Press a key for %s   (Esc cancels)" % a, 160, hy, C_GOLD if blink else C_LABEL)
	elif _feedback_left > 0:
		_text_centered("Keys reset to the defaults", 160, hy, C_GOLD)
	else:
		_text("Action", Vector2i(LABEL_X, hy), C_DIM, false)
		_text_centered("Key", KEY_COL_X[0], hy, C_DIM, false)
		_text_centered("Also", KEY_COL_X[1], hy, C_DIM, false)
		_text_centered("Pad", PAD_COL_X, hy, C_DIM, false)
	for i in range(1, button_item()):
		var a: Array = Settings.REBINDABLE[i - 1]
		var y := KEYS_Y0 + (i - 1) * KEYS_PITCH
		var sel := item == i
		if sel:
			_draw_band(Rect2i(ROW_X, y - 1, ROW_W, 13))
			_cursor(ROW_X + 5, y + 2)
		_text(a[1], Vector2i(LABEL_X, y + 2), C_SELECTED if sel else C_LABEL)
		var keys := Settings.keys_of(a[0])
		for s in Settings.KEY_SLOTS:
			var label := Settings.key_label(keys[s]) if s < keys.size() else "-"
			var state := "normal"
			if sel and s == col:
				state = "listen" if listening else "selected"
			if state == "listen":
				label = ["", ".", "..", "..."][(frame / 6) % 4]
			_draw_cap("keycap_" + state, label, KEY_COL_X[s], y, state)
		if keys.size() > Settings.KEY_SLOTS:  # more keys than slots (Confirm: Space and Z too)
			_text("+%d" % (keys.size() - Settings.KEY_SLOTS), Vector2i(KEY_COL_X[1] + 28, y + 2), C_DIM, false)
		var pad := Settings.pad_label(a[0])
		if pad != "":
			_draw_cap("keycap_pad", pad, PAD_COL_X, y, "pad")


func _draw_cap(tex_name: String, label: String, cx: int, y: int, state: String) -> void:
	var w := maxi(text_width(label) + 8, 15)
	var x := cx - w / 2
	_three_slice(_t(tex_name), Rect2i(x, y, w, 11))
	var col_t := C_KEY_INK  # dark ink on the silver keycaps
	if state == "listen":
		col_t = C_GOLD
	elif state == "pad":
		col_t = C_LABEL  # gamepad buttons are dark caps with light labels (shown, not rebindable)
	_text(label, Vector2i(cx - text_width(label) / 2, y + 2), col_t, state == "pad")


func _draw_buttons() -> void:
	var on_buttons := item == button_item()
	var list := ["reset", "back"] if page == Page.CONTROLS else ["back"]
	for which in list:
		var r := _button_rect(which)
		var sel: bool = on_buttons and ((which == "reset") == (page == Page.CONTROLS and col == 0))
		var state := "normal"
		if _pressed == which:
			state = "pressed"
		elif sel:
			state = "selected_%d" % _glow_step()
		_art.draw_texture(_t("button_%s_%s" % [which, state]), Vector2(r.position - Vector2i(3, 3)))
		var label := "Back" if which == "back" else "Reset keys"
		var ty := r.position.y + 7 + (1 if state == "pressed" else 0)
		var col_t := C_SELECTED if state != "normal" else C_LABEL
		var w := text_width(label)
		var tx := r.position.x + (r.size.x - w) / 2
		_text(label, Vector2i(tx, ty), col_t)
		if sel and state != "pressed":  # the pause plaques' crescents, 8 px from the text
			_art.draw_texture(_t("cursor_crescent"), Vector2(tx - 8 - 4, ty))
			_art.draw_texture(_t("cursor_crescent_right"), Vector2(tx + w + 1 + 8, ty))
