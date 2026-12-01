extends Node
## Automated play-test. Does nothing in normal play.
## Run:  godot --path . -- --autotest [--shots=/some/dir]
## It drives Inky with real key / joypad events (so the input map is tested too), walks through
## every door both ways, jumps and crouches in both HKM rooms, triggers the apprentice wave and
## both dialogues, prints PASS/FAIL lines and quits with exit code 0 (all passed) or 1.

const LOBBY := "Lobby"
var _results: Array[String] = []
var _fails := 0
var _shots_dir := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--autotest" in args:
		queue_free()
		return
	for a in args:
		if a.begins_with("--shots="):
			_shots_dir = a.trim_prefix("--shots=")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


# ---------------------------------------------------------------- helpers

func check(ok: bool, what: String) -> void:
	var line := ("PASS  " if ok else "FAIL  ") + what
	if not ok:
		_fails += 1
	_results.append(line)
	print(line)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func secs(t: float) -> void:
	await frames(int(round(t * 60.0)))


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func joy(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(1)


func inky() -> Node2D:
	return SceneManager.get_player()


func room() -> Node:
	return get_tree().current_scene


func shot(name: String) -> void:
	if _shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shots_dir.path_join(name + ".png"))


## Hold a key until `done` returns true or `timeout` seconds pass. Returns true if done.
## Stops early (returning false) if a room change starts, unless `through_fade` is set.
func hold_until(code: Key, done: Callable, timeout: float, through_fade := false) -> bool:
	key(code, true)
	var n := 0
	var ok := false
	while n < int(timeout * 60.0):
		await frames(1)
		n += 1
		if SceneManager.busy and not through_fade:
			break
		if done.call():
			ok = true
			break
	key(code, false)
	await frames(1)
	return ok


## UDLR: walk (with arrow keys or WASD) until Inky's feet are at `target` (within 1 px per axis).
func udlr_walk_to(target: Vector2, use_wasd := false) -> bool:
	var p := inky()
	var left := KEY_A if use_wasd else KEY_LEFT
	var right := KEY_D if use_wasd else KEY_RIGHT
	var up := KEY_W if use_wasd else KEY_UP
	var down := KEY_S if use_wasd else KEY_DOWN
	var ok := true
	if p.global_position.x < target.x - 1:
		ok = await hold_until(right, func(): return p.global_position.x >= target.x - 1, 20) and ok
	elif p.global_position.x > target.x + 1:
		ok = await hold_until(left, func(): return p.global_position.x <= target.x + 1, 20) and ok
	if p.global_position.y < target.y - 1:
		ok = await hold_until(down, func(): return p.global_position.y >= target.y - 1, 20) and ok
	elif p.global_position.y > target.y + 1:
		ok = await hold_until(up, func(): return p.global_position.y <= target.y + 1, 20) and ok
	return ok


## HKM: walk until Inky's x is within 1 px of `x`.
func hkm_walk_to(x: float) -> bool:
	var p := inky()
	if p.global_position.x < x - 1:
		return await hold_until(KEY_RIGHT, func(): return p.global_position.x >= x - 1, 20)
	if p.global_position.x > x + 1:
		return await hold_until(KEY_LEFT, func(): return p.global_position.x <= x + 1, 20)
	return true


## Wait until a room change has finished and the named room is loaded.
func wait_room(room_name: String, timeout := 5.0) -> bool:
	var n := 0
	while n < int(timeout * 60.0):
		await frames(1)
		n += 1
		if not SceneManager.busy and room() and room().name == room_name and inky() != null:
			await frames(2)
			return true
	return false


func near(a: Vector2, b: Vector2, tol := 1.5) -> bool:
	return a.distance_to(b) <= tol


func spawn_pos(spawn: String) -> Vector2:
	return room().get_node("Spawns/" + spawn).global_position


## HKM: press jump (Space), keep it held, and return the highest point reached (smallest y).
func jump_and_measure(hold_frames: int, code: Key = KEY_SPACE) -> Dictionary:
	var p := inky()
	var start_y := p.global_position.y
	var top := start_y
	key(code, true)
	var n := 0
	var left_floor := false
	var saw := {}
	while n < 240:
		await frames(1)
		n += 1
		if n == hold_frames:
			key(code, false)
		top = minf(top, p.global_position.y)
		saw[p._anim] = true
		if not p.is_on_floor():
			left_floor = true
		elif left_floor:
			break
	key(code, false)
	await frames(1)
	return {"height": start_y - top, "landed_y": p.global_position.y, "left": left_floor, "anims": saw}


# ---------------------------------------------------------------- the test run

func _run() -> void:
	await frames(10)
	print("=== AUTOTEST START ===")
	await _test_lobby_start()
	await _test_lobby_to_library()
	await _test_library()
	await _test_library_to_lobby()
	await _test_lobby_to_bar()
	await _test_bar()
	await _test_bar_to_lobby()
	print("=== AUTOTEST DONE: %d checks, %d failed ===" % [_results.size(), _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _test_lobby_start() -> void:
	check(room().name == LOBBY, "game starts in the lobby (got %s)" % room().name)
	var p := inky()
	check(near(p.global_position, spawn_pos("start")), "Inky starts on the lobby 'start' spawn")
	await shot("01_lobby_start")
	# Walk right with D for 1 s: 64 px/s.
	var x0 := p.global_position.x
	key(KEY_D, true)
	await secs(1.0)
	key(KEY_D, false)
	await frames(1)
	var dx := p.global_position.x - x0
	check(absf(dx - 64.0) <= 3.0, "UDLR walk speed ~64 px/s (moved %.1f px in 1 s)" % dx)
	check(p.facing == "right", "UDLR faces right after walking right")
	# Diagonal (W + A): 64 px/s total, so each axis about 45 px/s.
	var p0 := p.global_position
	key(KEY_W, true)
	key(KEY_A, true)
	await secs(1.0)
	key(KEY_W, false)
	key(KEY_A, false)
	await frames(1)
	var d := p.global_position - p0
	check(absf(d.length() - 64.0) <= 3.0 and d.x < 0 and d.y < 0, "UDLR diagonal moves 64 px/s (moved %s)" % str(d.round()))
	# D-pad (joypad) moves too.
	p0 = p.global_position
	joy(JOY_BUTTON_DPAD_DOWN, true)
	await secs(0.5)
	joy(JOY_BUTTON_DPAD_DOWN, false)
	await frames(1)
	check(p.global_position.y - p0.y > 25.0, "D-pad down moves Inky down (%.1f px)" % (p.global_position.y - p0.y))
	check(p.facing == "down", "UDLR faces down after moving down")

	# Camera follows and stays clamped to the room (672x480): go to the top-left corner.
	var cam: Camera2D = p.get_node("Camera")
	await udlr_walk_to(Vector2(20, 60))
	check(room().name == LOBBY, "walking along the left wall does not trigger any door")
	await frames(2)
	check(p.global_position.x >= 20.0 and p.global_position.x <= 23.0, "left wall stops Inky (x=%.1f)" % p.global_position.x)
	check(p.global_position.y >= 69.5 and p.global_position.y <= 71.0, "back wall stops Inky (y=%.1f)" % p.global_position.y)
	check(near(cam.get_screen_center_position(), Vector2(160, 120)), "camera clamped at top-left (centre %s)" % str(cam.get_screen_center_position()))
	await shot("02_lobby_top_left")
	# Route around the doors: down the left side, across the middle, then along the bottom wall.
	await udlr_walk_to(Vector2(20, 200), true)
	await udlr_walk_to(Vector2(600, 470), true)
	await udlr_walk_to(Vector2(660, 470), true)
	check(room().name == LOBBY, "walking to the bottom-right corner does not trigger any door")
	await frames(2)
	check(p.global_position.x <= 652.0, "right wall stops Inky (x=%.1f)" % p.global_position.x)
	check(p.global_position.y <= 464.5, "bottom wall stops Inky (y=%.1f)" % p.global_position.y)
	check(near(cam.get_screen_center_position(), Vector2(512, 360)), "camera clamped at bottom-right (centre %s)" % str(cam.get_screen_center_position()))
	await shot("03_lobby_bottom_right")
	# Middle of the room: camera centred on Inky.
	await udlr_walk_to(Vector2(336, 240))
	await frames(2)
	check(near(cam.get_screen_center_position(), p.global_position, 2.0), "camera follows Inky in the middle of the room")


func _test_lobby_to_library() -> void:
	var p := inky()
	var door := room().get_node("Doors/LibraryDoor")
	await udlr_walk_to(Vector2(176, 100))
	# Walk up into the Library door: prompt shows, then the fade starts on its own.
	var touched := await hold_until(KEY_UP, func(): return door.is_touching(), 5)
	check(touched, "walking up reaches the Library door")
	await frames(2)
	check(door._prompt.visible, "Library door prompt shows")
	check(not SceneManager.busy, "fade does not start instantly on touch (prompt first)")
	await shot("04_library_door_prompt")
	await secs(0.45)
	check(SceneManager.busy, "fade to black starts after the prompt")
	await secs(0.2)
	await shot("05_fade_black")
	var ok := await wait_room("Library")
	check(ok, "Library door loads the Library")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_lobby")), "Inky placed on Library 'from_lobby' spawn (%s)" % str(inky().global_position))
	check(inky().facing == "right", "Inky faces right on entering the Library")
	await shot("06_library_enter")


func _hkm_jump_crouch_tests(where: String) -> void:
	var p := inky()
	await frames(5)
	check(p.is_on_floor(), "%s: Inky stands on the floor" % where)
	# Walk speed 60 px/s.
	var x0 := p.global_position.x
	key(KEY_RIGHT, true)
	await secs(1.0)
	key(KEY_RIGHT, false)
	await frames(1)
	var dx := p.global_position.x - x0
	check(absf(dx - 60.0) <= 3.0, "%s: walk speed ~60 px/s (moved %.1f px in 1 s)" % [where, dx])
	# Left walk with A turns him round (mirrored sprite).
	key(KEY_A, true)
	await secs(0.2)
	key(KEY_A, false)
	await frames(2)
	check(p.facing == "left" and p.get_node("Sprite").flip_h, "%s: walking left mirrors the sprite" % where)
	# Full jump (hold): about 80 px.
	var j := await jump_and_measure(200)
	check(j["left"] and absf(j["height"] - 80.0) <= 4.0, "%s: held jump height ~80 px (got %.1f)" % [where, j["height"]])
	check(j["anims"].has("jump_rise") and j["anims"].has("jump_apex") and j["anims"].has("jump_fall"), "%s: jump plays rise/apex/fall frames %s" % [where, str(j["anims"].keys())])
	await frames(2)
	check(p.state == "land" or p._anim == "land" or j["anims"].has("land") or p._anim == "idle", "%s: lands (anim now %s)" % [where, p._anim])
	await secs(0.3)
	# Short hop: release after 3 frames -> much lower (variable jump height).
	var h := await jump_and_measure(3)
	check(h["height"] < 40.0 and h["height"] > 5.0, "%s: tapped jump is a short hop (%.1f px)" % [where, h["height"]])
	await secs(0.3)
	# Joypad A jumps too.
	var y0 := p.global_position.y
	joy(JOY_BUTTON_A, true)
	await frames(8)
	var rose := y0 - p.global_position.y
	joy(JOY_BUTTON_A, false)
	await secs(1.0)
	check(rose > 10.0, "%s: joypad A jumps (rose %.1f px in 8 frames)" % [where, rose])
	# Crouch with Down: collider swaps, crouch_enter then crouch_hold, no walking.
	key(KEY_DOWN, true)
	await secs(0.2)
	check(p.crouching and p.state == "crouch", "%s: Down crouches" % where)
	check(p._anim == "crouch_hold", "%s: crouch_enter then crouch_hold (anim %s)" % [where, p._anim])
	check(p.get_node("StandShape").disabled and not p.get_node("CrouchShape").disabled, "%s: crouch collider active" % where)
	x0 = p.global_position.x
	key(KEY_RIGHT, true)
	await secs(0.3)
	key(KEY_RIGHT, false)
	check(absf(p.global_position.x - x0) < 0.5, "%s: no walking while crouched" % where)
	await shot("%s_crouch" % where.to_lower())
	key(KEY_DOWN, false)
	await frames(2)
	check(not p.crouching, "%s: releasing Down stands up" % where)
	await secs(0.2)
	check(p._anim == "idle", "%s: back to idle after crouch_exit (anim %s)" % [where, p._anim])
	# S crouches too.
	key(KEY_S, true)
	await secs(0.15)
	check(p.crouching, "%s: S crouches" % where)
	key(KEY_S, false)
	await secs(0.2)


func _test_library() -> void:
	await _hkm_jump_crouch_tests("Library")
	var p := inky()
	# Jump onto platform 1 (top y 168, x 112-176): from x 90, jump and hold right.
	await hkm_walk_to(90)
	key(KEY_RIGHT, true)
	key(KEY_SPACE, true)
	await secs(0.9)
	key(KEY_SPACE, false)
	key(KEY_RIGHT, false)
	await frames(30)
	check(p.is_on_floor() and absf(p.global_position.y - 168.0) < 0.6, "Library: jumped onto platform 1 (y=%.1f)" % p.global_position.y)
	await shot("07_library_platform")
	# Coyote time: walk off the right edge of platform 1, press jump 4 frames (~67 ms) after leaving.
	key(KEY_RIGHT, true)
	var n := 0
	while p.is_on_floor() and n < 300:
		await frames(1)
		n += 1
	await frames(3)
	key(KEY_SPACE, true)
	await frames(3)
	check(p.velocity.y < -200.0, "Library: coyote jump works ~67 ms after leaving the edge (vy=%.0f)" % p.velocity.y)
	key(KEY_SPACE, false)
	key(KEY_RIGHT, false)
	# Land, then test the jump buffer: press jump while falling, just before touching the floor.
	n = 0
	while not p.is_on_floor() and n < 300:
		await frames(1)
		n += 1
	await secs(0.3)
	# Too-late coyote (after 150 ms) must NOT jump: walk off platform again later. First the buffer:
	key(KEY_SPACE, true)
	await secs(0.5)
	key(KEY_SPACE, false)
	n = 0
	while (p.velocity.y < 300.0 or p.global_position.y < 196.0) and n < 300 and not p.is_on_floor():
		await frames(1)
		n += 1
	# Now about 4 px above the floor going ~400 px/s, i.e. ~1-3 frames before landing.
	key(KEY_SPACE, true)
	await frames(1)
	key(KEY_SPACE, false)
	var jumped := false
	for i in 12:
		await frames(1)
		if p.velocity.y < -100.0:   # released already, so the jump is cut to half speed
			jumped = true
			break
	check(jumped, "Library: jump buffer (press just before landing) jumps on landing")
	n = 0
	while not p.is_on_floor() and n < 300:
		await frames(1)
		n += 1
	await secs(0.3)
	# A press 300 ms before landing is outside the buffer: no jump on landing.
	key(KEY_SPACE, true)
	await frames(2)
	key(KEY_SPACE, false)
	n = 0
	while p.velocity.y < 0.0 and n < 300:
		await frames(1)
		n += 1
	while p.global_position.y < 150.0 and n < 300:
		await frames(1)
		n += 1
	key(KEY_SPACE, true)
	await frames(1)
	key(KEY_SPACE, false)
	var rejump := false
	for i in 40:
		await frames(1)
		if p.is_on_floor():
			break
	for i in 10:
		await frames(1)
		if p.velocity.y < -200.0:
			rejump = true
	check(not rejump, "Library: a jump pressed too early (>100 ms before landing) is not buffered")
	# Head bump: jump under platform 1 and check he doesn't pass through it.
	await hkm_walk_to(144)
	var j := await jump_and_measure(200)
	check(j["height"] < 20.0, "Library: platform blocks the jump from below (rose %.1f px)" % j["height"])
	await secs(0.3)


func _test_library_to_lobby() -> void:
	var p := inky()
	await hkm_walk_to(60)
	var ok := await hold_until(KEY_LEFT, func(): return SceneManager.busy, 5, true)
	check(ok, "walking left into the Library's left-edge door starts the fade")
	ok = await wait_room(LOBBY)
	check(ok, "Library door returns to the lobby")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_library")), "Inky placed in front of the Library door (%s)" % str(inky().global_position))
	check(inky().facing == "down", "Inky faces down, away from the Library door")
	var cam: Camera2D = inky().get_node("Camera")
	check(near(cam.get_screen_center_position(), Vector2(176, 120), 2.0), "camera snapped to Inky's new spot (centre %s)" % str(cam.get_screen_center_position()))
	await secs(0.6)
	check(room().name == LOBBY and not SceneManager.busy, "standing on the lobby spawn does not re-enter the Library")
	await shot("08_back_from_library")


func _test_lobby_to_bar() -> void:
	var door := room().get_node("Doors/BarDoor")
	await udlr_walk_to(Vector2(600, 262))
	# Walk right until touching, then press E at once: interact goes through without waiting.
	var touched := await hold_until(KEY_RIGHT, func(): return door.is_touching(), 5)
	check(touched, "walking right reaches the Bar door")
	await frames(1)
	await tap(KEY_E)
	check(SceneManager.busy, "pressing E at the Bar door goes through at once")
	var ok := await wait_room("Bar")
	check(ok, "Bar door loads the Bar")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_lobby")), "Inky placed on Bar 'from_lobby' spawn")
	await shot("09_bar_enter")


func _test_bar() -> void:
	var p := inky()
	var app := room().get_node("NPCs/Apprentice")
	var bart := room().get_node("NPCs/Bartender")
	check(app._sprite.animation == "idle", "Bar: apprentice idles at first")
	check(bart.current_animation() == "idle", "Bar: bartender idles at first")
	await _hkm_jump_crouch_tests("Bar")
	await hkm_walk_to(100)
	await secs(0.2)
	check(app._sprite.animation == "idle", "Bar: apprentice still idle while Inky is far")
	# Walk towards her until she starts waving.
	var waved := await hold_until(KEY_RIGHT, func(): return app._sprite.animation == "cheer", 5)
	var dist: float = absf(app.global_position.x - p.global_position.x)
	check(waved, "Bar: apprentice waves when Inky arrives (at %.0f px)" % dist)
	check(dist <= 40.5 and dist >= 36.0, "Bar: wave triggers at ~40 px")
	await secs(0.5)
	await shot("10_apprentice_wave")
	var t := 0.5
	while app._sprite.animation == "cheer" and t < 3.0:
		await frames(1)
		t += 1.0 / 60.0
	check(absf(t - 1.0) <= 0.1, "Bar: wave lasts ~1.0 s then idle (%.2f s)" % t)
	# Standing still nearby: no second wave.
	await secs(1.0)
	check(app._sprite.animation == "idle", "Bar: she waves once, not on loop, while Inky stays")
	# Leave and come back inside the 4 s cooldown: no wave.
	await hkm_walk_to(120)
	await hold_until(KEY_RIGHT, func(): return p.global_position.x >= 165.0, 5)
	await frames(3)
	check(app._sprite.animation == "idle", "Bar: no wave when coming back within the 4 s cooldown")
	# After the cooldown she waves again.
	await hkm_walk_to(120)
	await secs(3.0)
	var again := await hold_until(KEY_RIGHT, func(): return app._sprite.animation == "cheer", 5)
	check(again, "Bar: waves again after the cooldown")
	await secs(1.2)

	# Apprentice dialogue (Enter key), movement locked while open.
	await hkm_walk_to(196)
	await frames(2)
	var tz := room().get_node("NPCs/ApprenticeTalk")
	check(tz._prompt.visible, "Bar: talk prompt shows near the apprentice")
	await shot("11_apprentice_prompt")
	await tap(KEY_ENTER)
	check(Dialogue.is_open and Dialogue.speaker == "Apprentice", "Bar: Enter near the apprentice opens her dialogue (%s)" % Dialogue.speaker)
	await shot("12_apprentice_dialogue")
	var x0 := p.global_position.x
	key(KEY_RIGHT, true)
	await secs(0.3)
	key(KEY_RIGHT, false)
	check(absf(p.global_position.x - x0) < 0.5, "Bar: Inky can't walk while dialogue is open")
	await tap(KEY_E)
	check(not Dialogue.is_open, "Bar: E closes the dialogue")
	await frames(3)

	# Bartender: shake loop when Inky is close.
	check(bart.current_animation() == "idle", "Bar: bartender idle while Inky is at the apprentice")
	await hkm_walk_to(276)
	await frames(3)
	check(bart.current_animation() == "shake", "Bar: bartender shakes when Inky is close")
	await secs(0.6)
	check(bart.current_animation() == "shake", "Bar: shake keeps looping while Inky stays")
	await shot("13_bartender_shake")
	await tap(KEY_E)
	check(Dialogue.is_open and Dialogue.speaker == "Bartender", "Bar: E near the bartender opens his dialogue (%s)" % Dialogue.speaker)
	await shot("14_bartender_dialogue")
	await tap(KEY_E)
	check(not Dialogue.is_open, "Bar: E closes the bartender's dialogue")
	await hkm_walk_to(120)
	await secs(0.7)
	check(bart.current_animation() == "idle", "Bar: bartender goes back to idle when Inky leaves")


func _test_bar_to_lobby() -> void:
	var ok := await hold_until(KEY_LEFT, func(): return SceneManager.busy, 8, true)
	check(ok, "walking left into the Bar door starts the fade")
	ok = await wait_room(LOBBY)
	check(ok, "Bar door returns to the lobby")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_bar")), "Inky placed in front of the Bar door (%s)" % str(inky().global_position))
	check(inky().facing == "left", "Inky faces left, away from the Bar door")
	await secs(0.6)
	check(room().name == LOBBY and not SceneManager.busy, "standing on the lobby spawn does not re-enter the Bar")
	await shot("15_back_from_bar")
	# Round trip again via the Library door with Enter, to be sure doors still work after returning.
	var door := room().get_node("Doors/LibraryDoor")
	await udlr_walk_to(Vector2(176, 100))
	await hold_until(KEY_W, func(): return door.is_touching(), 5)
	await tap(KEY_ENTER)
	check(SceneManager.busy, "Enter at the Library door goes through at once")
	ok = await wait_room("Library")
	check(ok, "second trip into the Library works")
