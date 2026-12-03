extends HkmRoom
## The Moon Roof (art/rooms/moon_roof, v4): where the opening film ends and play begins.
## The page the gust took sits on the chimney ledge by the lantern: walk right, a HELD jump onto the ledge,
## F picks it up; back at the Librarian they open the skylight; Down or F there drops Inky into the loft
## (Story.roof_done()). The film (scenes/opening_film.tscn) owns this room during its roof shots
## (`film_mode`): input is off, the film sets the picture crop and drives the Librarian and Inky; at the
## end it calls `begin_play()` and the same room, in the same frame, is the game.
## Layers scroll at whole-pixel parallax rates; stars twinkle, the moon's chips drift, the lantern
## flickers. Characters get a cool moonlight setting of the character shader instead of the warm lamp one.

const DIR := "res://art/rooms/moon_roof/"
const SFX := "res://audio/sfx/opening/"
const LAYOUT_PATH := DIR + "moon_roof_layout.json"
const SHEET := preload("res://art/characters/inky/hkm/inky_hkm_sheet.png")
## [file, parallax]: 0 = moves with the roof, 1 = fixed to the screen. The view pans 71 px at most.
const LAYERS := [["01_sky", 0.25], ["02_moon", 0.2], ["03_far_spires_clouds", 0.15], ["04_mid_rooftops", 0.08],
		["05_roof", 0.0]]
## The v4 moon as painted, moved 92 px right in this room so it hangs high over the observatory end of the roof and is
## never behind the Librarian: out of frame during the film's roof shots, found as Inky walks after the page (Yazzy: the moon is small, high and far, never looming behind anyone).
const MOON_SHIFT := 92.0
const MOON_TINT := Color(0.80, 0.86, 1.0)
const MOON_RIM := Color(0.714, 0.863, 0.965, 0.6)  # b6dcf6, Inky's own glint colour
const BAR_ROWS := 24  # the film's letterbox bars, native rows
const CAPTION_INK := Color("f3e7c9")

var film_mode := false  # set by the film before the room enters the tree
var film_crop := Vector2(0, 36)  # top-left of the film's 213x112 picture, native px
var librarian: CutsceneLibrarian
var plat: InkyPlatformer
var skylight_open := false
var has_page := false

var _layers: Array = []  # [sprite, parallax]
var _moon: Sprite2D
var _chips: Array = []  # [sprite, base position, phase]
var _stars: Array = []
var _star_node: Node2D
var _page_layer: Sprite2D
var _page_held: Sprite2D
var _pane: Sprite2D
var _glow: LampGlow
var _t := 0.0
var _lock := false  # a scripted beat is running (the skylight event, the drop)
var _settle := 0  # native rows the picture still sits above the game framing (after the film)
var _ledge_seen := false
var _task_given := false
var _short_jumps := 0
var _creak_in := 9.0
var _amb: AudioStreamPlayer
var _streams := {}
var _hint_move: InputHint
var _hint_jump: InputHint
var _hint_page: InputHint
var _hint_down: InputHint
var _hold_label: PixelLine
var _toast: PixelLine
var _toast_t := 0.0
var _ui := CanvasLayer.new()
var _rng := RandomNumberGenerator.new()


func _build() -> void:
	room_id = "moon_roof"
	layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	rim_top = true
	lamps.append(Vector2(150 + MOON_SHIFT, 36))  # the moon: it sets the side of the cool rim
	for l in LAYERS:
		_layers.append([add_layer(load(DIR + l[0] + ".png")), l[1]])
		if l[0] == "02_moon":
			_moon = _layers.pop_back()[0]
			_add_chips()
		elif l[0] == "01_sky":
			_add_stars()
	_pane = Sprite2D.new()
	_pane.texture = load(DIR + "skylight_open.png")
	_pane.centered = false
	_pane.region_enabled = true
	_pane.scale = Vector2(S, S)
	_pane.position = Vector2(8, 92) * S
	_pane.visible = false
	add_child(_pane)
	var well := Sprite2D.new()  # the inkwell and the goose scrap on the rail, where the Librarian dips the pen
	well.texture = load(DIR + "inkwell_and_scrap.png")
	well.centered = false
	well.scale = Vector2(S, S)
	well.position = Vector2(34, 118) * S
	add_child(well)
	librarian = CutsceneLibrarian.new()
	add_child(librarian)
	librarian.setup(layout["librarian"]["canvas_left_x"])
	librarian.play("idle", true)
	_page_layer = add_layer(load(DIR + "06_page.png"))
	_add_inky()
	add_child(librarian.front)
	_page_held = Sprite2D.new()  # the page once he carries it: the same pixels, cut from the page layer
	var at := AtlasTexture.new()
	at.atlas = _page_layer.texture
	at.region = Rect2(257, 105, 10, 8)
	_page_held.texture = at
	_page_held.scale = Vector2(S, S)
	_page_held.visible = false
	add_child(_page_held)
	_layers.append([add_layer(load(DIR + "07_foreground.png")), 0.0])
	var lantern: Array = layout["lantern"]
	_glow = LampGlow.new([[lantern[0], lantern[1], 13, "lamp"], [34, 131, 15, "lamp"]])
	add_child(_glow)
	for n in ["roof_ambience_loop", "inky_hop", "ink_plip", "page_flutter", "skylight_open", "drop_whoosh",
			"lantern_creak", "wind_gust"]:
		if ResourceLoader.exists(SFX + n + ".ogg"):
			_streams[n] = load(SFX + n + ".ogg")
	_build_hints()
	_ui.layer = 35
	add_child(_ui)
	_toast = PixelLine.new()
	_toast.colour = CAPTION_INK
	_toast.shadow = Color(0.04, 0.03, 0.08, 0.9)
	_toast.position = Vector2(320, 440)
	_toast.visible = false
	_ui.add_child(_toast)
	if story() and story().has_flag("page_fetched"):
		_take_page(false)
	if not film_mode:
		ambience = SFX + "roof_ambience_loop.ogg"
		ambience_db = -3.0
		_start_ambience()
		_after_spawn.call_deferred()


func _add_inky() -> void:
	var p := InkyPlatformer.new()
	p.room = self
	p.ground = layout["ground"]
	p.ledges = layout["ledges"]
	p.walk_min = layout["walk_x"][0]
	p.walk_max = layout["walk_x"][1]
	p.floor_y = 146
	add_child(p)
	inky = p
	plat = p
	player = p
	p.jumped.connect(func(): if not film_mode: sfx("inky_hop", -3.0))
	p.landed.connect(_on_landed)


func _add_stars() -> void:
	_star_node = Node2D.new()
	add_child(_star_node)
	_star_node.draw.connect(_draw_stars)
	for s in layout.get("stars", []):
		_stars.append([Vector2(s[0], s[1]), _rng.randf() * 6.0, 2.6 + _rng.randf() * 3.0])
	_layers.append([_star_node, 0.25])


func _add_chips() -> void:
	var tex: Texture2D = load(DIR + "02b_moon_chips.png")
	var i := 0
	for r in layout.get("moon_chips", []):
		var sp := Sprite2D.new()
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(r[0], r[1], r[2], r[3])
		sp.texture = at
		sp.centered = false
		sp.scale = Vector2(S, S)
		add_child(sp)
		_chips.append([sp, Vector2(r[0], r[1]), float(i) * 1.7])
		i += 1


func _build_hints() -> void:
	_hint_move = InputHint.new()
	_hint_move.actions = [&"move_left", &"move_right", &"jump"]
	_hint_move.icon = InputHint.Icon.LEFT_RIGHT
	_hint_move.position = Vector2(0, -34 * S)
	_hint_move.armed = not film_mode
	inky.add_child(_hint_move)
	_hint_jump = InputHint.new()
	_hint_jump.actions = [&"jump"]
	_hint_jump.delay = 0.0
	_hint_jump.once = false
	_hint_jump.armed = false
	_hint_jump.position = Vector2(0, -34 * S)
	inky.add_child(_hint_jump)
	_hold_label = PixelLine.new()  # "hold" under the jump key: the ledge needs a held jump
	_hold_label.text = "hold"
	_hold_label.colour = CAPTION_INK
	_hold_label.shadow = Color(0.04, 0.03, 0.08, 0.9)
	_hold_label.z_index = 100
	_hold_label.z_as_relative = false
	_hold_label.position = Vector2(0, -52 * S)
	_hold_label.visible = false
	inky.add_child(_hold_label)
	_hint_page = InputHint.new()
	_hint_page.actions = [&"interact"]
	_hint_page.delay = 0.0
	_hint_page.once = false
	_hint_page.armed = false
	_hint_page.position = Vector2(262, 100) * S
	add_child(_hint_page)
	_hint_down = InputHint.new()
	_hint_down.actions = [&"move_down"]
	_hint_down.delay = 0.0
	_hint_down.once = false
	_hint_down.armed = false
	_hint_down.position = Vector2(34, 116) * S
	add_child(_hint_down)


func story() -> Node:
	return get_node_or_null("/root/Story")


func can_save() -> bool:
	return false  # the opening: "Not saved" until opening_done


func input_blocked() -> bool:
	return film_mode or _lock or super.input_blocked()


## Moonlight instead of lamp light: a cool tint, a pale rim on the top edge and on the moon's side.
func light_sprite(sprite: LitSprite, at: Vector2, brightness := 1.0, rim := true) -> void:
	sprite.set_light(MOON_TINT, brightness, rim)
	sprite.material.set_shader_parameter("rim_color", MOON_RIM)
	sprite.rim_toward = lamp_side(at) if rim else 0.0


func _update_camera() -> void:
	if film_mode:
		cam = Vector2(film_crop.x, 0) * S
		position = Vector2(-film_crop.x, BAR_ROWS - film_crop.y) * S
	else:
		super._update_camera()
		position.y -= _settle * S  # the film's framing easing down to the game's as the bars open
	_moon.visible = not film_mode  # the film's roof shots keep the moon out of frame
	for c in _chips:
		(c[0] as Node2D).visible = not film_mode
	var cam_native := cam.x / S
	for l in _layers:
		(l[0] as Node2D).position.x = floorf(cam_native * float(l[1])) * S
	_moon.position.x = (MOON_SHIFT + floorf(cam_native * 0.2)) * S


func _process(delta: float) -> void:
	_t += delta
	# Stepped at 8 updates/s like the rest of the animation.
	if int(_t * 8.0) != int((_t - delta) * 8.0):
		_star_node.queue_redraw()
		var cam_native := floorf(cam.x / S * 0.2)
		for c in _chips:  # each chip drifts a pixel out and back, and bobs, on its own slow clock
			var ph: float = c[2]
			var dx := roundf(sin(_t * 0.11 + ph) * 1.5)
			var dy := roundf(sin(_t * 0.17 + ph * 2.3))
			(c[0] as Node2D).position = (c[1] + Vector2(dx + cam_native + MOON_SHIFT, dy)) * S
	super._process(delta)
	if _page_held.visible:
		var side := -1.0 if inky.facing == "right" else 1.0
		_page_held.position = (inky.feet.round() + Vector2(side * 6.0 - 5.0, -24.0)) * S
	if _toast.visible:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast.visible = false
	if film_mode:
		return
	# Back near the Librarian with the page: they speak up on their own (no F needed).
	if has_page and not skylight_open and not _task_given and not input_blocked() and plat.on_floor() \
			and feet_in(layout["librarian"]["talk_zone"]):
		_give_task()
	_creak_in -= delta
	if _creak_in <= 0.0:
		_creak_in = _rng.randf_range(8.0, 20.0)
		sfx("lantern_creak", -12.0)
	_update_hints()


func _draw_stars() -> void:
	for s in _stars:
		var phase := fmod(_t + s[1], s[2])
		if phase < 0.25:
			var p: Vector2 = s[0]
			var c := Color(1, 1, 1, 0.85)
			_star_node.draw_rect(Rect2((p.x - 1) * S, p.y * S, 3 * S, S), c)
			_star_node.draw_rect(Rect2(p.x * S, (p.y - 1) * S, S, 3 * S), c)
		elif phase > s[2] - 0.25:
			_star_node.draw_rect(Rect2(s[0].x * S, s[0].y * S, S, S), Color(0.07, 0.06, 0.16, 0.8))


func sfx(name: String, db := 0.0, from := 0.0, length := 0.0) -> AudioStreamPlayer:
	if not _streams.has(name):
		return null
	var p := AudioStreamPlayer.new()
	p.stream = _streams[name]
	p.volume_db = db
	p.bus = &"SFX"
	add_child(p)
	p.play(from)
	p.finished.connect(p.queue_free)
	if length > 0.0:
		get_tree().create_timer(length).timeout.connect(func(): if is_instance_valid(p): p.queue_free())
	return p


func _start_ambience() -> void:
	var bed := get_node_or_null("/root/Ambience")
	if bed:
		bed.play(SFX + "roof_ambience_loop.ogg", -3.0)
		return
	if _amb != null or not _streams.has("roof_ambience_loop"):
		return
	var st: AudioStream = _streams["roof_ambience_loop"]
	if st is AudioStreamOggVorbis:
		st.loop = true
	_amb = AudioStreamPlayer.new()
	_amb.stream = st
	_amb.volume_db = -3.0
	_amb.bus = &"SFX"
	add_child(_amb)
	_amb.play()


## The film hands the room over: same frame, same picture. Input is on from here.
func begin_play(skipped: bool) -> void:
	_settle = int(film_crop.y) - BAR_ROWS
	film_mode = false
	_settle_down()
	inky.release_pose()
	librarian.play("idle", true)
	_start_ambience()
	_hint_move.arm()
	if skipped:
		_after_spawn.call_deferred()


func _settle_down() -> void:
	while _settle > 0:
		await get_tree().create_timer(0.05).timeout
		_settle -= 1


func _after_spawn() -> void:
	var st := story()
	# A skipped film never showed the request, so it is shown once here as a box.
	if st and st.has_flag("film_skipped") and not st.has_flag("page_fetched") and not st.has_flag("roof_task_shown"):
		st.set_flag("roof_task_shown")
		await get_tree().create_timer(0.5).timeout
		if not Talk.active:
			Talk.start(_talk("roof_skip_task"))


func _talk(id: String) -> Array:
	var st := story()
	var lines: Array = st.dialogue(id) if st else FALLBACK_TALKS.get(id, [])
	var out := []
	for l in lines:
		var line: Dictionary = (l as Dictionary).duplicate()
		line["portrait"] = false  # the Librarian is right there on the roof
		out.append(line)
	return out


# Copies of the roof lines in data/dialogue_first15.json, used only when the Story autoload is missing
# (this branch on its own).
const FALLBACK_TALKS := {
	"roof_skip_task": [{"speaker": "librarian", "text": "Oh, not again. Could you grab it?"}],
	"roof_before_page": [{"speaker": "librarian", "text": "It went that way. By the lantern."}],
	"roof_ledge_first": [{"speaker": "librarian", "text": "Ha. I can't do that. I tried once and cracked a slate."}],
	"roof_with_page": [
		{"speaker": "librarian", "text": "Keep hold of it. If I take it, it ends up in my antlers."},
		{"speaker": "librarian", "text": "Take it down to my desk for me. You can go through here.", "after": "skylight_open"},
		{"speaker": "librarian", "text": "It's soft at the bottom, I promise. I'll go the long way."}],
}


func _on_landed(y: float) -> void:
	if film_mode:
		return
	sfx("ink_plip", -8.0)
	var ledge: Array = layout["ledges"][0]
	if absf(y - float(ledge[2])) < 0.5:
		_short_jumps = 0
		if not _ledge_seen and not has_page:
			_ledge_seen = true
			_say_later("roof_ledge_first")
	elif not has_page and inky.feet.x > float(ledge[0]) - 34.0:
		_short_jumps += 1  # jumped by the ledge and came back down: after two, show "hold"


func _say_later(id: String) -> void:
	await get_tree().create_timer(0.25).timeout
	if not Talk.active and not input_blocked():
		Talk.start(_talk(id))


func _update_hints() -> void:
	var blocked := input_blocked()
	var show_hold := not blocked and not has_page and _short_jumps >= 2 and plat.on_floor()
	_hint_jump.armed = show_hold
	if not show_hold and _hint_jump.showing:
		_hint_jump.visible = false
		_hint_jump.showing = false
	_hold_label.visible = _hint_jump.showing
	var at_page := not blocked and not has_page and _near_page()
	_hint_page.armed = at_page
	if not at_page and _hint_page.showing:
		_hint_page.visible = false
		_hint_page.showing = false
	var at_sky := not blocked and skylight_open
	_hint_down.armed = at_sky
	if not at_sky and _hint_down.showing:
		_hint_down.visible = false
		_hint_down.showing = false


func _near_page() -> bool:
	var p: Dictionary = layout["page"]
	return absf(inky.feet.x - float(p["feet"][0])) <= float(p["reach"]) and inky.feet.y <= float(p["feet"][1]) + 0.5


func _in_skylight() -> bool:
	var z: Array = layout["skylight"]["zone"]
	return inky.feet.x >= z[0] and inky.feet.x <= z[2]


func _on_interact() -> void:
	if not has_page and _near_page():
		_pick_up_page()
	elif skylight_open and _in_skylight():
		_drop()
	elif feet_in(layout["librarian"]["talk_zone"]):
		if not has_page:
			Talk.start(_talk("roof_before_page"))
		elif not _task_given:
			_give_task()
		elif skylight_open:
			Talk.start([_talk("roof_with_page").back()])


func _on_down() -> void:
	if skylight_open and _in_skylight() and plat.on_floor():
		_drop()


func _take_page(with_fx: bool) -> void:
	has_page = true
	_page_layer.visible = false
	_page_held.visible = true
	if with_fx:
		sfx("page_flutter", -8.0, 0.0, 0.4)
		_toast.text = "a loose page"
		_toast.visible = true
		_toast_t = 2.2


func _pick_up_page() -> void:
	# The page hops to him in a stepped arc (8 steps), then he carries it.
	_lock = true
	var from := Vector2(257, 105)
	var fly := Sprite2D.new()
	fly.texture = _page_held.texture
	fly.centered = false
	fly.scale = Vector2(S, S)
	add_child(fly)
	_page_layer.visible = false
	sfx("page_flutter", -8.0, 0.0, 0.4)
	for i in 8:
		var k := float(i + 1) / 8.0
		var to := inky.feet + Vector2(-5.0, -24.0)
		var p := from.lerp(to, k) + Vector2(0, -sin(k * PI) * 10.0)
		fly.position = p.round() * S
		await get_tree().create_timer(0.05).timeout
	fly.queue_free()
	_take_page(false)
	_toast.text = "a loose page"
	_toast.visible = true
	_toast_t = 2.2
	if story():
		story().set_flag("page_fetched")
		story().set_flag("opening_page")
	_lock = false


func _give_task() -> void:
	_task_given = true
	var lines := _talk("roof_with_page")
	var first := []
	var rest := []
	var split := false
	for l in lines:
		(rest if split else first).append(l)
		if l.get("after", "") == "skylight_open":
			split = true
	Talk.start(first)
	await Talk.finished
	if rest.is_empty() and not split:
		return
	if story():
		story().set("event_running", true)
	await _open_skylight()
	if story():
		story().set("event_running", false)
	if not rest.is_empty():
		Talk.start(rest)
		await Talk.finished


## The skylight event (hard input lock, about 1.6 s): the Librarian lifts the pane, warm light comes up.
func _open_skylight() -> void:
	_lock = true
	await get_tree().create_timer(0.3).timeout
	sfx("skylight_open")
	_pane.visible = true
	for f in 3:
		_pane.region_rect = Rect2(f * 54, 0, 54, 48)
		await get_tree().create_timer(0.33).timeout
	skylight_open = true
	_glow.queue_free()
	var lantern: Array = layout["lantern"]
	_glow = LampGlow.new([[lantern[0], lantern[1], 13, "lamp"], [34, 128, 22, "lamp"], [34, 118, 12, "candle"]])
	add_child(_glow)
	await get_tree().create_timer(0.3).timeout
	_lock = false


## Shows the skylight already open (for a test or a reload).
func set_skylight_open() -> void:
	skylight_open = true
	_pane.visible = true
	_pane.region_rect = Rect2(108, 0, 54, 48)


func _drop() -> void:
	if _lock:
		return
	_lock = true
	sfx("drop_whoosh", -2.0)
	var p := inky as InkyPlatformer
	var x0 := p.feet.x
	var y0 := p.feet.y
	# A small hop to the middle of the pane, then down into the light.
	for i in 12:
		var k := float(i + 1) / 12.0
		var at := Vector2(lerpf(x0, 34.0, k), lerpf(y0, 126.0, k) - sin(k * PI) * 14.0)
		p.pose_at(at, "jump_rise" if k < 0.5 else "jump_fall", 0 if k < 0.5 else int(i % 2))
		await get_tree().create_timer(0.03).timeout
	_fall_in(p)
	if story():
		story().roof_done()
	else:
		SceneManager.goto("loft", "from_roof")


func _fall_in(p: InkyPlatformer) -> void:
	for i in 10:
		p.pose_at(p.feet + Vector2(0, 2.0 + i), "jump_fall", i % 2)
		if not is_inside_tree():
			return
		await get_tree().create_timer(0.03).timeout
	p.visible = false
