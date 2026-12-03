extends Node
## Scripted playtest of the slice: title -> lobby -> library -> loft -> library -> lobby -> bar -> lobby,
## talk scenes (blips start, stop on skip), the pause menu (Save, Main Menu) and Continue, and the opening
## UI hooks (talk "\n" breaks, portrait-less lines, line_typed, InputHint).
## Moves Inky with real input (Input.action_press / parse_input_event); a few steps first place him next to
## a trigger so the test does not depend on long walks. Prints PASS/FAIL lines and quits with the number
## of failures as the exit code. Run headless:  godot --headless --path . res://tests/playtest.tscn
## It deletes user://save.json before and after, and puts the player's user://settings.cfg back.

var failures := 0
var checks := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.PATH))
	_backup_settings()
	_check_text_fits()
	await _title_new_game()
	await _lobby()
	await _library_and_loft()
	await _bar()
	await _pause_save_continue()
	await _opening_ui()
	await _settings_from_pause()
	await _text_speed_in_talk()
	await _settings_from_title()
	_restore_settings()
	# Leave the title (its music) before quitting, or Godot reports the playing stream as leaked.
	scene().queue_free()
	await secs(0.2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.PATH))
	print("PLAYTEST DONE: %d checks, %d failed" % [checks, failures])
	get_tree().quit(failures)


# --- helpers -------------------------------------------------------------------------------------

func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)


func frames(n := 1) -> void:
	for i in n:
		await get_tree().process_frame


func secs(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func until(cond: Callable, timeout := 5.0) -> bool:
	var t := 0.0
	while not cond.call():
		if t >= timeout:
			return false
		await get_tree().process_frame
		t += get_process_delta_time()
	return true


func tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await frames(2)


func hold(action: String, t: float) -> void:
	Input.action_press(action)
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await secs(t)
	Input.action_release(action)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await frames(2)


## With a real display (not --headless) saves a screenshot to user://playtest_shots/<name>.png.
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://playtest_shots"))
	get_viewport().get_texture().get_image().save_png("user://playtest_shots/%s.png" % name)


func scene() -> Node:
	return get_tree().current_scene


func room_is(id: String) -> bool:
	var s := scene()
	return s != null and s is Room and s.room_id == id and not SceneManager.busy


func feet() -> Vector2:
	return scene().player.feet


func near(a: Vector2, b: Vector2, tol := 0.51) -> bool:
	return a.distance_to(b) <= tol


func wait_room(id: String, timeout := 5.0) -> bool:
	return await until(func(): return room_is(id), timeout)


func layout_spawn(id: String) -> Vector2:
	return scene().spawn_point(id)


# --- talk --------------------------------------------------------------------------------------

## Opens a talk with F, checks the blips while typing, skips with F (blips must stop), closes with F.
func talk_test(label: String, speaker: String, expect_blips: bool) -> void:
	await tap("interact")
	ok(Talk.active, "%s: F opens the talk" % label)
	ok(Talk._lines.size() > 0 and Talk._lines[0]["speaker"] == speaker, "%s: speaker is '%s'" % [label, speaker])
	await until(func(): return Talk._state == Talk.State.TYPING, 2.0)
	await secs(0.35)
	await shot(label + "_typing")
	if expect_blips:
		ok(Talk._blips.size() > 0, "%s: blips playing while typing (%d players)" % [label, Talk._blips.size()])
	else:
		ok(Talk._blips.is_empty(), "%s: no blips" % label)
	ok(Talk._state == Talk.State.TYPING, "%s: still typing after 0.35 s" % label)
	await tap("interact")
	ok(Talk._state == Talk.State.WAITING and Talk._shown == Talk._layout.size(), "%s: F skips to the full line" % label)
	ok(Talk._blips.is_empty(), "%s: blips stop on skip" % label)
	await shot(label + "_full")
	await secs(0.3)
	ok(Talk._blips.is_empty(), "%s: no blip after the line finished" % label)
	var pages := Talk._lines.size()
	for i in pages - 1:  # further pages of a long line: F finishes typing, F goes on
		await tap("interact")
		await until(func(): return Talk._state == Talk.State.TYPING, 2.0)
		await tap("interact")
		ok(Talk._blips.is_empty() and Talk._state == Talk.State.WAITING, "%s: page %d skips and is silent" % [label, i + 2])
		await shot("%s_page%d" % [label, i + 2])
	await tap("interact")
	ok(await until(func(): return not Talk.active, 2.0), "%s: F closes the talk (%d page(s))" % [label, pages])


## Every page the slice can show must wrap inside the box: max 3 rows (row 4 would hit the arrow and
## border) and no glyph past TEXT_WRAP.
func _check_text_fits() -> void:
	var lines := [
		preload("res://scripts/rooms/bar.gd").BARTENDER_LINE,
		preload("res://scripts/rooms/bar.gd").SHROOMY_LINE,
		preload("res://scripts/rooms/library.gd").LIBRARIAN_LINE,
		(preload("res://art/rooms/lobby_v2/lobby_layout.json") as JSON).data["locked_stairs"]["message"],
	]
	var adv := int(Talk.FONT.data["lineAdvance"])
	var pages: Array = Talk._paginate(lines.map(func(t): return {"speaker": "", "text": t}))
	ok(pages.size() == lines.size() + 1, "long lines are split into pages (%d lines -> %d pages)" % [lines.size(), pages.size()])
	for page in pages:
		var text: String = page["text"]
		var lay: Array = Talk._layout_text(Talk._smart_quotes(text))
		var right := 0
		var rows := 0
		for ch in lay:
			if ch[0] == "\n":
				continue
			right = maxi(right, int(ch[1]) + int(Talk._glyph(ch[0])[2]) - 1)
			rows = maxi(rows, int(ch[2]) / adv + 1)
		ok(right <= Talk.TEXT_WRAP and rows <= 3,
				"text fits the box (%d rows, right edge %d/%d): %s" % [rows, right, Talk.TEXT_WRAP, text.left(30)])


# --- steps -------------------------------------------------------------------------------------

func _title_new_game() -> void:
	get_tree().change_scene_to_file("res://scenes/title_screen.tscn")
	await frames(5)
	ok(scene() != null and scene().name == "TitleScreen", "title screen loads")
	await secs(0.5)
	await shot("title")
	PauseMenu.open()
	ok(PauseMenu.state == PauseMenu.State.CLOSED, "pause cannot open on the title screen")
	await tap("menu_accept")  # New Game is selected first
	ok(await until(func(): return scene() != null and scene().scene_file_path == Story.FILM, 4.0),
			"New Game -> the opening film")
	ok(Story.flags.is_empty(), "New Game clears the story flags")
	await until(func(): return not SceneManager.busy, 3.0)
	# The rest of this playtest is the free-roam slice: an old save's story state (the opening is over),
	# with the starter already chosen so the Librarian has a one-line talk. tests/first15_flow.tscn
	# plays the real first mission from New Game to the end card.
	Story.load_data(null)
	Story.set_flag("starter_item", "nib")
	Story.set_flag("region1_door_open")
	SceneManager.goto("lobby", "start")
	ok(await wait_room("lobby", 4.0), "free roam: the lobby loads at 'start'")
	ok(near(feet(), layout_spawn("start")), "lobby spawn 'start' %s" % feet())
	ok(scene().mode == "udlr", "lobby mode is udlr")
	await shot("lobby_start")


func _lobby() -> void:
	var lobby := scene()
	# Walk up from the start: the sofa (y 190-199) must stop him with his feet box just below it.
	await hold("move_up", 0.6)
	ok(feet().y >= 202.9 and feet().y < 215.0, "lobby: walking up stops at the sofa (feet y %.1f)" % feet().y)
	# The roped-off stairs message.
	lobby.player.place(Vector2(172, 110))
	await hold("move_up", 0.4)
	ok(Talk.active and Talk._lines[0]["speaker"] == "", "lobby: stairs message shows")
	await tap("interact")
	await tap("interact")
	ok(await until(func(): return not Talk.active, 2.0), "lobby: stairs message closes")
	# Pause opens in a room.
	await tap("pause")
	ok(PauseMenu.state == PauseMenu.State.OPEN and get_tree().paused, "pause opens in the lobby")
	await secs(0.4)
	await shot("pause")
	await tap("pause")
	ok(await until(func(): return PauseMenu.state == PauseMenu.State.CLOSED and not get_tree().paused, 2.0),
			"pause closes again")
	# Library door: walk up into it.
	lobby.player.place(Vector2(60, 100))
	await hold("move_up", 0.5)
	ok(await wait_room("library", 4.0), "lobby: library door -> library")


func _library_and_loft() -> void:
	ok(near(feet(), layout_spawn("from_lobby")), "library spawn 'from_lobby' %s" % feet())
	ok(scene().mode == "hkm", "library mode is hkm")
	await shot("library_arrive")
	# Walk and jump.
	var x0 := feet().x
	await hold("move_right", 0.5)
	ok(feet().x > x0 + 20.0, "library: walks right (%.1f -> %.1f)" % [x0, feet().x])
	Input.action_press("jump")
	var e := InputEventAction.new()
	e.action = "jump"
	e.pressed = true
	Input.parse_input_event(e)
	var top := feet().y
	for i in 40:
		await get_tree().physics_frame
		top = minf(top, feet().y)
	Input.action_release("jump")
	ok(scene().layout["floor_y"] - top > 60.0, "library: held jump rises %.1f px (JSON: ~80)" % (scene().layout["floor_y"] - top))
	ok(await until(func(): return scene().inky._on_floor, 2.0), "library: lands again")
	# Librarian talk.
	scene().inky.place(Vector2(300, 199))
	await talk_test("librarian", "librarian", true)
	# Door back to the lobby with Up.
	scene().inky.place(Vector2(30, 199))
	await tap("move_up")
	ok(await wait_room("lobby", 4.0), "library: Up at the door -> lobby")
	ok(near(feet(), layout_spawn("from_library")), "lobby spawn 'from_library' %s" % feet())
	ok(not scene().feet_in(scene().layout["doors"]["to_library"]["rect"]), "lobby: arrival spot is outside the door rect")
	# Back in, then the ladder.
	await hold("move_up", 0.5)
	ok(await wait_room("library", 4.0), "lobby: library door again")
	scene().inky.place(Vector2(146, 199))
	await tap("move_up")
	ok(scene().inky.climbing, "library: Up at the ladder starts the climb")
	await secs(0.3)
	await shot("library_climb")
	PauseMenu.open()
	ok(PauseMenu.state == PauseMenu.State.CLOSED, "pause is blocked during the climb")
	if PauseMenu.state != PauseMenu.State.CLOSED:
		PauseMenu.close()
		await until(func(): return PauseMenu.state == PauseMenu.State.CLOSED, 2.0)
	ok(await wait_room("loft", 12.0), "library: ladder -> loft")
	ok(near(feet(), layout_spawn("from_library")), "loft spawn 'from_library' %s" % feet())
	await shot("loft_arrive")
	# Bed rest.
	scene().inky.place(Vector2(50, 129))
	await tap("interact")
	ok(SceneManager.busy, "loft: F at the bed starts the rest fade")
	ok(await until(func(): return not SceneManager.busy, 3.0), "loft: rest fade ends")
	# Hatch down.
	scene().inky.place(Vector2(149, 129))
	await tap("move_down")
	ok(await wait_room("library", 4.0), "loft: Down at the hatch -> library")
	ok(near(feet(), layout_spawn("from_loft")), "library spawn 'from_loft' %s" % feet())
	scene().inky.place(Vector2(30, 199))
	await tap("interact")
	ok(await wait_room("lobby", 4.0), "library: F at the door -> lobby")


func _bar() -> void:
	scene().player.place(Vector2(249, 100))
	await hold("move_up", 0.6)
	ok(await wait_room("bar", 4.0), "lobby: bar door -> bar")
	ok(near(feet(), layout_spawn("from_lobby")), "bar spawn 'from_lobby' %s" % feet())
	ok(feet().y == scene().layout["floor_y"], "bar: Inky on the floor line (%.2f)" % feet().y)
	await shot("bar_arrive")
	scene().inky.place(Vector2(100, 147))
	await talk_test("bartender", "bartender", true)
	scene().inky.place(Vector2(50, 147))
	await talk_test("shroomy", "shroomy", true)
	# F away from both: nothing.
	scene().inky.place(Vector2(200, 147))
	await tap("interact")
	ok(not Talk.active, "bar: F away from the NPCs does nothing")
	# Walk off the right edge.
	scene().inky.place(Vector2(270, 147))
	await hold("move_right", 0.5)
	ok(await wait_room("lobby", 4.0), "bar: right edge -> lobby")
	ok(near(feet(), layout_spawn("from_bar")), "lobby spawn 'from_bar' %s" % feet())
	ok(not scene().feet_in(scene().layout["doors"]["to_bar"]["rect"]), "lobby: arrival spot is outside the bar door rect")


func _pause_save_continue() -> void:
	# Into the bar, save there, quit to the title, Continue.
	scene().player.place(Vector2(249, 100))
	await hold("move_up", 0.6)
	await wait_room("bar", 4.0)
	scene().inky.place(Vector2(200, 147))
	await frames(2)
	var saved_at := feet()
	await tap("pause")
	ok(PauseMenu.state == PauseMenu.State.OPEN, "pause opens in the bar")
	ok(PauseMenu.selected == PauseMenu.RESUME, "Resume is selected first")
	await tap("move_down")
	ok(PauseMenu.selected == PauseMenu.SAVE, "Down selects Save")
	await tap("menu_accept")
	await secs(0.2)
	ok(PauseMenu._save_ok and SaveGame.has_save(), "Save writes user://save.json")
	await shot("pause_saved")
	var data = JSON.parse_string(FileAccess.get_file_as_string(SaveGame.PATH))
	ok(data is Dictionary and data["room"] == "bar" and data["mode"] == "hkm", "save has room 'bar' and mode 'hkm'")
	await secs(1.3)  # let the Saved feedback finish
	await tap("move_down")
	ok(PauseMenu.selected == PauseMenu.MAIN_MENU, "Down again selects Main Menu")
	await tap("menu_accept")
	ok(await until(func(): return scene() != null and scene().name == "TitleScreen", 2.0), "Main Menu -> title")
	ok(not get_tree().paused and PauseMenu.state == PauseMenu.State.CLOSED, "game unpaused after Main Menu")
	await frames(3)
	await tap("move_down")  # Continue
	ok(scene().selected == 1, "title: Down selects Continue")
	await tap("menu_accept")
	ok(await wait_room("bar", 4.0), "Continue -> bar")
	ok(near(feet(), saved_at), "Continue restores the position %s (saved %s)" % [feet(), saved_at])


# --- settings ----------------------------------------------------------------------------------

var _settings_backup = null  # PackedByteArray of the player's settings.cfg, or null


func _backup_settings() -> void:
	if FileAccess.file_exists(Settings.PATH):
		_settings_backup = FileAccess.get_file_as_bytes(Settings.PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	Settings.load_settings()  # defaults


func _restore_settings() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	if _settings_backup != null:
		var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		f.store_buffer(_settings_backup)
		f.close()
	Settings.load_settings()


func key(code: Key, pressed := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	await frames(2)


func bus_db(name: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(name))


func goto_item(target: int) -> void:
	while SettingsMenu.item != target:
		await tap("move_down" if SettingsMenu.item < target else "move_up")


func _settings_from_pause() -> void:
	await tap("pause")
	await tap("move_down")
	await tap("move_right")
	ok(PauseMenu.selected == PauseMenu.SETTINGS, "pause: Down, Right selects Settings")
	await tap("menu_accept")
	ok(await until(func(): return SettingsMenu.is_open, 1.0), "pause: Settings opens the Settings screen")
	ok(SettingsMenu.opened_from == "pause" and get_tree().paused, "settings from pause: the game stays paused")
	ok(not PauseMenu._art.visible and not PauseMenu._veil.visible, "settings from pause: the pause plaques hide")
	await secs(0.3)
	await shot("settings_from_pause")
	await tap("move_left")  # Master 100 -> 90 while paused: the screen must run during the pause
	ok(is_equal_approx(Settings.get_value("audio", "master"), 0.9), "settings from pause: Left lowers Master to 90 %")
	await tap("move_right")
	await tap("menu_back")
	ok(await until(func(): return not SettingsMenu.is_open, 1.0), "settings from pause: Back closes it")
	ok(PauseMenu.state == PauseMenu.State.OPEN and PauseMenu._art.visible and get_tree().paused,
			"settings from pause: Back returns to the pause menu, still paused")
	ok(PauseMenu.selected == PauseMenu.SETTINGS, "settings from pause: Settings is still selected")
	await tap("move_down")  # the pause menu has the input again
	ok(PauseMenu.selected == PauseMenu.MAIN_MENU, "pause menu answers keys again after Settings")
	await tap("pause")
	ok(await until(func(): return PauseMenu.state == PauseMenu.State.CLOSED and not get_tree().paused, 2.0),
			"pause closes after Settings")


func _text_speed_in_talk() -> void:
	Settings.set_value("text", "speed", "instant")
	scene().inky.place(Vector2(100, 147))
	await tap("interact")
	await until(func(): return Talk._state != Talk.State.SLIDE_IN, 2.0)
	await frames(2)
	ok(Talk._state == Talk.State.WAITING and Talk._shown == Talk._layout.size(), "text speed Instant: the whole line shows at once")
	ok(Talk._blips.is_empty(), "text speed Instant: no blip left playing")
	while Talk.active:
		await tap("interact")
		await frames(2)
	Settings.set_value("text", "speed", "slow")
	await tap("interact")
	await until(func(): return Talk._state == Talk.State.TYPING, 2.0)
	await secs(0.5)
	var slow := Talk._shown
	ok(slow > 3 and slow <= 14, "text speed Slow: about 20 letters/s (%d letters after 0.5 s)" % slow)
	await tap("interact")
	while Talk.active:
		await tap("interact")
		await frames(2)
	Settings.set_value("text", "speed", "normal")


func _settings_from_title() -> void:
	get_tree().change_scene_to_file("res://scenes/title_screen.tscn")
	await frames(5)
	var title := scene()
	await tap("move_down")
	await tap("move_down")
	ok(title.selected == 2, "title: Down twice selects Settings")
	await tap("menu_accept")
	ok(await until(func(): return SettingsMenu.is_open, 2.0), "title: Settings opens the Settings screen")
	ok(SettingsMenu.opened_from == "title" and SettingsMenu.page == SettingsMenu.Page.AUDIO, "settings: opens on Audio")
	await secs(0.4)
	await shot("settings_audio")

	# Audio: sliders drive the buses.
	for i in 3:
		await tap("move_left")
	ok(is_equal_approx(Settings.get_value("audio", "master"), 0.7), "audio: Left x3 sets Master to 70 %")
	ok(absf(bus_db("Master") - linear_to_db(0.7)) < 0.01, "audio: Master bus at %.2f dB" % bus_db("Master"))
	await tap("move_down")
	for i in 11:
		await tap("move_left")
	ok(Settings.get_value("audio", "music") == 0.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),
			"audio: Music at 0 % mutes the Music bus")
	for i in 5:
		await tap("move_right")
	ok(is_equal_approx(Settings.get_value("audio", "music"), 0.5) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),
			"audio: Music back to 50%% (bus %.2f dB)" % bus_db("Music"))
	await tap("move_down")
	await tap("move_left")
	await tap("move_down")
	await tap("move_left")
	await tap("move_left")
	ok(is_equal_approx(Settings.get_value("audio", "sfx"), 0.9) and is_equal_approx(Settings.get_value("audio", "voice"), 0.8),
			"audio: Sound effects 90 %, Voice blips 80 %")
	ok(title._select_sfx.bus == &"SFX" and title._music.bus == &"Music" and PauseMenu._select_sfx.bus == &"SFX",
			"audio: menu select -> SFX bus, menu music -> Music bus")
	await shot("settings_audio_changed")

	# Display page.
	await goto_item(0)
	await tap("move_right")
	ok(SettingsMenu.page == SettingsMenu.Page.DISPLAY, "tabs: Right on the tab row opens Display")
	await secs(0.2)
	await shot("settings_display")
	await tap("move_down")
	await tap("menu_accept")
	ok(Settings.get_value("display", "fullscreen") == true, "display: Confirm turns Fullscreen on")
	await secs(0.3)
	await shot("settings_display_fullscreen")
	await tap("menu_accept")
	ok(Settings.get_value("display", "fullscreen") == false, "display: Confirm turns Fullscreen off")
	await tap("move_down")
	var max_s := Settings.max_scale()
	await secs(0.2)
	await shot("settings_display_window_size")
	await tap("move_left")
	ok(Settings.get_value("display", "scale") == mini(1, max_s) or max_s < 2, "display: Left sets the window to 1x (max %dx)" % max_s)
	if DisplayServer.get_name() != "headless":
		await frames(3)
		ok(DisplayServer.window_get_size() == Vector2i(640, 480), "display: the window is 640x480 at 1x (%s)" % DisplayServer.window_get_size())
	await tap("move_right")
	ok(Settings.get_value("display", "scale") == mini(2, max_s), "display: Right sets 2x again")
	await tap("move_down")
	await tap("menu_accept")
	ok(Settings.get_value("display", "vsync") == false, "display: Confirm turns VSync off")
	await tap("menu_accept")
	ok(Settings.get_value("display", "vsync") == true, "display: and on again")

	# Text page.
	await goto_item(0)
	await tap("move_right")
	ok(SettingsMenu.page == SettingsMenu.Page.TEXT, "tabs: Right again opens Text")
	await tap("move_down")
	await tap("move_right")
	ok(Settings.get_value("text", "speed") == "fast", "text: Right sets the speed to Fast")
	ok(Settings.text_chars_per_second() == 80.0, "text: Fast is 80 letters/s for the talk box")
	await secs(0.6)
	await shot("settings_text")

	# Controls page: rebinding.
	await goto_item(0)
	await tap("move_right")
	ok(SettingsMenu.page == SettingsMenu.Page.CONTROLS, "tabs: Right again opens Controls")
	await secs(0.2)
	await shot("settings_controls")
	await goto_item(5)  # Jump
	ok(Settings.REBINDABLE[SettingsMenu.item - 1][0] == "jump" and SettingsMenu.col == 0, "controls: Jump's first key is selected")
	await tap("menu_accept")
	ok(SettingsMenu.listening, "controls: Confirm waits for a key")
	await secs(0.3)
	await shot("settings_controls_listening")
	await key(KEY_K)
	ok(not SettingsMenu.listening and Settings.keys_of("jump")[0] == KEY_K, "controls: K is now Jump's first key")
	ok(not KEY_SPACE in Settings.keys_of("jump") and KEY_Z in Settings.keys_of("jump"), "controls: Space was replaced, Z kept")
	var probe := InputEventKey.new()
	probe.physical_keycode = KEY_K
	probe.pressed = true
	ok(probe.is_action("jump"), "controls: pressing K triggers the jump action")
	ok(KEY_SPACE in Settings.keys_of("menu_accept"), "controls: Confirm keeps Space (Jump and Confirm may share)")
	await secs(0.2)
	await shot("settings_controls_rebound")
	await key(KEY_K, false)
	# Talk's first key -> K: Jump and Talk are both room actions, so Jump takes Talk's old key (F).
	await goto_item(6)
	await tap("menu_accept")
	await key(KEY_K)
	ok(Settings.keys_of("interact")[0] == KEY_K and Settings.keys_of("jump")[0] == KEY_F,
			"controls: binding K to Talk swaps Talk's F onto Jump (%s / %s)" % [Settings.keys_of("interact"), Settings.keys_of("jump")])
	await key(KEY_K, false)
	# Esc cancels.
	var before := Settings.keys_of("interact")
	await tap("menu_accept")
	await key(KEY_ESCAPE)
	ok(not SettingsMenu.listening and Settings.keys_of("interact") == before and SettingsMenu.is_open,
			"controls: Esc cancels and keeps the key (and the screen open)")
	await key(KEY_ESCAPE, false)
	# Second slot.
	await tap("move_right")
	ok(SettingsMenu.col == 1, "controls: Right moves to the second key slot")
	await tap("menu_accept")
	await key(KEY_G)
	ok(Settings.keys_of("interact").size() == 2 and Settings.keys_of("interact")[1] == KEY_G, "controls: G is Talk's second key")
	await key(KEY_G, false)

	# Persistence: the file has everything, and loading it (as at boot) applies it.
	var cfg := ConfigFile.new()
	ok(cfg.load(Settings.PATH) == OK, "settings.cfg written")
	ok(is_equal_approx(cfg.get_value("audio", "master"), 0.7) and cfg.get_value("text", "speed") == "fast"
			and cfg.get_value("keys", "interact") == [KEY_K, KEY_G], "settings.cfg holds the volumes, speed and keys")
	Settings.values["audio"]["master"] = 1.0
	Settings.values["text"]["speed"] = "slow"
	Settings.reset_keys()  # also rewrites the file; put the saved one back first
	cfg.save(Settings.PATH)
	Settings.load_settings()
	ok(is_equal_approx(Settings.get_value("audio", "master"), 0.7) and absf(bus_db("Master") - linear_to_db(0.7)) < 0.01,
			"boot load: Master 70 % applied to the bus")
	ok(Settings.get_value("text", "speed") == "fast" and Settings.keys_of("interact") == [KEY_K, KEY_G],
			"boot load: text speed and keys applied")
	var bad := ConfigFile.new()
	bad.set_value("audio", "master", "loud")
	bad.set_value("text", "speed", "warp")
	bad.set_value("keys", "jump", ["x"])
	bad.save(Settings.PATH)
	Settings.load_settings()
	ok(Settings.get_value("audio", "master") == 1.0 and Settings.get_value("text", "speed") == "normal"
			and Settings.keys_of("jump") == Settings.default_keys["jump"], "a broken settings.cfg falls back to defaults")
	cfg.save(Settings.PATH)
	Settings.load_settings()

	# Reset keys.
	await goto_item(SettingsMenu.button_item())
	await tap("move_left")
	ok(SettingsMenu.col == 0, "controls: Reset keys is left of Back")
	await tap("menu_accept")
	await secs(0.15)
	var all_default := true
	for a in Settings.REBINDABLE:
		all_default = all_default and Settings.keys_of(a[0]) == Settings.default_keys[a[0]]
	ok(all_default, "controls: Reset keys restores every default key")
	await shot("settings_controls_reset")

	# Back to the title.
	await tap("move_right")
	await tap("menu_accept")
	ok(await until(func(): return not SettingsMenu.is_open, 1.0), "settings: Back closes it")
	ok(scene() == title and title.selected == 2, "settings: back on the title with Settings selected")
	await tap("move_up")
	ok(title.selected == 1, "title answers keys again after Settings")
	# Reopen and leave with Esc / P (the pause action).
	await tap("move_down")
	await tap("menu_accept")
	await until(func(): return SettingsMenu.is_open, 2.0)
	await tap("pause")
	ok(await until(func(): return not SettingsMenu.is_open, 1.0), "settings: Esc / P also goes back")
	# Mouse: click the Display tab, then Back.
	await tap("menu_accept")
	await until(func(): return SettingsMenu.is_open, 2.0)
	await click_ui(Vector2(SettingsMenu._tab_rect(1).get_center()))
	ok(SettingsMenu.page == SettingsMenu.Page.DISPLAY, "mouse: clicking the Display tab opens it")
	await click_ui(Vector2(SettingsMenu._button_rect("back").get_center()))
	ok(await until(func(): return not SettingsMenu.is_open, 1.0), "mouse: clicking Back closes it")


## Clicks at a point of the 320x240 UI (the Settings art is shown at 2x).
func click_ui(p: Vector2) -> void:
	var at := get_viewport().get_screen_transform() * (p * 2.0 + Vector2(1, 1))
	var m := InputEventMouseMotion.new()
	m.position = at
	Input.parse_input_event(m)
	await frames(2)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = at
		Input.parse_input_event(b)
		await frames(2)
	await frames(4)


# --- opening UI hooks (talk "\n", portrait-less lines, line_typed, InputHint) --------------------

func _rows_of(text: String) -> int:
	var lay: Array = Talk._layout_text(Talk._smart_quotes(text))
	return 0 if lay.is_empty() else int(lay[lay.size() - 1][2]) / int(Talk.FONT.data["lineAdvance"]) + 1


func _opening_ui() -> void:
	# "\n" breaks: B01/B02/B27 from the opening script keep their rows as written.
	ok(_rows_of("Hm. No...\nno, that's more of a goose.") == 2, "talk: \\n forces a row break (B01: 2 rows)")
	ok(_rows_of("Okay. Smaller this time.\nWhere's the pen... oh.\nIt's in my antlers again.") == 3,
			"talk: B02 lays out as its 3 written rows")
	var lay: Array = Talk._layout_text("one\ntwo")
	ok(lay.size() == 7 and lay[3][0] == "\n" and lay[4][1] == 0 and lay[4][2] == Talk.FONT.data["lineAdvance"],
			"talk: the row after \\n starts at x 0 on the next row")
	ok(_rows_of("one\r\ntwo") == 2, "talk: \\r\\n counts as one break")
	ok(_rows_of("Oh hello little Inky, here for a story?") == 2, "talk: long rows still auto-wrap")
	# Paging keeps "\n": a 5-row text pages at its forced breaks, every page fits, indices map back.
	var five := "Row one here.\nRow two here\nRow three here\nRow four here\nRow five here"
	var pages: Array = Talk._paginate([{"speaker": "", "text": "Hi."}, {"speaker": "", "text": five}])
	var fits := pages.size() == 3
	for pg in pages:
		fits = fits and _rows_of(pg["text"]) <= Talk.MAX_ROWS and not str(pg["text"]).begins_with("\n") \
				and not str(pg["text"]).ends_with("\n")
	ok(fits, "talk: paging splits at \\n breaks, no page starts/ends on a break (%d pages)" % pages.size())
	ok(pages.size() == 3 and pages[1]["_src"] == 1 and not pages[1]["_last"] and pages[2]["_last"] and pages[0]["_last"],
			"talk: pages remember their source line")
	# Portrait-less line with blips, then line_typed on skip and on natural finish.
	var typed := []
	var on_typed := func(i: int, skipped: bool): typed.append([i, skipped])
	Talk.line_typed.connect(on_typed)
	Talk.start([
		{"speaker": "librarian", "portrait": false, "text": "Hm. No...\nno, that's more of a goose."},
		{"speaker": "librarian", "text": "Hi."},
	])
	await frames(2)
	ok(Talk._state == Talk.State.TYPING and Talk._speaker == "" and Talk._voice == "librarian" and not Talk._tail,
			"talk: portrait: false types at once, no portrait, no tail, librarian voice")
	var most := 0
	var t := 0.0
	while t < 0.35:
		await frames(1)
		t += get_process_delta_time()
		most = maxi(most, Talk._blips.size())
	ok(most > 0 or Talk._streams["librarian"].is_empty(),
			"talk: blips play on a portrait-less line (up to %d players)" % most)
	await tap("interact")
	ok(typed == [[0, true]], "talk: line_typed(0, skipped) fires on skip: %s" % [typed])
	ok(Talk._blips.is_empty(), "talk: portrait-less blips stop on skip")
	await tap("interact")
	await frames(2)
	ok(Talk._state == Talk.State.SLIDE_IN and Talk._speaker == "librarian" and Talk._tail,
			"talk: the next line with a portrait slides it in, tail on")
	await until(func(): return Talk._state == Talk.State.WAITING, 2.0)
	ok(typed == [[0, true], [1, false]], "talk: line_typed(1, not skipped) when typing ends: %s" % [typed])
	await tap("interact")
	ok(await until(func(): return not Talk.active, 2.0), "talk: closes after the last line")
	# A paged line fires line_typed once, with the caller's index.
	typed.clear()
	Talk.start([{"speaker": "", "text": five}])
	for i in 3:
		await until(func(): return Talk._state in [Talk.State.TYPING, Talk.State.WAITING], 2.0)
		await tap("interact")
		if Talk._state == Talk.State.WAITING:
			await tap("interact")
	await until(func(): return not Talk.active, 2.0)
	ok(typed == [[0, true]], "talk: a paged line fires line_typed once with its own index: %s" % [typed])
	Talk.line_typed.disconnect(on_typed)
	# InputHint: under a 3x parent it still draws at 2x; appears after the delay, hides on input.
	var holder := Node2D.new()
	holder.scale = Vector2(3, 3)
	add_child(holder)
	var hint := InputHint.new()
	hint.actions = [&"move_left", &"move_right"]
	hint.delay = 0.5
	holder.add_child(hint)
	await frames(2)
	ok(hint._resolved_icon() == InputHint.Icon.LEFT_RIGHT, "hint: AUTO icon for left/right is the left/right keys")
	ok(is_equal_approx(hint.get_global_transform_with_canvas().get_scale().x, 2.0), "hint: draws at 2x under a 3x parent")
	ok(not hint.visible, "hint: hidden before the delay")
	await secs(0.7)
	ok(hint.visible, "hint: shows after the delay without input")
	Input.action_press(&"move_right")
	await frames(2)
	Input.action_release(&"move_right")
	ok(not hint.visible and hint.used, "hint: hides on the action")
	await secs(0.8)
	ok(not hint.visible, "hint: once = true, it does not come back")
	hint.once = false
	hint.arm()
	await secs(0.7)
	ok(hint.visible, "hint: arm() restarts the countdown")
	hint.armed = false
	await frames(1)
	ok(not hint.visible, "hint: armed = false hides it")
	var all_icons := true
	for ic in InputHint.ICONS:
		all_icons = all_icons and InputHint.ICONS[ic] is Texture2D
	ok(all_icons, "hint: all %d icons load" % InputHint.ICONS.size())
	holder.queue_free()
