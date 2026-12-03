extends CanvasLayer
## Pause menu (autoload "PauseMenu"). The art is final and locked: this only places the sprites
## given by art/pause/pause_layout.json and art/pause/inky_cushion/inky_cushion_layout.json,
## following art/pause/BUILD_NOTES.md. Runs on a 30 fps frame clock with a 120-frame loop.
## It can open only while the current scene is in the "pausable" group, and not during a fade or a
## talk scene. The Art node is scaled 2x, so the 320x240 menu fills the 640x480 canvas.

const LAYOUT: JSON = preload("res://art/pause/pause_layout.json")
const INKY_LAYOUT: JSON = preload("res://art/pause/inky_cushion/inky_cushion_layout.json")
const ART := "res://art/pause/"
const TITLE := "res://scenes/title_screen.tscn"
const FPS := 30.0
const FADE_FRAMES := 6
const PRESS_FRAMES := 2
const SAVE_FEEDBACK_FRAMES := 36
const SELECT_VOLUME := 0.6

const NAMES := ["resume", "save", "settings", "main_menu"]
enum { RESUME, SAVE, SETTINGS, MAIN_MENU }
enum State { CLOSED, OPEN, CLOSING }

# Save feedback: a 4 px gold glint along Save's top edge, then a 2 px spark at its right end.
const GLINT_COLOURS := ["c08a2c", "fff0a8", "ffffff", "fff0a8"]
const SPARK_COLOURS := ["e9bc52", "fff0a8"]
const SPARK_AFTER := 30  # spark shows on feedback frames after this one

# Inky on the cushion.
const HEAD_PIVOT := Vector2(68, 188)
const POSES := ["idle", "idle__right", "right", "right__up_right", "up_right", "up_right__up", "up"]  # odd = in-betweens
const POSE_STEP_FRAMES := 3
const MOUSE_IDLE_FRAMES := 24
const KICK := [1, 1, 2, 2, 1, 1]  # leg pose per 3-frame title tick: mid, mid, out, out, mid, mid
const NEAR_KICK_FRAMES := [24, 84]
const FAR_KICK_DELAY := 9
const PAT_FRAMES := [50, 51, 52, 56, 57, 58]
const BLINK_FRAMES := [70, 71, 72, 73]
const BREATH_FROM := 33  # head 1 px down when f % 60 >= 33
const NOD_FRAMES := 2

var state := State.CLOSED
var frame := 0  # 0..loop_frames-1
var selected := RESUME
var using_mouse := false

var _data: Dictionary
var _final: Dictionary
var _loop := 120
var _clock := 0.0
var _fade := 0  # veil frames shown, 0..FADE_FRAMES
var _middle_col := SAVE  # remembers Save/Settings when moving through the middle row
var _press_left := 0
var _pressed := -1
var _feedback_left := 0
var _save_ok := false
var _mouse_pos := Vector2i.ZERO
var _mouse_still := 0
var _pose := 2  # index into POSES
var _pose_timer := 0
var _tex := {}
var _body_pos: Vector2
var _head_dy := {}

@onready var _veil: ColorRect = $Veil
@onready var _art: Node2D = $Art
@onready var _select_sfx: AudioStreamPlayer = $SelectSfx


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_data = LAYOUT.data
	_final = _data["final"]
	_loop = int(_data["loop_frames"])
	var inky: Dictionary = INKY_LAYOUT.data
	_body_pos = Vector2(inky["screen_pos_of_body_sprite"][0], inky["screen_pos_of_body_sprite"][1])
	var head_topleft: Dictionary = inky["head"]["topleft_in_body_sprite"]
	for pose in head_topleft:
		_head_dy[pose] = int(head_topleft[pose][1])
	_load_textures()
	_select_sfx.volume_db = linear_to_db(SELECT_VOLUME)
	_art.draw.connect(_draw_art)
	_set_visible(false)


## Textures by path under art/pause/ (sprite names may omit "sprites/"). All are loaded in _ready():
## a texture first loaded inside a draw callback shows up as a white box.
func _tx(file: String) -> Texture2D:
	if not file.contains("/"):
		file = "sprites/" + file
	return _tex[file]


func _load_textures() -> void:
	for file in ResourceLoader.list_directory(ART + "sprites"):
		if file.ends_with(".png"):
			_tex["sprites/" + file] = load(ART + "sprites/" + file)


# --- open / close -------------------------------------------------------------

func open() -> void:
	var scene := get_tree().current_scene
	if state != State.CLOSED or scene == null or not scene.is_in_group("pausable") \
			or SceneManager.busy or Talk.active:
		return
	# The room's own lock too (the library blocks input while Inky climbs the ladder): pausing there
	# would let Main Menu free the room while its climb coroutine still waits on a timer.
	if scene.has_method("input_blocked") and scene.input_blocked():
		return
	state = State.OPEN
	frame = 0
	_clock = 0.0
	_fade = 0
	selected = RESUME
	_middle_col = SAVE
	_press_left = 0
	_pressed = -1
	_feedback_left = 0
	_pose = POSES.find("right")
	_pose_timer = 0
	_mouse_still = MOUSE_IDLE_FRAMES
	get_tree().paused = true
	_set_visible(true)
	_update_veil()


func close() -> void:
	if state == State.OPEN:
		state = State.CLOSING  # plaques vanish now, the veil fades out
		_art.visible = false


func _finish_close() -> void:
	state = State.CLOSED
	_set_visible(false)
	get_tree().paused = false


func _set_visible(on: bool) -> void:
	_veil.visible = on
	_art.visible = on


func _update_veil() -> void:
	(_veil.material as ShaderMaterial).set_shader_parameter("amount", float(_fade) / FADE_FRAMES)


# --- clock --------------------------------------------------------------------

func _process(delta: float) -> void:
	if state == State.CLOSED or SettingsMenu.is_open:
		return
	_clock += delta
	var step := 1.0 / FPS
	while _clock >= step and state != State.CLOSED:
		_clock -= step
		_step_frame()
	_art.queue_redraw()


func _step_frame() -> void:
	if state == State.CLOSING:
		_fade -= 1
		_update_veil()
		if _fade <= 0:
			_finish_close()
		return
	_fade = mini(_fade + 1, FADE_FRAMES)
	_update_veil()
	frame = (frame + 1) % _loop
	_mouse_still += 1
	if _feedback_left > 0:
		_feedback_left -= 1
	if _press_left > 0:
		_press_left -= 1
		if _press_left == 0:
			_activate(_pressed)
	_step_pose()


func _step_pose() -> void:
	_pose_timer += 1
	var target := POSES.find(_target_pose())
	if _pose != target and _pose_timer >= POSE_STEP_FRAMES:
		_pose += signi(target - _pose)
		_pose_timer = 0


# --- input --------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if SettingsMenu.is_open:
		return  # the Settings screen (opened from here) takes the input
	if state == State.CLOSED:
		var scene := get_tree().current_scene
		if event.is_action_pressed("pause") and not (scene != null and scene.has_method("pause_event_allowed") \
				and not scene.pause_event_allowed(event)):
			open()
			if state == State.OPEN:
				get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if state != State.OPEN:
		return
	if event is InputEventMouseMotion:
		using_mouse = true
		_mouse_still = 0
		_mouse_pos = _local_mouse(event)
		var hit := _option_at(_mouse_pos)
		if hit >= 0 and _press_left == 0:
			selected = hit
		return
	if event.is_action_pressed("pause"):
		close()
		return
	if _press_left > 0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _option_at(_local_mouse(event))
		if hit >= 0:
			selected = hit
			_press(hit)
	elif event.is_action_pressed("menu_back"):
		_keyboard()
		selected = RESUME
		_press(RESUME)
	elif event.is_action_pressed("menu_accept"):
		_keyboard()
		_press(selected)
	elif event.is_action_pressed("move_up"):
		_nav_row(-1)
	elif event.is_action_pressed("move_down"):
		_nav_row(1)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		_keyboard()
		if selected == SAVE or selected == SETTINGS:
			selected = SETTINGS if selected == SAVE else SAVE
			_middle_col = selected


func _keyboard() -> void:
	using_mouse = false


func _nav_row(dir: int) -> void:
	_keyboard()
	var rows: Array = _data["nav"]["rows"]
	var row := 0
	for r in rows.size():
		if rows[r].any(func(i): return int(i) == selected):  # JSON numbers are floats
			row = r
	row = clampi(row + dir, 0, rows.size() - 1)
	selected = _middle_col if rows[row].size() > 1 else int(rows[row][0])
	if selected == SAVE or selected == SETTINGS:
		_middle_col = selected


## Mouse position in the menu's 320x240 pixels.
func _local_mouse(event: InputEventMouse) -> Vector2i:
	return Vector2i((_art.get_global_transform().affine_inverse() * event.position).floor())


func _option_at(p: Vector2i) -> int:
	var rects: Dictionary = _data["input"]["touch_hit_rects"]
	var options: Array = _data["options"]
	for i in options.size():
		var r: Array = rects[options[i]["name"]]
		if Rect2i(r[0], r[1], r[2], r[3]).has_point(p):
			return i
	return -1


func _press(index: int) -> void:
	if index == SAVE and _feedback_left > 0:
		return  # still showing the last save result
	_pressed = index
	_press_left = PRESS_FRAMES
	_select_sfx.play()  # this node runs while the game is paused, so the sound does too


func _activate(index: int) -> void:
	_pressed = -1
	match index:
		RESUME:
			close()
		SAVE:
			_save_ok = SaveGame.save_current()
			_feedback_left = SAVE_FEEDBACK_FRAMES
		SETTINGS:
			_open_settings()
		MAIN_MENU:
			state = State.CLOSED
			_set_visible(false)
			get_tree().paused = false
			get_tree().change_scene_to_file(TITLE)


## Settings opens over the veiled game: the menu hides (veil and plaques) and the clock holds
## until Settings' Back brings it back with Settings still selected.
func _open_settings() -> void:
	_set_visible(false)
	SettingsMenu.closed.connect(_on_settings_closed, CONNECT_ONE_SHOT)
	SettingsMenu.open("pause")


func _on_settings_closed() -> void:
	if state != State.OPEN:
		return
	selected = SETTINGS
	_middle_col = SETTINGS
	_set_visible(true)
	_update_veil()


# --- Inky's gaze ---------------------------------------------------------------

func _gaze_target() -> Vector2:
	if using_mouse:
		return Vector2(_mouse_pos)
	var r: Array = _data["options"][selected]["rect"]
	return Vector2(r[0] + r[2] / 2.0, r[1] + r[3] / 2.0)


func _target_pose() -> String:
	if using_mouse and _mouse_still >= MOUSE_IDLE_FRAMES:
		return "idle"
	var t := _gaze_target()
	var a := rad_to_deg(atan2(HEAD_PIVOT.y - t.y, t.x - HEAD_PIVOT.x))
	if a >= -150.0 and a < 30.0:
		return "right"
	if a >= 30.0 and a < 67.5:
		return "up_right"
	return "up"  # level or above behind him resolves to up; below-behind falls in "right" above


func _eye_offset() -> Vector2:
	var pose: String = POSES[_pose]
	if _pose % 2 == 1 or pose == "idle":
		return Vector2.ZERO
	var d := (_gaze_target() - HEAD_PIVOT) / 60.0
	return Vector2(clampf(roundf(d.x), -1, 1), clampf(roundf(d.y), -1, 1))


# --- drawing ------------------------------------------------------------------

func _draw_art() -> void:
	var f := frame
	var a := _art
	a.draw_texture(_tx("moon_halo_%d.png" % int(_final["halo_step_per_frame"][f])), Vector2.ZERO)
	for key in ["constellations", "moon", "heading", "phase_row"]:
		a.draw_texture(_tx(_final["layers_1x"][key]), Vector2.ZERO)
	var dust: Array = _data["dust"]["colours"]
	for p in _data["dust_points_per_frame"][f]:
		a.draw_rect(Rect2(p[0], p[1], 1, 1), Color(dust[p[2]]))
	for i in _final["fragments"].size():
		var fr: Dictionary = _final["fragments"][i]
		a.draw_texture(_tx("fragment_%d.png" % i), _v(fr["path"][f]))

	for i in NAMES.size():
		a.draw_texture(_tx(_plaque_file(i, f)), _v(_data["options"][i]["sprite_pos"]))
	if _feedback_left > 0 and _save_ok:
		_draw_save_glint(SAVE_FEEDBACK_FRAMES - _feedback_left)

	var ink: Dictionary = _final["ink"]
	var k := f / 3  # 10 Hz ink clock
	var cols := int(ink["columns"])
	var size := _v(ink["frame_size"])
	a.draw_texture_rect_region(_tx(ink["sheet"]), Rect2(_v(ink["pos"]), size),
			Rect2(Vector2(k % cols, k / cols) * size, size))

	for i in _final["charms"].size():
		var c: Dictionary = _final["charms"][i]
		var sway := int(c["sway_per_frame"][f])
		var side := "centre" if sway == 0 else ("right" if sway > 0 else "left")
		a.draw_texture(_tx("charm_%d_%s.png" % [i, side]), _v(c["pos"]))
	for s in _final["sparkles"]:
		var seq: Array = s["seq"]
		var t := posmod(f - int(s["start_frame"]), _loop)
		if t < seq.size():
			a.draw_texture(_tx("sparkle_%s_%d.png" % [s["colour"], seq[t]]), _v(s["pos"]))

	_draw_inky(f)
	if using_mouse:
		a.draw_texture(_tx(_final["pen_cursor"]["file"]), Vector2(_mouse_pos))


func _plaque_file(i: int, f: int) -> String:
	var name: String = NAMES[i]
	if i == _pressed:
		return "plaque_%s_pressed.png" % name
	var glow := int(_final["selection_glow_per_frame_60"][f % 60])
	if i == SAVE and _feedback_left > 0:
		return "plaque_save_%s_%d.png" % ["saved" if _save_ok else "notsaved", glow]
	if i == selected:
		return "plaque_%s_selected_%d.png" % [name, glow]
	return "plaque_%s_normal.png" % name


func _draw_save_glint(t: int) -> void:
	var r: Array = _data["options"][SAVE]["rect"]
	var x := int(r[0]) + 2 + int((int(r[2]) - 8) * t / (SAVE_FEEDBACK_FRAMES - 1))
	var y := int(r[1]) + 1
	for i in GLINT_COLOURS.size():
		_art.draw_rect(Rect2(x + i, y, 1, 1), Color(GLINT_COLOURS[i]))
	if t > SPARK_AFTER:
		var sx := int(r[0]) + int(r[2]) - 4
		for i in SPARK_COLOURS.size():
			_art.draw_rect(Rect2(sx, y - 3 + i, 1, 1), Color(SPARK_COLOURS[i]))


func _draw_inky(f: int) -> void:
	var a := _art
	var base := _body_pos + Vector2(0, roundf(sin(TAU * f / 120.0)))
	a.draw_texture_rect_region(_tx("inky_glow_x120_strip_vertical.png"), Rect2(base + Vector2(0, 35), Vector2(48, 10)),
			Rect2(0, f * 10, 48, 10))
	var sway := int(roundf(sin(TAU * f / 60.0)))
	a.draw_texture(_tx("inky_cushion_sway%s%d.png" % ["+" if sway >= 0 else "-", absi(sway)]), base)
	var near := _kick(f, NEAR_KICK_FRAMES)
	var far := _kick(f, NEAR_KICK_FRAMES.map(func(s): return s + FAR_KICK_DELAY))
	var pat := 1 if f in PAT_FRAMES else 0
	a.draw_texture(_tx("inky_body_near%d_far%d_pat%d.png" % [near, far, pat]), base + Vector2(22, 1))

	var pose: String = POSES[_pose]
	var nodding := _save_ok and _feedback_left > SAVE_FEEDBACK_FRAMES - NOD_FRAMES
	var breath := 1 if f % 60 >= BREATH_FROM else 0
	var head := base + Vector2(22, 1 + _head_dy[pose] + breath + (1 if nodding else 0))
	a.draw_texture(_tx("inky_head_%s.png" % pose), head)
	var eyes := "closed" if f in BLINK_FRAMES else "open"
	a.draw_texture(_tx("inky_eyes_%s_%s.png" % [pose, eyes]), head + _eye_offset())
	a.draw_texture(_tx("inky_cushion_dent_rim.png"), base)


func _kick(f: int, starts: Array) -> int:
	for s in starts:
		var t: int = f - s
		if t >= 0 and t < KICK.size() * 3:
			return KICK[t / 3]
	return 0


func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])
