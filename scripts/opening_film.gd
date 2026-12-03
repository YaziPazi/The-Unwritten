extends Node2D
## The opening film (about 54 s): the Librarian draws Inky to life on the Moon Roof.
## A non-interactive animated short after script v3, re-cut (producer, Dec 3) around the Librarian motions that
## exist as real whole-pose frames: black; the dead world below and a tilt up the Library's flank; the roof
## edge and the high moon (the goose is thrown away); the pen found in their antlers; one touch and the ink
## running on by itself; the eye dab; the blink, silence, the drop and the catch; hello in the palm; the palm
## lowered, the page taken by the gust. Cut from v3: the pat-down / shake / fumble, Insert A (inkwell),
## Insert C (face), the spectacles push, the page drawn out and the flinch (no frames exist for them).
## Letterbox bars, cuts, stepped camera moves (1 native px = 3 screen px per step), painted plates, timed
## captions in the bottom bar. The only input is hold F / Enter for 1 s to skip.
## It is driven by one AnimationPlayer timeline ("film"): a method track fires the numbered events of
## `_build_timeline()` (cuts, animation starts, sounds, captions, music-cue markers); everything that moves
## continuously (camera, the ink line, Inky riding the palm) is a function of the timeline position.
## The roof shots are played in the real Moon Roof room (instanced here in `film_mode`), so the film ends
## inside the game: at its end the room becomes the tree's current scene in the same frame and this node
## frees itself, leaving only the bars to slide away over the live game.
## Music: Yazzy writes it. The cues are silent markers: `music_cue(id)` fires at CUE-02 (moon note),
## CUE-03 (melody in), CUE-03-cut (dead stop on the blink) and CUE-04 (soft pad in / out).

signal music_cue(id: String)
signal finished(skipped: bool)

const ROOM_SCENE := "res://scenes/rooms/moon_roof.tscn"
const PLATES := "res://art/cutscene/plates/"
const SFX := "res://audio/sfx/opening/"
const BLIPS := "res://audio/_placeholders_noncommercial/"
const INK_IN: Texture2D = preload("res://art/cutscene/inky/inky_ink_in.png")
const FLECK: Texture2D = preload("res://art/cutscene/vfx/ink_fleck_burst.png")
const DRIP: Texture2D = preload("res://art/cutscene/vfx/ink_nib_drip.png")
const TWIG: Texture2D = preload("res://art/cutscene/vfx/librarian_twig.png")
const SHEET: Texture2D = preload("res://art/characters/inky/hkm/inky_hkm_sheet.png")
const S := 3
const PIC := Rect2(0, 72, 640, 336)  # the picture between the bars: 213x112 native at 3x
const BAR := 72
const SKIP_HOLD := 1.0
const TYPE_CPS := 40.0
const IVORY := Color("f3e7c9")
const INK_BLUE := Color("b6dcf6")
const INK := Color("07060f")
const HANG := Vector2(32, 112)  # Inky's feet while the ink holds him in the air (room px)
## The film's own copy of the caption lines, used when the Story autoload (and its dialogue file) is not
## there. Same text and times as data/dialogue_first15.json "captions".
const CAPTIONS := {
	"film_goose": {"speaker": "librarian", "at": 9.5, "text": "Hm. No... no, that's more of a goose."},
	"film_wet": {"speaker": "librarian", "at": 48.0, "text": "Oh. Hello. You're still all wet."},
	"film_legs_q": {"speaker": "librarian", "at": 52.0, "text": "I did do legs, didn't I?"},
	"film_inky": {"speaker": "inky", "at": 55.5, "text": "..."},
	"film_legs": {"speaker": "librarian", "at": 58.0, "text": "Oh good. Legs."},
	"film_need": {"speaker": "librarian", "at": 61.5, "text": "Right, so. What I need is—", "cut_at": 62.8},
	"film_grab": {"speaker": "librarian", "at": 64.0, "text": "Oh, not again. Could you grab it?"},
}

var t := 0.0  # timeline position, seconds
var shot := 0
var cues: Array = []  # [time, id] of the music markers fired so far (for tests and the composer)
var done := false
var length := 0.0  # set by the timeline (about 54 s)
var _line_t0 := 0.0
var _fill_t0 := 0.0

var _player := AnimationPlayer.new()
var _events: Array = []
var _room: Node2D
var _lib: CutsceneLibrarian
var _inky: InkyPlatformer
var _plates := Node2D.new()
var _world: Node2D
var _world_clouds: Array = []
var _low: Sprite2D
var _insert := Sprite2D.new()
var _insert_frames: Array = []  # [[texture, ms], ...] of the insert on screen
var _insert_t0 := 0.0
var _black := ColorRect.new()
var _bars := CanvasLayer.new()
var _bar_top := ColorRect.new()
var _bar_bottom := ColorRect.new()
var _caption := PixelLine.new()
var _cap_t0 := -1.0
var _cap_end := -1.0
var _cap_voice := ""
var _cap_letters := 0
var _ring := Node2D.new()
var _hold := 0.0
var _streams := {}
var _blips: Array = []
var _wind: AudioStreamPlayer
var _wind_db := -60.0
var _wind_target := -60.0
var _rng := RandomNumberGenerator.new()
# actors that live in the room during the roof shots
var _ink := LitSprite.new()  # Inky being drawn: the ink-in sheet, lit like the real sprite
var _outline := Node2D.new()  # the line that runs on by itself before the fill
var _outline_px: Array = []  # edge pixels of the idle frame, top to bottom: Vector2i in the cell
var _outline_n := 0
var _fx: Array = []  # one-shot effect sprites: [sprite, frames, ms array, t0, cell width]
var _twig := Sprite2D.new()
var _pen := Node2D.new()
var _page := Sprite2D.new()
var _ball := Node2D.new()
var _page_from := Vector2.INF
var _ride := false  # Inky sits in the palm and follows it
var _ride_anim := "idle"
var _tremble := false
var _crop_from := Vector2.ZERO
var _crop_to := Vector2.ZERO
var _crop_t0 := 0.0
var _crop_t1 := 0.0
var _tracks: Array = []  # scripted paths: [node, Callable(time since start) -> Variant, t0, t1]


func _ready() -> void:
	_rng.seed = 7
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_audio()
	_build_room()
	_build_plates()
	_build_bars()
	_build_timeline()
	_cut(1)
	_player.play("film")


# --- building ----------------------------------------------------------------------------------------

func _load_audio() -> void:
	var dir := DirAccess.open(SFX)
	if dir:
		for f in dir.get_files():
			var n := f.trim_suffix(".import")
			if n.ends_with(".ogg") and not _streams.has(n.trim_suffix(".ogg")) and ResourceLoader.exists(SFX + n):
				_streams[n.trim_suffix(".ogg")] = load(SFX + n)
	for i in range(1, 7):  # placeholder blips, left out of export builds: captions are silent there
		var p := BLIPS + "librarian_blip_%02d.ogg" % i
		if ResourceLoader.exists(p):
			_blips.append(load(p))
	if _streams.has("wind_bed_loop"):
		var st: AudioStream = _streams["wind_bed_loop"]
		if st is AudioStreamOggVorbis:
			st.loop = true
		_wind = AudioStreamPlayer.new()
		_wind.stream = st
		_wind.bus = &"SFX"
		_wind.volume_db = -60.0
		add_child(_wind)
		_wind.play()


func _build_room() -> void:
	_room = (load(ROOM_SCENE) as PackedScene).instantiate()
	_room.film_mode = true
	_room.film_crop = Vector2(0, 36)
	add_child(_room)
	_room.remove_from_group("pausable")  # no pause menu during the film
	_room.visible = false
	_lib = _room.librarian
	_inky = _room.plat
	_inky.visible = false
	var front_at := _lib.front.get_index()
	_ink.visible = false
	_room.add_child(_ink)
	_room.move_child(_ink, front_at)
	_outline.visible = false
	_outline.draw.connect(_draw_outline)
	_room.add_child(_outline)
	_room.move_child(_outline, front_at)
	for n: Node2D in [_twig, _pen, _page]:
		n.visible = false
		_room.add_child(n)
	_twig.texture = TWIG
	_twig.region_enabled = true
	_twig.centered = false
	_twig.scale = Vector2(S, S)
	_pen.draw.connect(_draw_pen)
	var at := AtlasTexture.new()
	at.atlas = load("res://art/rooms/moon_roof/06_page.png")
	at.region = Rect2(257, 105, 10, 8)
	_page.texture = at
	_page.scale = Vector2(S, S)
	# The outline of Inky's idle frame 0, from the sheet's own pixels (nothing redrawn).
	var img := SHEET.get_image()
	var cell := Rect2i(96, 0, 24, 32)
	for y in 32:
		for x in 24:
			if img.get_pixel(cell.position.x + x, y).a < 0.5:
				continue
			var edge := false
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + (o as Vector2i)
				if q.x < 0 or q.y < 0 or q.x >= 24 or q.y >= 32 or img.get_pixel(cell.position.x + q.x, q.y).a < 0.5:
					edge = true
			if edge:
				_outline_px.append(Vector2i(x, y))


func _build_plates() -> void:
	_plates.position = PIC.position
	_plates.scale = Vector2(S, S)
	add_child(_plates)
	_world = Node2D.new()
	_world.add_child(_sprite(PLATES + "plate_world_213x300.png"))
	for d in [["plate_world_clouds_a.png", 150.0, 3.8], ["plate_world_clouds_b.png", 168.0, 7.5]]:
		for k in 2:  # two copies side by side so the strip can wrap
			var c := _sprite(PLATES + d[0])
			c.position.y = d[1]
			_world.add_child(c)
			_world_clouds.append([c, d[2], k])
	_plates.add_child(_world)
	_low = _sprite(PLATES + "plate_lowangle_213x124.png")
	_plates.add_child(_low)
	_ball.draw.connect(_draw_ball)
	_plates.add_child(_ball)
	_insert.centered = false
	_plates.add_child(_insert)
	_black.color = Color.BLACK
	_black.size = Vector2(640, 480)
	add_child(_black)


func _sprite(path: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	if ResourceLoader.exists(path):
		s.texture = load(path)
	return s


func _build_bars() -> void:
	_bars.layer = 30
	add_child(_bars)
	for b: ColorRect in [_bar_top, _bar_bottom]:
		b.color = Color.BLACK
		b.size = Vector2(640, BAR)
		_bars.add_child(b)
	_bar_bottom.position.y = 480 - BAR
	_caption.position = Vector2(320, 480 - BAR / 2.0)
	_caption.visible = false
	_bars.add_child(_caption)
	_ring.position = Vector2(608, 36)
	_ring.draw.connect(_draw_ring)
	_bars.add_child(_ring)


# --- the timeline ------------------------------------------------------------------------------------

func _at(time: float, action: Callable) -> void:
	_events.append([time, action])


func _build_timeline() -> void:
	var cap := _captions()
	# SHOT 1 (0:00): black, the wind rises out of nothing.
	_at(1.0, func(): _wind_target = -3.0)
	# SHOT 2 (0:02): the world below. A slow tilt up from the dead city, through the cloud gap, to the Library.
	_at(2.0, func(): _cut(2))
	# SHOT 3 (0:08): the roof edge from below, the moon high. The goose is thrown away.
	_at(8.0, func(): _cut(3))
	_at(8.5, func(): _cue("CUE-02 moon note"))
	_at(9.5, func(): _say(cap["film_goose"]))
	_at(11.0, func(): _sfx("paper_skitter", -3.0))
	_at(11.2, func(): _track(_ball, _ball_path, 1.7))
	# SHOT 4 (0:13): the Librarian. The pen was in their antlers all along.
	_at(13.0, func(): _cut(4))
	_at(13.7, func(): _lib.play("pen_find"))
	_at(13.7 + 1.5, func(): _sfx("pen_clink", -6.0))
	# SHOT 6 (0:17.4): one touch. The ink runs on by itself.
	var s6 := 17.4
	var touch := s6 + 0.3 + 1.08
	_at(s6, func(): _cut(6); _wind_target = -8.0)
	_at(s6 + 0.3, func(): _lib.play("reach_touch"))
	_at(touch, func(): _burst(FLECK, 9, [60, 70, 80, 90], HANG + Vector2(0, -27)); _sfx("pen_scratch_short_01", -6.0); \
			_cue("CUE-03 melody in"); _line_t0 = t + 0.5)
	_at(touch + 0.5, func(): _outline.visible = true; _sfx("pen_scratch_long", -1.0))
	_at(touch + 0.8, func(): _lib.play("draw_back_watch"))
	for k in 4:
		_at(touch + 1.6 + k * 0.6, func(): _sfx("pen_scratch_short_0%d" % (1 + k % 3), -4.0 - k % 3 * 1.5))
	_at(touch + 4.2, func(): _ink.visible = true; _fill_t0 = t)
	for k in 3:
		_at(touch + 5.4 + k * 0.8, func(): _burst(DRIP, 8, [90, 90, 80, 80], HANG + Vector2(-4 + k % 2 * 5, -2), true))
	# SHOT 7: close on what they made. No eye yet; the ink still drips.
	var s7 := touch + 7.2
	_at(s7, func(): _cut(7))
	_at(s7 + 0.5, func(): _blip(0.62))
	_at(s7 + 0.7, func(): _burst(DRIP, 8, [90, 90, 80, 80], HANG + Vector2(1, -2), true))
	# SHOT 8: the eye. One dab.
	var s8 := s7 + 1.7
	_at(s8, func(): _cut(8))
	_at(s8 + 0.3, func(): _lib.play("eye_dab"))
	_at(s8 + 1.0, func(): _eye_on())
	# SHOT 9: the blink, dead silence, then the wet ink lets go. The cut hides where the pen went.
	var s9 := s8 + 2.3
	_at(s9 - 0.12, func(): _inky.pose_at(HANG, "idle", 3))
	_at(s9, func(): _cut(9); _inky.pose_at(HANG, "idle", 0); _cue("CUE-03 cut"); _wind_target = -60.0; _wind_db = -60.0)
	_at(s9 + 0.4, func(): _sfx("blink_tick", -9.0))
	_at(s9 + 1.3, func(): _tremble = true)
	_at(s9 + 2.0, func(): _tremble = false; _ride = true; _ride_anim = "meta"; _lib.play("catch"))
	_at(s9 + 2.0 + 0.56, func(): _sfx("ink_plip", 0.0); _wind_target = -3.0; _wind_db = -14.0)
	# SHOT 10: hello.
	var s10 := s9 + 3.7
	_at(s10, func(): _cut(10); _tremble = true; _lib.play("lift", false, "hold"))
	_at(s10 + 1.0, func(): _say(cap["film_wet"]))
	_at(s10 + 1.8, func(): _cue("CUE-04 pad in"))
	_at(s10 + 4.6, func(): _say(cap["film_legs_q"]))
	_at(s10 + 7.6, func(): _say(cap["film_inky"]))
	_at(s10 + 8.2, func(): _cue("CUE-04 pad out"))
	_at(s10 + 9.7, func(): _tremble = false; _ride_anim = "idle")
	_at(s10 + 10.2, func(): _say(cap["film_legs"]))
	# SHOT 11: the page. The gameplay framing; the film ends on this frame.
	var s11 := s10 + 12.2
	_at(s11, func(): _cut(11); _lib.play("lower"))
	_at(s11 + 1.0, func(): _ride = false; _inky.release_pose(); _inky.hop(-12.0, 150.0); _sfx("inky_hop", -3.0))
	_at(s11 + 1.2, func(): _lib.play("withdraw", false, "idle"))
	_at(s11 + 1.45, func(): _sfx("ink_plip", -6.0))
	_at(s11 + 1.9, func(): _inky.facing = "right")
	_at(s11 + 2.2, func(): _say(cap["film_need"], 1.3))
	_at(s11 + 3.5, func(): _sfx("wind_gust", -1.0); _track(_page, _page_path, 1.4))
	_at(s11 + 3.7, func(): _sfx("page_flutter", -2.0))
	_at(s11 + 4.9, func(): _say(cap["film_grab"]))
	length = s11 + 7.3
	_at(length, func(): _finish(false))
	_events.sort_custom(func(a, b): return a[0] < b[0])
	var anim := Animation.new()
	anim.length = length + 1.0
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath("."))
	var last := -1.0
	for i in _events.size():
		# Two keys at the same time would replace each other on the track: keep them 1 ms apart.
		var at: float = maxf(_events[i][0], last + 0.001)
		last = at
		anim.track_insert_key(track, at, {"method": &"_fire", "args": [i]})
	var lib := AnimationLibrary.new()
	lib.add_animation(&"film", anim)
	_player.add_animation_library(&"", lib)
	_player.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	add_child(_player)
	_player.root_node = _player.get_path_to(self)


func _fire(i: int) -> void:
	if not done:
		(_events[i][1] as Callable).call()


func _captions() -> Dictionary:
	var st := get_node_or_null("/root/Story")
	var c: Dictionary = st.captions() if st and st.has_method("captions") else {}
	var out := CAPTIONS.duplicate(true)
	for k in out:
		if c.has(k) and c[k] is Dictionary and c[k].has("text"):
			out[k] = c[k]
	return out


func _cue(id: String) -> void:
	cues.append([t, id])
	music_cue.emit(id)


# --- shots -------------------------------------------------------------------------------------------

func _cut(n: int) -> void:
	shot = n
	_black.visible = n == 1
	_world.visible = n == 2
	_low.visible = n == 3
	_ball.visible = false
	_insert.visible = false
	_room.visible = n >= 4
	_crop_t1 = 0.0
	match n:
		4:
			_room.film_crop = Vector2(8, 18)
			_lib.play("idle", true)
		6:
			_pan(Vector2(14, 30), Vector2(0, 30), 1.2)
			_inky.visible = false
		7:
			_room.film_crop = Vector2(0, 48)
		8:
			_room.film_crop = Vector2(0, 42)
			_outline.visible = false
			_ink.visible = true
		9:
			_room.film_crop = Vector2(0, 46)
		10:
			_room.film_crop = Vector2(10, 32)
		11:
			_room.film_crop = Vector2(0, 36)
	_room._update_camera()


## An insert is a painted close-up: insert_x_00.png, _01, ... in the plates folder. If the plates are not
## there the shot stays on the roof (the fallback staging of the script).
func _show_insert(name: String, ms: Array) -> void:
	_insert_frames.clear()
	for i in ms.size():
		var p := "%s%s_%02d.png" % [PLATES, name, i]
		if ResourceLoader.exists(p):
			_insert_frames.append([load(p), ms[i]])
	if _insert_frames.is_empty():
		_room.visible = true
		_room.film_crop = Vector2(0, 46) if name == "insert_a" else Vector2(26, 24)
		return
	_insert_t0 = t
	_insert.texture = _insert_frames[0][0]
	_insert.visible = true


func _pan(from: Vector2, to: Vector2, time: float) -> void:
	_crop_from = from
	_crop_to = to
	_crop_t0 = t
	_crop_t1 = t + time
	_room.film_crop = from


func _track(node: Node2D, path: Callable, time: float) -> void:
	node.visible = true
	_tracks.append([node, path, t, t + time])


# Paths: time since the start (s) -> position in the node's parent, native px.

func _ball_path(u: float) -> Vector2:  # the crumpled goose: up over the rail, a beat of hang, then down past us
	var k := clampf(u / 1.7, 0.0, 1.0)
	return Vector2(118.0 + 34.0 * k, 96.0 - 62.0 * sin(k * PI * 0.92) + maxf(k - 0.6, 0.0) * 190.0)


func _page_path(u: float) -> Vector2:  # torn out of their fingers: three arcs to the right, out of frame
	var k := u / 1.5
	if _page_from == Vector2.INF:
		_page_from = _lib.position / S + Vector2(96, 66)  # out of the moss behind their shoulder
	return _page_from + Vector2(250.0 * k * k + 24.0 * k, -22.0 * sin(k * PI * 0.7) - 8.0 * absf(sin(k * PI * 3.0)))


func _eye_on() -> void:
	_ink.visible = false
	_inky.visible = true
	_inky.pose_at(HANG, "idle", 0)
	_burst(FLECK, 9, [60, 70, 80, 90], HANG + Vector2(4, -18))
	_sfx("pen_scratch_short_03", -7.0, 0.12)


func _burst(tex: Texture2D, cell_w: int, ms: Array, at: Vector2, top_anchor := false) -> void:
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.region_enabled = true
	sp.centered = false
	sp.scale = Vector2(S, S)
	var h := tex.get_height()
	sp.region_rect = Rect2(0, 0, cell_w, h)
	sp.position = (at - (Vector2(3, 0) if top_anchor else Vector2(cell_w / 2, h / 2))) * S
	_room.add_child(sp)
	_room.move_child(sp, _lib.front.get_index() + 1)
	_fx.append([sp, ms, t, cell_w])


# --- every frame -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if done:
		return
	t = _player.current_animation_position
	_update_skip(delta)
	if done:
		return
	if _wind:
		_wind_db = move_toward(_wind_db, _wind_target, delta * 24.0)
		_wind.volume_db = _wind_db
	match shot:
		2:
			# 188 native rows in 5.6 s, eased in and out, in whole pixels.
			var k := smoothstep(0.0, 1.0, clampf((t - 2.2) / 5.5, 0.0, 1.0))
			_world.position.y = -roundf(188.0 * (1.0 - k))
			for c in _world_clouds:
				var x := fposmod(-floorf((t - 2.0) * float(c[1])), 284.0)
				(c[0] as Node2D).position.x = x - 284.0 * float(c[2])
		3:
			# The tilt carries across the cut and settles on the moon.
			_low.position.y = -roundf(12.0 * (1.0 - smoothstep(0.0, 1.0, clampf((t - 8.0) / 0.9, 0.0, 1.0))))
			_ball.queue_redraw()
	if _insert.visible and not _insert_frames.is_empty():
		var u := (t - _insert_t0) * 1000.0
		var i := 0
		while i < _insert_frames.size() - 1 and u >= float(_insert_frames[i][1]):
			u -= float(_insert_frames[i][1])
			i += 1
		_insert.texture = _insert_frames[i][0]
	if _crop_t1 > 0.0 and _room.visible:
		var k := clampf((t - _crop_t0) / (_crop_t1 - _crop_t0), 0.0, 1.0)
		_room.film_crop = _crop_from.lerp(_crop_to, k).round()
	for tr in _tracks.duplicate():
		var u: float = t - float(tr[2])
		var p = (tr[1] as Callable).call(u)
		if p is Vector2 and p != Vector2.INF:
			var n: Node2D = tr[0]
			n.position = (p as Vector2).round() * (S if n.get_parent() == _room else 1)
			n.queue_redraw()
		if t >= float(tr[3]):
			_tracks.erase(tr)
			if tr[0] in [_ball, _page, _twig] and tr[0] != _twig:
				(tr[0] as Node2D).visible = false
	_update_ink()
	_update_inky()
	_update_fx()
	_update_caption()


func _update_ink() -> void:
	if shot < 6 or shot > 8:
		return
	_room.light_sprite(_ink, HANG)
	_ink.position = (HANG - Vector2(12, 31)) * S
	_outline.position = _ink.position
	# The line: spike, head, body, legs, in four strokes with a breath between (26.5 - 30.0).
	var l := _line_t0
	var strokes := [[l, l + 0.8, 0, 8], [l + 1.1, l + 2.0, 8, 18], [l + 2.2, l + 2.8, 18, 25], [l + 3.0, l + 3.5, 25, 32]]
	var rows := 0.0
	for s in strokes:
		if l > 0.0 and t >= s[0]:
			rows = lerpf(s[2], s[3], clampf((t - s[0]) / (s[1] - s[0]), 0.0, 1.0))
	var n := 0
	for p in _outline_px:
		if p.y < rows:
			n += 1
	if n != _outline_n:
		_outline_n = n
		_outline.queue_redraw()
	# The fill floods down from the top: the ink-in sheet, 22 steps of 110 ms, then the eye held back.
	var f := clampi(int((t - _fill_t0) / 0.11), 0, 22) if _fill_t0 > 0.0 else 0
	_ink.show_frame(INK_IN, Rect2(f * 24, 0, 24, 32))
	if _ink.visible and f >= 21:
		_outline.visible = false


func _draw_outline() -> void:
	for i in _outline_px.size():
		var p: Vector2i = _outline_px[i]
		if i >= _outline_n:
			break
		_outline.draw_rect(Rect2(p.x * S, p.y * S, S, S), INK)
	if _outline_n > 0 and _outline_n < _outline_px.size():  # the wet head of the line
		var h: Vector2i = _outline_px[_outline_n - 1]
		_outline.draw_rect(Rect2(h.x * S, h.y * S, S, S), INK_BLUE)


func _update_inky() -> void:
	if _ride:
		# The artist's frames say where Inky is in each one (his cell on the Librarian's canvas) and in
		# which pose; the palm point is the fallback.
		var meta = _lib.points.get(_lib.frame_name(), {}).get("inky")
		var feet := HANG
		var state := "idle"
		if meta is Dictionary:
			feet = Vector2(meta["cell"][0] + 12, meta["cell"][1] + 31) + _lib.position / S
			state = str(meta["state"])
		else:
			var palm := _lib.point("palm")
			if palm == Vector2.INF:
				return
			feet = palm + Vector2(0, -5)
		if _tremble and int(t / 0.12) % 2 == 1:
			feet.x += 1.0
		var on_palm := state != "jump_fall" and state != "idle" or shot >= 10
		if _ride_anim == "idle" and on_palm:
			var ph := fmod(t, 1.12)
			_inky.pose_at(feet, "idle", 0 if ph < 0.35 else 1 if ph < 0.65 else 2 if ph < 1.0 else 3, true)
		elif state == "crouch_hold" or (shot >= 10 and state == "idle"):
			_inky.pose_at(feet, "crouch_hold", int(t) % 2, true)
		elif state == "jump_fall":
			_inky.pose_at(feet, "jump_fall", int(t / 0.1) % 2)
		elif state == "land":
			_inky.pose_at(feet, "land", 1, true)
		else:
			_inky.pose_at(feet, "idle", 0)
		_inky.facing = "right"
	elif _tremble and shot == 9:
		_inky.pose_at(HANG + Vector2(1.0 if int(t / 0.09) % 2 == 1 else 0.0, 0), "idle", 0)


func _update_fx() -> void:
	for f in _fx.duplicate():
		var ms: Array = f[1]
		var u := (t - float(f[2])) * 1000.0
		var i := 0
		while i < ms.size() and u >= float(ms[i]):
			u -= float(ms[i])
			i += 1
		if i >= ms.size():
			(f[0] as Node).queue_free()
			_fx.erase(f)
		else:
			(f[0] as Sprite2D).region_rect.position.x = i * int(f[3])


func _draw_pen() -> void:  # the tiny pen: ivory barrel, brass band, black nib (the rig's own pen colours)
	var cols := [Color("fff0ba"), Color("fff0ba"), Color("fff0ba"), Color("ce9656"), Color("fff0ba"), Color("0e0a14")]
	var spin := int(t / 0.08) % 2 if not _tracks.is_empty() else 0
	for i in cols.size():
		var p := Vector2(i, i / 2) if spin == 0 else Vector2(i / 2 + 2, 5 - i)
		_pen.draw_rect(Rect2(p * S, Vector2(S, S)), cols[i])


func _draw_ball() -> void:  # a crumpled paper ball, 6 tumbling frames, drawn in native pixels
	var f := int(t / 0.09) % 6
	var shape := [[1, 0], [2, 0], [3, 0], [0, 1], [1, 1], [2, 1], [3, 1], [4, 1], [0, 2], [1, 2], [2, 2], [3, 2], [4, 2],
			[0, 3], [1, 3], [2, 3], [3, 3], [4, 3], [1, 4], [2, 4], [3, 4]]
	var paper := [Color("ecdcae"), Color("d8c08a"), Color("b79c74"), Color("94806c")]
	for p in shape:
		var a := Vector2(p[0] - 2, p[1] - 2).rotated(f * PI / 3.0)
		var shade := clampi(int((a.x + a.y + 3.0) / 1.6), 0, 3)
		if (p[0] * 3 + p[1] * 5 + f) % 7 == 0:
			shade = mini(shade + 1, 3)  # creases turning
		_ball.draw_rect(Rect2(p[0] - 2, p[1] - 2, 1, 1), paper[shade])


# --- captions ----------------------------------------------------------------------------------------

func _say(c: Dictionary, cut_after := 0.0) -> void:
	var inky := str(c.get("speaker", "")) == "inky"
	_caption.text = (str(c["text"]).to_lower() if inky else str(c["text"])).replace("'", "\u2019")
	_caption.colour = INK_BLUE if inky else IVORY
	_caption.shown = 0
	_caption.visible = true
	_cap_voice = "inky" if inky else "librarian"
	_cap_letters = 0
	_cap_t0 = t
	_cap_end = t + (cut_after if cut_after > 0.0 else 1.2 + 0.055 * _caption.text.length())


func _update_caption() -> void:
	if not _caption.visible:
		return
	if t >= _cap_end:
		_caption.visible = false
		return
	var n := int((t - _cap_t0) * (TYPE_CPS if _cap_voice != "inky" else 4.0)) + 1
	n = mini(n, _caption.text.length())
	while _cap_letters < n:
		var ch := _caption.text[_cap_letters]
		_cap_letters += 1
		if _cap_voice == "inky":
			if _cap_letters == 1:
				_sfx("inky_blip_candidate_01", -6.0)  # so even "..." has a sound
		elif ch != " " and _cap_letters % 3 == 1:
			_blip(1.0 + _rng.randf_range(-0.08, 0.08))
	_caption.shown = n


func _blip(pitch: float) -> void:
	if _blips.is_empty():
		return
	var p := AudioStreamPlayer.new()
	p.stream = _blips[_rng.randi() % _blips.size()]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(0.5)
	p.bus = &"Voice"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _sfx(name: String, db := 0.0, length := 0.0) -> void:
	if not _streams.has(name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[name]
	p.volume_db = db
	p.bus = &"SFX"
	# One-shots belong to the room once it exists, so a sound that is still ringing survives the handoff.
	(_room if _room and shot == 11 else self).add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	if length > 0.0:
		get_tree().create_timer(length).timeout.connect(func(): if is_instance_valid(p): p.queue_free())


# --- skip and the end --------------------------------------------------------------------------------

func _update_skip(delta: float) -> void:
	var held := Input.is_action_pressed("interact") or Input.is_action_pressed("menu_accept") \
			or Input.is_physical_key_pressed(KEY_ENTER)
	if SceneManager.busy:
		held = false
	var before := _hold
	_hold = (_hold + delta) if held else 0.0
	if int(_hold * 12.0) != int(before * 12.0) or (_hold == 0.0 and before > 0.0):
		_ring.queue_redraw()
	if _hold >= SKIP_HOLD:
		_finish(true)


func _draw_ring() -> void:  # an ink ring filling in 12 blocks while the key is held (2x UI pixels)
	if _hold <= 0.0:
		return
	var n := int(clampf(_hold / SKIP_HOLD, 0.0, 1.0) * 12.0)
	for i in 12:
		var a := -PI / 2.0 + TAU * i / 12.0
		var p := (Vector2(cos(a), sin(a)) * 7.0).round() * 2.0
		_ring.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), INK_BLUE if i < n else Color(INK_BLUE, 0.25))


## The end of the film, or a skip: the roof room becomes the game, in this same frame.
func _finish(skipped: bool) -> void:
	if done:
		return
	done = true
	_player.stop()
	if skipped:
		_black.visible = false
	for n in [_ink, _outline, _twig, _pen, _page]:
		n.queue_free()
	for f in _fx:
		(f[0] as Node).queue_free()
	# The play state: Inky on the roof in front of the skylight, the Librarian breathing, the page gone
	# to the ledge by the lantern.
	_room.visible = true
	_inky.visible = true
	_inky.release_pose()
	_inky.auto_vx = 0.0
	_inky.place(_room.spawn_point("after_film"))
	_inky.facing = "right"
	_room.film_crop = Vector2(0, 24 if skipped else 36)
	var st := get_node_or_null("/root/Story")
	if st:
		st.set_flag("film_seen")
		st.set_flag("film_skipped", skipped)
	# Hand the room to the tree as the current scene; only the bars stay, sliding away over the game.
	var tree := get_tree()
	remove_child(_room)
	tree.root.add_child(_room)
	_room.add_to_group("pausable")
	remove_child(_bars)
	_room.add_child(_bars)
	_caption.visible = false
	_ring.visible = false
	tree.current_scene = _room
	_room.begin_play(skipped)
	if _wind:
		_wind.stop()
	_retract_bars(_bar_top, _bar_bottom, _bars)
	finished.emit(skipped)
	queue_free()


static func _retract_bars(top: ColorRect, bottom: ColorRect, layer: CanvasLayer) -> void:
	# 24 steps of one native pixel (3 screen px), 25 ms each.
	for i in 24:
		await layer.get_tree().create_timer(0.025).timeout
		if not is_instance_valid(layer):
			return
		top.position.y -= 3
		bottom.position.y += 3
	layer.queue_free()
