extends Node2D
## Title screen, built from art/title/ layers and title_layout.json.
## Runs on a 10 ticks/s clock with an 80-tick loop: candle flame + glow, steam, page corner,
## seated Inky (state table), dust motes. Menu: New Game, Continue, Settings, Credits.
## Input: W/S, arrows, D-pad to move; Enter, Space, Z, pad A or interact to choose; mouse/touch
## hover and click/tap on a row. The chosen option blinks for 0.8 s, then New Game fades to the lobby.
## Continue, Settings and Credits blink but have nothing behind them yet (no save system or screens).
##
## Not ported yet: the star sparkles, the glint, the watcher eyes and the menu ink drips.

const DIR := "res://art/title/"
const LOBBY := "res://scenes/rooms/lobby.tscn"
const ITEM_FILES := ["new_game", "continue", "settings", "credits"]
const TICK := 0.1
const BLINK_TIME := 0.8

var selected := 0
var choosing := false          # true during the 0.8 s blink
var chosen := -1

var _layout: Dictionary
var _time := 0.0
var _tick := -1
var _blink_t := 0.0

var _glow1: Sprite2D
var _glow2: Sprite2D
var _flame: Sprite2D
var _steam: Sprite2D
var _corner: Sprite2D
var _inky: Sprite2D
var _motes: Node2D
var _items: Array[Sprite2D] = []
var _normal_tex: Array[Texture2D] = []
var _selected_tex: Array[Texture2D] = []
var _cursor: Sprite2D
var _strip_index := {}
var _sfx: AudioStreamPlayer
var _music: AudioStreamPlayer


func _ready() -> void:
	_layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "title_layout.json"))
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(320, 240)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE   # let clicks / taps reach the menu
	add_child(black)
	_layer("01_sky.png")
	_layer("02_room_glow0.png")
	_glow1 = _layer("03_glow1_changed_pixels.png")
	_glow2 = _layer("03_glow2_changed_pixels.png")
	_layer("05_page_ink.png")
	_layer("04_logo.png", Vector2(_layout["logo_pos"][0], _layout["logo_pos"][1]))
	_flame = _strip("anim_flame_15x24_x8.png", 15, 24, _layout["flame"]["pos"])
	_steam = _strip("anim_steam_16x36_x10.png", 16, 36, _layout["steam"]["pos"])
	_corner = _strip("anim_page_corner_18x18_x4.png", 18, 18, _layout["page_corner"]["pos"])
	_inky = _strip("anim_protagonist_seated_24x32_x63.png", 24, 32, _layout["protagonist"]["pos"])
	var order: Array = _layout["protagonist"]["strip_order"]
	for i in order.size():
		_strip_index[order[i]] = i
	_motes = Node2D.new()
	_motes.draw.connect(_draw_motes)
	add_child(_motes)

	var menu: Dictionary = _layout["menu"]
	for i in ITEM_FILES.size():
		var base: String = DIR + "menu_%d_%s_" % [i, ITEM_FILES[i]]
		_normal_tex.append(load(base + "normal.png"))
		_selected_tex.append(load(base + "selected.png"))
		var s := Sprite2D.new()
		s.centered = false
		s.position = Vector2(menu["x"] + menu["option_sprite_offset"][0],
				menu["y0"] + menu["pitch"] * i + menu["option_sprite_offset"][1])
		add_child(s)
		_items.append(s)
	_cursor = Sprite2D.new()
	_cursor.centered = false
	_cursor.texture = load(DIR + "ui_pen_cursor.png")
	add_child(_cursor)
	_refresh_menu()

	_sfx = AudioStreamPlayer.new()
	_sfx.stream = load("res://audio/menu_select.ogg")
	_sfx.volume_db = linear_to_db(0.6)
	add_child(_sfx)
	_music = AudioStreamPlayer.new()
	var music: AudioStreamOggVorbis = load("res://audio/menu_music.ogg")
	music.loop = true
	_music.stream = music
	_music.volume_db = linear_to_db(0.35)
	add_child(_music)
	_music.play()
	_update_tick(0)


func _layer(file: String, pos := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(DIR + file)
	s.centered = false
	s.position = pos
	add_child(s)
	return s


func _strip(file: String, w: int, h: int, pos: Array) -> Sprite2D:
	var s := _layer(file, Vector2(pos[0], pos[1]))
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, w, h)
	return s


func _process(delta: float) -> void:
	_time += delta
	var t := int(_time / TICK)
	if t != _tick:
		_update_tick(t)
	if choosing:
		_blink_t += delta
		# Stepped blink at the 10 Hz clock.
		var on := int(_blink_t / TICK) % 2 == 0
		_items[chosen].texture = _selected_tex[chosen] if on else _normal_tex[chosen]
		if _blink_t >= BLINK_TIME:
			choosing = false
			_refresh_menu()
			_activate(chosen)


func _update_tick(t: int) -> void:
	_tick = t
	var loop: int = int(_layout["loop_ticks"])
	var k := t % loop
	var flame: Dictionary = _layout["flame"]
	var fseq: Array = flame["seq"]
	var ff: int = fseq[k % fseq.size()]
	_flame.region_rect.position.x = ff * 15
	var glow: int = flame["glow_step_per_frame"][ff]
	_glow1.visible = glow == 1
	_glow2.visible = glow == 2
	_steam.region_rect.position.x = ((t / 2) % 10) * 16
	var cseq: Array = _layout["page_corner"]["seq"]
	_corner.region_rect.position.x = (cseq[k] if k < cseq.size() else 0) * 18
	var states: Array = _layout["protagonist"]["state_per_tick"]
	var st: Array = states[k % states.size()]
	var key := "%s|near%d|far%d" % [st[0], st[1], st[2]]
	_inky.region_rect.position.x = int(_strip_index.get(key, 0)) * 24
	_motes.queue_redraw()


func _draw_motes() -> void:
	var motes: Dictionary = _layout["motes"]
	var per_tick: Array = motes["points_per_tick"]
	var colours: Array = motes["colours"]
	for p in per_tick[_tick % per_tick.size()]:
		_motes.draw_rect(Rect2(p[0], p[1], 1, 1), Color(colours[p[2]]))


func _refresh_menu() -> void:
	var menu: Dictionary = _layout["menu"]
	for i in _items.size():
		_items[i].texture = _selected_tex[i] if i == selected else _normal_tex[i]
	_cursor.position = Vector2(menu["x"] + menu["cursor_offset"][0],
			menu["y0"] + menu["pitch"] * selected + menu["cursor_offset"][1])


func _unhandled_input(event: InputEvent) -> void:
	if choosing or chosen == 0 or SceneManager.busy:
		return
	if event.is_action_pressed("move_up"):
		_select((selected + 3) % 4)
	elif event.is_action_pressed("move_down"):
		_select((selected + 1) % 4)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or event.is_action_pressed("jump") or _is_key(event, KEY_Z):
		_choose(selected)
	elif event is InputEventMouseMotion:
		var row := _row_at(event.position)
		if row >= 0 and row != selected:
			_select(row)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var row := _row_at(event.position)
		if row >= 0:
			_select(row)
			_choose(row)


func _is_key(event: InputEvent, code: Key) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == code


## Menu row under a point in canvas (320x240) coordinates, or -1.
func _row_at(p: Vector2) -> int:
	# Event positions are already in 320x240 canvas pixels.
	var menu: Dictionary = _layout["menu"]
	var r: Array = menu["row_rect"]
	for i in 4:
		if Rect2(r[0], r[1] + menu["pitch"] * i, r[2], r[3]).has_point(p):
			return i
	return -1


func _select(i: int) -> void:
	selected = i
	_refresh_menu()


func _choose(i: int) -> void:
	selected = i
	chosen = i
	choosing = true
	_blink_t = 0.0
	_refresh_menu()
	_sfx.play()


func _activate(i: int) -> void:
	if i == 0:
		SceneManager.change_room(LOBBY, "start")
	else:
		chosen = -1   # Continue / Settings / Credits: nothing to open yet.
