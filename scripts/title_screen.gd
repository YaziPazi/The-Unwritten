extends Node2D
## Title screen, ported from the Roblox build. All positions and timings come from
## art/title/title_layout.json. Everything is drawn at 1x on the 320x240 canvas from a
## 10 Hz tick on an 80-tick loop, so the animation is stepped like the original.
## The scene root is scaled 2x, so the 320x240 screen fills the 640x480 canvas.

const LAYOUT: JSON = preload("res://art/title/title_layout.json")
const TICK_RATE := 10.0
const BLINK_TICKS := 8  # the chosen option blinks for 0.8 s
const SELECT_VOLUME := 0.6
const MUSIC_VOLUME := 0.35

# Text widths of the four labels in ui_font.png (glyph widths + 1 px spacing), for the menu sparkle.
const LABEL_W := [49, 44, 43, 37]
const MOTE_COLOURS := ["3a1410", "a85a1c", "e08a2a", "ffbf4d"]
# Ink drip under the selected option: ink, then fading into the page.
const DRIP_COLOURS := ["1a1824", "3a3348", "6d6478", "9a90a6"]

const SKY := preload("res://art/title/01_sky.png")
const ROOM := preload("res://art/title/02_room_glow0.png")
const GLOW := [null, preload("res://art/title/03_glow1_changed_pixels.png"), preload("res://art/title/03_glow2_changed_pixels.png")]
const LOGO := preload("res://art/title/04_logo.png")
const PAGE_INK := preload("res://art/title/05_page_ink.png")
const FLAME := preload("res://art/title/anim_flame_15x24_x8.png")
const STEAM := preload("res://art/title/anim_steam_16x36_x10.png")
const PAGE_CORNER := preload("res://art/title/anim_page_corner_18x18_x4.png")
const PROTAGONIST := preload("res://art/title/anim_protagonist_seated_24x32_x63.png")
# The wheeling star field in the window, including the star sparkles. title_layout.json does not
# describe it, so it was rebuilt pixel for pixel from references/previews/title_screen.gif.
# 87x91 frames at (118, 5), each followed by a 1 px transparent gutter so neighbours cannot bleed in.
const SKY_STARS := preload("res://art/title/anim_sky_stars_from_preview_x80.png")
const SKY_STARS_RECT := Rect2i(118, 5, 87, 91)
const GLINT := preload("res://art/title/anim_glint_5x5_x4.png")
const MENU_SPARKLE := preload("res://art/title/anim_menu_sparkle_5x5_x4.png")
const PEN := preload("res://art/title/ui_pen_cursor.png")
const MENU_NORMAL := [
	preload("res://art/title/menu_0_new_game_normal.png"),
	preload("res://art/title/menu_1_continue_normal.png"),
	preload("res://art/title/menu_2_settings_normal.png"),
	preload("res://art/title/menu_3_credits_normal.png"),
]
const MENU_SELECTED := [
	preload("res://art/title/menu_0_new_game_selected.png"),
	preload("res://art/title/menu_1_continue_selected.png"),
	preload("res://art/title/menu_2_settings_selected.png"),
	preload("res://art/title/menu_3_credits_selected.png"),
]

var tick := 0  # 0..loop_ticks-1
var selected := 0
var using_mouse := false  # last input was the mouse: the pen follows it instead of sitting at the row
var _clock := 0.0
var _blink_left := 0  # ticks of confirm blink still to show; input is ignored meanwhile
var _mouse_pos := Vector2i.ZERO
var _data: Dictionary
var _menu: Dictionary
var _strip_index := {}  # "state|nearN|farN" -> frame in the protagonist strip
var _select_sfx: AudioStreamPlayer
var _music: AudioStreamPlayer


func _ready() -> void:
	Ambience.play("")
	# Debug only: `godot --path . -- --combat` opens the combat test room (tests/ is not exported).
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--combat") \
			and ResourceLoader.exists("res://tests/combat_proto.tscn"):
		get_tree().change_scene_to_file.call_deferred("res://tests/combat_proto.tscn")
	_data = LAYOUT.data
	_menu = _data["menu"]
	var order: Array = _data["protagonist"]["strip_order"]
	for i in order.size():
		_strip_index[order[i]] = i
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().auto_accept_quit = false

	_select_sfx = AudioStreamPlayer.new()
	_select_sfx.stream = preload("res://audio/menu_select.ogg")
	_select_sfx.volume_db = linear_to_db(SELECT_VOLUME)
	_select_sfx.bus = &"SFX"
	add_child(_select_sfx)
	_music = AudioStreamPlayer.new()
	_music.stream = preload("res://audio/menu_music.ogg")  # looping is set in its import settings
	_music.volume_db = linear_to_db(MUSIC_VOLUME)
	_music.bus = &"Music"
	add_child(_music)
	_music.play()


## Closing the window here: stop the music and let the audio server let go of it before quitting,
## otherwise Godot reports the still-playing stream as leaked at exit.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _music:
		_music.stop()
		await get_tree().create_timer(0.1).timeout  # a few audio mixes
		get_tree().quit()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


func _process(delta: float) -> void:
	_clock += delta
	var step := 1.0 / TICK_RATE
	while _clock >= step:
		_clock -= step
		_advance_tick()
	queue_redraw()


func _advance_tick() -> void:
	tick = (tick + 1) % int(_data["loop_ticks"])
	if _blink_left > 0:
		_blink_left -= 1
		if _blink_left == 0:
			_activate(selected)


func _unhandled_input(event: InputEvent) -> void:
	if SettingsMenu.is_open:
		return  # the Settings screen takes the input while it is open
	if event is InputEventMouseMotion:
		using_mouse = true
		_mouse_pos = _local_mouse(event)
		var row := _row_at(_mouse_pos)
		if row >= 0 and _blink_left == 0:
			selected = row
		return
	if _blink_left > 0 or SceneManager.busy:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var row := _row_at(_local_mouse(event))
		if row >= 0:
			selected = row
			_confirm()
		return
	if event.is_action_pressed("move_up"):
		_move(-1)
	elif event.is_action_pressed("move_down"):
		_move(1)
	elif event.is_action_pressed("menu_accept"):
		using_mouse = false
		_confirm()


func _move(dir: int) -> void:
	using_mouse = false
	var count: int = _menu["items"].size()
	selected = (selected + dir + count) % count


func _confirm() -> void:
	_select_sfx.play()
	_blink_left = BLINK_TICKS


func _activate(index: int) -> void:
	match index:
		0:  # New Game
			Story.start_new_game()
		1:  # Continue
			if not SaveGame.continue_game():
				print("Continue: no save yet.")
		2:  # Settings: Back returns here with Settings still selected
			SettingsMenu.open("title")
		3:
			print("Credits: not built yet.")


## Mouse position in this screen's 320x240 pixels (the root is scaled 2x).
func _local_mouse(event: InputEventMouse) -> Vector2i:
	return Vector2i((get_global_transform().affine_inverse() * event.position).floor())


func _row_at(p: Vector2i) -> int:
	var r: Array = _menu["row_rect"]
	for i in _menu["items"].size():
		var rect := Rect2i(r[0], r[1] + i * int(_menu["pitch"]), r[2], r[3])
		if rect.has_point(p):
			return i
	return -1


func _row_y(i: int) -> int:
	return int(_menu["y0"]) + i * int(_menu["pitch"])


func _draw() -> void:
	var ambient := tick % int(_data["ambient_loop_ticks"])
	draw_texture(SKY, Vector2.ZERO)
	var sky := SKY_STARS_RECT
	draw_texture_rect_region(SKY_STARS, Rect2(sky), Rect2(tick * (sky.size.x + 1), 0, sky.size.x, sky.size.y))
	draw_texture(ROOM, Vector2.ZERO)

	var flame: Dictionary = _data["flame"]
	var flame_frame: int = flame["seq"][ambient]
	var glow_step: int = flame["glow_step_per_frame"][flame_frame]
	if glow_step > 0:
		draw_texture(GLOW[glow_step], Vector2.ZERO)
	_draw_cell(FLAME, Vector2i(15, 24), flame_frame, _v(flame["pos"]))
	_draw_cell(STEAM, Vector2i(16, 36), (tick / 2) % 10, _v(_data["steam"]["pos"]))

	var p: Dictionary = _data["protagonist"]
	var st: Array = p["state_per_tick"][tick]
	var key := "%s|near%d|far%d" % [st[0], st[1], st[2]]
	_draw_cell(PROTAGONIST, Vector2i(24, 32), _strip_index[key], _v(p["pos"]))

	var eyes: Dictionary = _data["watcher_eyes"]
	if eyes["enabled"]:
		_draw_watcher(_v(eyes["pos"]), int(eyes["state_per_tick"][tick]))
	for m in _data["motes"]["points_per_tick"][tick]:
		_pixel(m[0], m[1], MOTE_COLOURS[m[2]])

	draw_texture(PAGE_INK, Vector2.ZERO)
	draw_texture(LOGO, _v(_data["logo_pos"]))
	var corner: Dictionary = _data["page_corner"]
	var cseq: Array = corner["seq"]
	_draw_cell(PAGE_CORNER, Vector2i(18, 18), cseq[tick] if tick < cseq.size() else 0, _v(corner["pos"]))
	var glint: Dictionary = _data["glint"]
	_draw_spark(GLINT, _v(glint["pos"]), tick - int(glint["t0"]))

	if not SettingsMenu.is_open:  # under the Settings screen the menu words would ghost through
		_draw_menu(ambient)


func _draw_menu(ambient: int) -> void:
	var x := int(_menu["x"])
	var off: Array = _menu["option_sprite_offset"]
	for i in _menu["items"].size():
		var tex: Texture2D = MENU_NORMAL[i]
		if i == selected and not (_blink_left > 0 and _blink_left % 2 == 1):
			tex = MENU_SELECTED[i]
		draw_texture(tex, Vector2(x + int(off[0]), _row_y(i) + int(off[1])))

	var y := _row_y(selected)
	var drip_dy := y - _row_y(0)  # drip data is authored for the first row
	for d in _menu["drip_points_per_tick"][ambient]:
		_pixel(d[0], int(d[1]) + drip_dy, DRIP_COLOURS[d[2]])
	_draw_spark(MENU_SPARKLE, Vector2(x + LABEL_W[selected] + 14, y - 5), ambient - 12)

	if using_mouse:
		draw_texture(PEN, Vector2(_mouse_pos))
	else:
		var co: Array = _menu["cursor_offset"]
		var nudge := (tick / 10) % 2  # the pen "writes": 1 px right every other 10 ticks
		draw_texture(PEN, Vector2(x + int(co[0]) - 5 + nudge, y + int(co[1])))


## Draws frame `k` of SPARK_SEQ from a 5x5x4 strip; nothing outside the sequence.
func _draw_spark(tex: Texture2D, pos: Vector2, k: int) -> void:
	var seq: Array = _menu["spark_seq"]
	if k >= 0 and k < seq.size():
		_draw_cell(tex, Vector2i(5, 5), seq[k], pos)


## Two amber eyes in the dark bookshelf: 0 hidden, 1 half open, 2 open.
func _draw_watcher(pos: Vector2i, state: int) -> void:
	for ex in [0, 1, 5, 6]:
		if state == 1:
			_pixel(pos.x + ex, pos.y + 1, MOTE_COLOURS[1])
		elif state == 2:
			_pixel(pos.x + ex, pos.y, MOTE_COLOURS[3])
			_pixel(pos.x + ex, pos.y + 1, MOTE_COLOURS[2])


func _draw_cell(tex: Texture2D, cell: Vector2i, frame: int, pos: Vector2) -> void:
	draw_texture_rect_region(tex, Rect2(pos, cell), Rect2(frame * cell.x, 0, cell.x, cell.y))


func _pixel(x: int, y: int, hex: String) -> void:
	draw_rect(Rect2(x, y, 1, 1), Color(hex))


func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])
