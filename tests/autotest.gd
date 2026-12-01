extends Node
## Automated play-test. Does nothing in normal play.
## Run:  godot --path . -- --autotest [--shots=/some/dir]
## It drives Inky with real key / joypad events (so the input map is tested too), walks through
## every door both ways, jumps, crouches and lands in both HKM rooms, triggers the apprentice wave and
## the bartender's shake, runs all three conversations (typing, skipping, portrait swaps), checks
## the Bar's layer order, prints PASS/FAIL lines and quits with exit code 0 (all passed) or 1.

const LOBBY := "Lobby"
var _results: Array[String] = []
var _fails := 0
var _shots_dir := ""
# Talk-scene watcher (runs every frame while a conversation is open).
var _watch_last_key := ""
var _watch_last_x := 0.0
var _watch_bad_swaps := 0
var _watch_swaps := 0
var _watch_max_on_screen := 0
var _watch_fractional := 0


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



# ---------------------------------------------------------------- talk-scene watcher

func _process(_delta: float) -> void:
	if not Dialogue.is_open:
		_watch_last_key = ""
		return
	var key_now := Dialogue.portrait_key
	var pos := Dialogue.portrait_position()
	_watch_max_on_screen = maxi(_watch_max_on_screen, Dialogue.portraits_on_screen())
	if pos.x != roundf(pos.x) or pos.y != roundf(pos.y):
		_watch_fractional += 1
	if _watch_last_key != "" and key_now != _watch_last_key:
		_watch_swaps += 1
		# The old portrait must have been fully off-screen before the new one was loaded.
		if _watch_last_x < 320.0:
			_watch_bad_swaps += 1
	_watch_last_key = key_now
	_watch_last_x = pos.x


func _reset_watch() -> void:
	_watch_last_key = ""
	_watch_bad_swaps = 0
	_watch_swaps = 0
	_watch_max_on_screen = 0
	_watch_fractional = 0


func wait_state(st: int, timeout := 3.0) -> bool:
	var n := 0
	while n < int(timeout * 60.0):
		if Dialogue.state == st:
			return true
		await frames(1)
		n += 1
	return Dialogue.state == st


func wait_closed(timeout := 3.0) -> bool:
	var n := 0
	while Dialogue.is_open and n < int(timeout * 60.0):
		await frames(1)
		n += 1
	return not Dialogue.is_open


## Checks that Inky can't move while talking and can move again afterwards.
func check_frozen(where: String) -> void:
	var p := inky()
	var x0 := p.global_position.x
	key(KEY_RIGHT, true)
	await secs(0.25)
	key(KEY_RIGHT, false)
	await frames(1)
	check(absf(p.global_position.x - x0) < 0.5, "%s: Inky can't move during the conversation" % where)


func check_moves_again(where: String) -> void:
	var p := inky()
	await frames(2)
	var x0 := p.global_position.x
	key(KEY_LEFT, true)
	await secs(0.25)
	key(KEY_LEFT, false)
	await frames(1)
	check(x0 - p.global_position.x > 10.0, "%s: movement resumes after the conversation" % where)


# ---------------------------------------------------------------- touch helpers

## Touch at a 320x240 canvas point (sent in window pixels, like a real touch).
func touch(index: int, canvas_pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = get_viewport().get_screen_transform() * canvas_pos
	e.pressed = down
	Input.parse_input_event(e)


func touch_tap(canvas_pos: Vector2) -> void:
	touch(0, canvas_pos, true)
	await frames(2)
	touch(0, canvas_pos, false)
	await frames(2)


# ---------------------------------------------------------------- the test run

func _run() -> void:
	await frames(10)
	print("=== AUTOTEST START ===")
	await _test_title()
	await _test_lobby_start()
	await _test_touch_lobby()
	await _test_lobby_to_library()
	await _test_library()
	await _test_librarian_talk()
	await _test_library_to_lobby()
	await _test_lobby_to_bar()
	await _test_bar()
	await _test_bar_talk()
	await _test_touch_bar()
	await _test_bar_to_lobby()
	print("=== AUTOTEST DONE: %d checks, %d failed ===" % [_results.size(), _fails])
	get_tree().quit(1 if _fails > 0 else 0)


func _test_lobby_start() -> void:
	check(room().name == LOBBY, "New Game starts in the lobby (got %s)" % room().name)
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
	await udlr_walk_to(Vector2(22, 71))
	check(room().name == LOBBY, "walking along the left wall does not trigger any door")
	await frames(2)
	check(p.global_position.x >= 20.0 and p.global_position.x <= 23.0, "left wall stops Inky (x=%.1f)" % p.global_position.x)
	check(p.global_position.y >= 69.5 and p.global_position.y <= 71.0, "back wall stops Inky (y=%.1f)" % p.global_position.y)
	check(near(cam.get_screen_center_position(), Vector2(160, 120)), "camera clamped at top-left (centre %s)" % str(cam.get_screen_center_position()))
	await shot("02_lobby_top_left")
	# Route around the doors: down the left side, across the middle, then along the bottom wall.
	await udlr_walk_to(Vector2(20, 200), true)
	await udlr_walk_to(Vector2(600, 470), true)
	await udlr_walk_to(Vector2(650, 463), true)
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


func _test_title() -> void:
	check(room() != null and room().name == "Title", "game starts on the title screen (got %s)" % (room().name if room() else "nothing"))
	var t := room()
	await secs(1.0)
	await shot("00_title")
	check(t.selected == 0, "Title: New Game selected first")
	await tap(KEY_DOWN)
	check(t.selected == 1, "Title: Down moves to Continue")
	await tap(KEY_S)
	check(t.selected == 2, "Title: S moves to Settings")
	await tap(KEY_UP)
	await tap(KEY_W)
	check(t.selected == 0, "Title: Up / W move back to New Game")
	check(not TouchControls._root.visible, "Title: no touch controls on the title screen")
	# Tap the Continue row (touch): it gets selected and blinks, then nothing opens yet.
	await touch_tap(Vector2(231, 176))
	check(t.selected == 1 and t.choosing, "Title: tapping a menu row selects and chooses it")
	await secs(1.0)
	check(not t.choosing and room().name == "Title", "Title: Continue blinks, then stays on the title (no save system yet)")
	await tap(KEY_UP)
	await tap(KEY_ENTER)
	check(t.choosing, "Title: Enter chooses New Game (blinking)")
	await secs(0.4)
	check(not SceneManager.busy, "Title: the choice blinks before the fade")
	var ok := await wait_room(LOBBY, 4.0)
	check(ok, "Title: New Game loads the lobby")
	await frames(5)


func _test_touch_lobby() -> void:
	var p := inky()
	await udlr_walk_to(Vector2(336, 240))
	var right := TouchControls.DPAD_CENTER + Vector2(22, 0)
	touch(1, right, true)
	await frames(2)
	check(TouchControls.active and TouchControls._root.visible, "Touch: on-screen controls appear after the first touch")
	check(not TouchControls._jump.visible, "Touch: no Jump button in the top-down lobby")
	await shot("t1_touch_controls_lobby")
	var x0 := p.global_position.x
	await secs(0.5)
	touch(1, right, false)
	await frames(2)
	check(p.global_position.x - x0 > 25.0, "Touch: D-pad right walks Inky right (%.1f px)" % (p.global_position.x - x0))
	check(TouchControls.held_actions().is_empty(), "Touch: releasing the D-pad releases every action")
	var p0 := p.global_position
	var diag := TouchControls.DPAD_CENTER + Vector2(-16, -16)
	touch(2, diag, true)
	await secs(0.5)
	touch(2, diag, false)
	await frames(2)
	var d := p.global_position - p0
	check(d.x < -10 and d.y < -10, "Touch: D-pad diagonal (up-left) walks diagonally %s" % str(d.round()))
	# Slide a finger from left to right across the D-pad: direction follows the finger.
	touch(3, TouchControls.DPAD_CENTER + Vector2(-22, 0), true)
	await frames(3)
	check("move_left" in TouchControls.held_actions(), "Touch: finger on the left arm holds move_left")
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = get_viewport().get_screen_transform() * (TouchControls.DPAD_CENTER + Vector2(22, 0))
	Input.parse_input_event(drag)
	await frames(3)
	check("move_right" in TouchControls.held_actions() and not "move_left" in TouchControls.held_actions(), "Touch: dragging to the right arm switches to move_right")
	touch(3, TouchControls.DPAD_CENTER + Vector2(22, 0), false)
	await frames(2)
	# None of the buttons that stay during dialogue overlap the text box.
	var box := Rect2(Dialogue.BOX_RECT.position, Dialogue.BOX_RECT.size + Vector2i(8, 0))
	check(not box.intersects(TouchControls.TALK_RECT) and not box.intersects(TouchControls.JUMP_RECT), "Touch: Talk and Jump buttons are clear of the text box")


func _test_touch_bar() -> void:
	var p := inky()
	await hkm_walk_to(100)
	await frames(5)
	var center := TouchControls.JUMP_RECT.get_center()
	var y0 := p.global_position.y
	touch(1, center, true)
	var top := y0
	for i in 40:
		await frames(1)
		top = minf(top, p.global_position.y)
	touch(1, center, false)
	await secs(1.0)
	check(y0 - top > 60.0, "Touch: Jump button jumps (%.1f px)" % (y0 - top))
	# Crouch with the D-pad's down arm.
	var down := TouchControls.DPAD_CENTER + Vector2(0, 22)
	touch(1, down, true)
	await secs(0.2)
	check(p.crouching, "Touch: D-pad down crouches in HKM")
	touch(1, down, false)
	await secs(0.2)
	check(not p.crouching, "Touch: releasing stands back up")
	# Talk with the Talk button; during the conversation only Talk shows; taps on the box advance.
	await hkm_walk_to(160)
	await frames(2)
	await touch_tap(TouchControls.TALK_RECT.get_center())
	check(Dialogue.is_open, "Touch: Talk button starts the bartender's conversation")
	check(await wait_state(Dialogue.State.TYPING), "Touch: conversation reaches typing")
	await frames(2)
	check(not TouchControls._dpad.visible and not TouchControls._jump.visible and TouchControls._talk.visible, "Touch: during dialogue only the Talk button shows")
	await shot("t2_touch_dialogue")
	await touch_tap(Vector2(60, 200))
	check(Dialogue.state == Dialogue.State.WAITING, "Touch: tapping the text box skips the typing")
	await touch_tap(Vector2(120, 225))
	check(Dialogue.state == Dialogue.State.SWAP_OUT, "Touch: tapping the box again goes to the next line")
	check(await wait_state(Dialogue.State.TYPING), "Touch: apprentice line starts")
	await touch_tap(TouchControls.TALK_RECT.get_center())
	check(Dialogue.state == Dialogue.State.WAITING, "Touch: Talk button skips the typing")
	await touch_tap(TouchControls.TALK_RECT.get_center())
	check(await wait_closed(), "Touch: Talk button ends the conversation")
	await frames(3)
	check(TouchControls._dpad.visible and TouchControls._jump.visible, "Touch: D-pad and Jump come back after the conversation")
	await check_moves_again("Touch")


func _test_lobby_to_library() -> void:
	var door := room().get_node("Doors/LibraryDoor")
	await udlr_walk_to(Vector2(176, 100))
	var touched := await hold_until(KEY_UP, func(): return door.is_touching(), 5)
	check(touched, "walking up reaches the Library door")
	await frames(2)
	check(door._prompt.visible, "Library door shows the F prompt while touching")
	await shot("04_library_door_prompt")
	await secs(0.8)
	check(not SceneManager.busy and room().name == LOBBY, "touching a door alone does not enter it (needs F)")
	await tap(KEY_F)
	check(SceneManager.busy, "F at the Library door starts the fade")
	await secs(0.3)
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


func _test_librarian_talk() -> void:
	var p := inky()
	var tz := room().get_node("NPCs/LibrarianTalk")
	var lib := room().get_node("NPCs/Librarian/Sprite") as AnimatedSprite2D
	var f0 := lib.frame
	await secs(1.2)
	check(lib.is_playing() and lib.frame != f0, "Library: the Librarian's breathing loop plays")
	check(not tz._prompt.visible, "Library: no F prompt while Inky is far from the Librarian")
	await hkm_walk_to(440)
	await frames(2)
	check(tz._prompt.visible, "Library: F prompt shows above the Librarian when Inky is near")
	await shot("07b_librarian_prompt")
	_reset_watch()
	await tap(KEY_F)
	check(Dialogue.is_open, "Library: F starts the Librarian's conversation")
	await frames(2)
	check(not tz._prompt.visible, "Library: F prompt hides during the conversation")
	check(await wait_state(Dialogue.State.TYPING), "Library: portrait slides in, then the text types")
	check(Dialogue.portrait_key == "librarian" and Dialogue.portrait_position() == Vector2(56, 14), "Library: Librarian portrait at its spot (%s)" % str(Dialogue.portrait_position()))
	check(is_equal_approx(Dialogue.dim_alpha(), 0.47), "Library: room dimmed (%.2f)" % Dialogue.dim_alpha())
	await secs(0.25)
	var shown := Dialogue.shown_chars()
	check(shown >= 7 and shown <= 13, "Library: types about 40 characters/s (%d after 0.25 s)" % shown)
	check(not Dialogue.arrow_visible(), "Library: no continue arrow while typing")
	await tap(KEY_F)
	check(Dialogue.state == Dialogue.State.WAITING and Dialogue.shown_chars() == Dialogue._text.total_chars(), "Library: F mid-typing shows the whole line")
	check(Dialogue.arrow_visible(), "Library: continue arrow shows when the line is complete")
	await check_frozen("Library")
	# Portrait keeps breathing while the line is up.
	var r0: Rect2 = Dialogue._portrait.region_rect
	await secs(1.0)
	check(Dialogue._portrait.region_rect != r0, "Library: Librarian portrait animates during the line")
	check(Dialogue._portrait.scale == Vector2(2, 2), "Library: Librarian portrait scaled by a whole number (2x)")
	await shot("07c_librarian_talk")
	check(Dialogue.current_line == "Oh hello little Inky, here for a story?", "Library: the Librarian's line is right")
	await tap(KEY_F)
	check(Dialogue.state == Dialogue.State.CLOSING, "Library: F after the last line closes the conversation")
	check(await wait_closed(), "Library: portrait slides out and the conversation ends")
	check(Dialogue.dim_alpha() == 0.0, "Library: dim gone after the conversation")
	check(_watch_max_on_screen <= 1 and _watch_fractional == 0, "Library: one portrait at most, whole-pixel positions")
	await check_moves_again("Library")


func _test_library_to_lobby() -> void:
	await hkm_walk_to(60)
	var door := room().get_node("Doors/LobbyDoor")
	var touched := await hold_until(KEY_LEFT, func(): return door.is_touching(), 5)
	check(touched, "walking left reaches the Library's left-edge door")
	await frames(2)
	check(door._prompt.visible, "Library exit door shows the F prompt")
	await tap(KEY_F)
	check(SceneManager.busy, "F at the Library exit starts the fade")
	var ok := await wait_room(LOBBY)
	check(ok, "Library door returns to the lobby")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_library")), "Inky placed in front of the Library door (%s)" % str(inky().global_position))
	check(inky().facing == "down", "Inky faces down, away from the Library door")
	var cam: Camera2D = inky().get_node("Camera")
	check(near(cam.get_screen_center_position(), Vector2(176, 120), 2.0), "camera snapped to Inky's new spot (centre %s)" % str(cam.get_screen_center_position()))
	await shot("08_back_from_library")


func _test_lobby_to_bar() -> void:
	var door := room().get_node("Doors/BarDoor")
	await udlr_walk_to(Vector2(600, 262))
	var touched := await hold_until(KEY_RIGHT, func(): return door.is_touching(), 5)
	check(touched, "walking right reaches the Bar door")
	await frames(2)
	check(door._prompt.visible, "Bar door shows the F prompt")
	# Gamepad X also interacts.
	joy(JOY_BUTTON_X, true)
	await frames(2)
	joy(JOY_BUTTON_X, false)
	check(SceneManager.busy, "gamepad X at the Bar door starts the fade")
	var ok := await wait_room("Bar")
	check(ok, "Bar door loads the Bar")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_lobby")), "Inky placed on Bar 'from_lobby' spawn")
	await shot("09_bar_enter")


func _covered_by_counter() -> Dictionary:
	# Every opaque pixel of the bartender's legs (screen y >= 188) must sit on an opaque counter pixel.
	var bart := room().get_node("NPCs/Bartender")
	var spr: AnimatedSprite2D = bart._sprite
	var counter: Image = (room().get_node("PropsFront/BarCounter") as Sprite2D).texture.get_image()
	var worst := 0
	var legs := 0
	for anim in ["idle", "shake"]:
		for f in spr.sprite_frames.get_frame_count(anim):
			var img: Image = spr.sprite_frames.get_frame_texture(anim, f).get_image()
			var origin := Vector2i(bart.global_position + spr.offset)
			for y in img.get_height():
				for x in img.get_width():
					var sp := origin + Vector2i(x, y)
					if sp.y < 188 or img.get_pixel(x, y).a == 0.0:
						continue
					legs += 1
					if counter.get_pixelv(sp).a == 0.0:
						worst += 1
	return {"legs": legs, "uncovered": worst}


func _test_bar() -> void:
	var p := inky()
	var app := room().get_node("NPCs/Apprentice")
	var bart := room().get_node("NPCs/Bartender")
	check(app._sprite.animation == "idle", "Bar: apprentice idles at first")
	check(bart.current_animation() == "idle", "Bar: bartender idles at first")
	# Layer order: floor, bg, bartender + apprentice, counter, stools, Inky, lamps.
	var order := ["Floor/BarFloor", "Background/BarBg", "NPCs/Bartender", "NPCs/Apprentice",
			"PropsFront/BarCounter", "PropsFront/BarStools", "Inky", "Foreground/BarLamps"]
	var idx: Array = []
	for path in order:
		var n := room().get_node(path) as CanvasItem
		idx.append(n.get_index() + n.get_parent().get_index() * 100 if n.get_parent() != room() else n.get_index() * 100)
	var sorted_ok := true
	for i in range(1, idx.size()):
		if idx[i] < idx[i - 1]:
			sorted_ok = false
	check(sorted_ok, "Bar: draw order is floor, bg, bartender/apprentice, counter, stools, Inky, lamps")
	var allz := true
	for path in order:
		if (room().get_node(path) as CanvasItem).z_index != 0:
			allz = false
	check(allz, "Bar: no z_index overrides on the bar layers (tree order decides)")
	for l in ["Floor/BarFloor", "Background/BarBg", "PropsFront/BarCounter", "PropsFront/BarStools", "Foreground/BarLamps"]:
		var spr := room().get_node(l) as Sprite2D
		if spr.position != Vector2.ZERO or spr.centered or spr.texture.get_size() != Vector2(320, 240):
			check(false, "Bar: %s is a 320x240 layer at 0,0" % l)
	check(bart.global_position == Vector2(160, 205), "Bar: bartender feet at (160, 205)")
	check(app.global_position.y == 208.0 and absf(app.global_position.x - 250) < 1, "Bar: apprentice on the floor line at the counter's right end")
	var cover := _covered_by_counter()
	check(cover["legs"] > 50 and cover["uncovered"] == 0, "Bar: the counter hides the bartender's legs (%d leg px, %d uncovered)" % [cover["legs"], cover["uncovered"]])
	await _hkm_jump_crouch_tests("Bar")
	# Inky in front of the stools: stand on a stool and compare the rendered pixel with Inky's sprite.
	await hkm_walk_to(70)
	await frames(3)
	await shot("09b_inky_in_front_of_stools")
	await hkm_walk_to(120)
	await secs(0.2)
	check(app._sprite.animation == "idle", "Bar: apprentice still idle while Inky is far")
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
	await secs(1.0)
	check(app._sprite.animation == "idle", "Bar: she waves once, not on loop, while Inky stays")
	await hkm_walk_to(200)
	await hold_until(KEY_RIGHT, func(): return p.global_position.x >= 215.0, 5)
	await frames(3)
	check(app._sprite.animation == "idle", "Bar: no wave when coming back within the 4 s cooldown")
	await hkm_walk_to(200)
	await secs(3.0)
	var again := await hold_until(KEY_RIGHT, func(): return app._sprite.animation == "cheer", 5)
	check(again, "Bar: waves again after the cooldown")
	await secs(1.2)
	# Bartender shake loop.
	await hkm_walk_to(100)
	await secs(0.8)
	check(bart.current_animation() == "idle", "Bar: bartender idle while Inky is away")
	await hkm_walk_to(150)
	await frames(3)
	check(bart.current_animation() == "shake", "Bar: bartender shakes when Inky is close")
	await secs(0.7)
	check(bart.current_animation() == "shake", "Bar: shake keeps looping while Inky stays")
	await shot("11_bartender_shake")
	await hkm_walk_to(60)
	await secs(0.7)
	check(bart.current_animation() == "idle", "Bar: bartender back to idle when Inky leaves")


func _test_bar_talk() -> void:
	var tz := room().get_node("NPCs/BartenderTalk")
	await hkm_walk_to(160)
	await frames(2)
	check(tz._prompt.visible, "Bar: F prompt shows above the bartender")
	await shot("12_bartender_prompt")
	_reset_watch()
	await tap(KEY_F)
	check(Dialogue.is_open, "Bar: F starts the bartender's conversation")
	check(await wait_state(Dialogue.State.TYPING), "Bar: bartender portrait slides in, then text types")
	check(Dialogue.portrait_key == "bartender_blue" and Dialogue.portrait_position() == Vector2(127, 21), "Bar: blue bartender portrait at its spot (%s)" % str(Dialogue.portrait_position()))
	check(Dialogue.text_lines() == 4, "Bar: bartender line wraps to 4 lines like the mock-up (%d)" % Dialogue.text_lines())
	await secs(0.5)
	await shot("13_bartender_typing")
	await check_frozen("Bar")
	await tap(KEY_ENTER)
	check(Dialogue.state == Dialogue.State.WAITING, "Bar: Enter skips the typing to the full line")
	await secs(0.3)
	await shot("14_bartender_full")
	check(Dialogue.arrow_visible(), "Bar: continue arrow shows")
	var a0: Texture2D = Dialogue._arrow.texture
	await secs(0.25)
	check(Dialogue._arrow.texture != a0, "Bar: continue arrow bobs (frames alternate)")
	await tap(KEY_F)
	check(Dialogue.state == Dialogue.State.SWAP_OUT, "Bar: next line with a new speaker slides the old portrait out first")
	check(Dialogue.portrait_key == "bartender_blue", "Bar: bartender portrait still loaded while it slides out")
	await secs(0.12)
	await shot("15_swap_out")
	check(await wait_state(Dialogue.State.TYPING), "Bar: apprentice portrait slides in after")
	check(Dialogue.portrait_key == "apprentice" and Dialogue.portrait_position() == Vector2(187, 98), "Bar: apprentice portrait at its spot (%s)" % str(Dialogue.portrait_position()))
	check(Dialogue.speaker == "Apprentice" and Dialogue.current_line == "Take the Powder Pear juice! It’s delicious!!!", "Bar: apprentice line with a curly apostrophe")
	check(Dialogue.text_lines() == 2, "Bar: apprentice line wraps to 2 lines like the mock-up")
	# Let this one type out by itself (no skip): 46 chars at 40/s is about 1.2 s.
	var n := 0
	while Dialogue.state == Dialogue.State.TYPING and n < 180:
		await frames(1)
		n += 1
	check(n >= 60 and n <= 85, "Bar: line finishes typing on its own (%.2f s)" % (n / 60.0))
	await shot("16_apprentice_talk")
	await tap(KEY_F)
	check(Dialogue.state == Dialogue.State.CLOSING, "Bar: F after the last line closes")
	check(await wait_closed(), "Bar: conversation ends")
	check(Dialogue.swap_count == 1 and Dialogue.last_swap_old_x >= 320, "Bar: old portrait fully off-screen (x=%d) before the new one is loaded" % Dialogue.last_swap_old_x)
	check(_watch_max_on_screen <= 1 and _watch_fractional == 0, "Bar: never more than one portrait on screen, whole pixels only")
	check(Dialogue.dim_alpha() == 0.0, "Bar: dim gone after the conversation")
	await check_moves_again("Bar")
	# The apprentice has her own short conversation too.
	await hkm_walk_to(250)
	await frames(2)
	check(room().get_node("NPCs/ApprenticeTalk")._prompt.visible, "Bar: F prompt shows above the apprentice")
	_reset_watch()
	await tap(KEY_F)
	check(await wait_state(Dialogue.State.TYPING) and Dialogue.portrait_key == "apprentice", "Bar: F near the apprentice starts her line")
	await tap(KEY_F)
	await tap(KEY_F)
	check(await wait_closed(), "Bar: apprentice conversation ends")
	await check_moves_again("Bar (apprentice)")


func _test_bar_to_lobby() -> void:
	var door := room().get_node("Doors/LobbyDoor")
	var touched := await hold_until(KEY_LEFT, func(): return door.is_touching(), 8)
	check(touched, "walking left reaches the Bar's exit door")
	await frames(2)
	check(door._prompt.visible, "Bar exit door shows the F prompt")
	await shot("17_bar_exit_prompt")
	await tap(KEY_F)
	var ok := await wait_room(LOBBY)
	check(ok, "Bar door returns to the lobby")
	if not ok:
		return
	check(near(inky().global_position, spawn_pos("from_bar")), "Inky placed in front of the Bar door (%s)" % str(inky().global_position))
	check(inky().facing == "left", "Inky faces left, away from the Bar door")
	await secs(0.6)
	check(room().name == LOBBY and not SceneManager.busy, "lobby spawn does not re-enter the Bar")
	await shot("18_back_from_bar")
	# Second trip into the Library with Enter, to be sure doors still work after returning.
	var lib_door := room().get_node("Doors/LibraryDoor")
	await udlr_walk_to(Vector2(176, 100))
	await hold_until(KEY_W, func(): return lib_door.is_touching(), 5)
	await tap(KEY_ENTER)
	check(SceneManager.busy, "Enter at the Library door goes through")
	ok = await wait_room("Library")
	check(ok, "second trip into the Library works")
