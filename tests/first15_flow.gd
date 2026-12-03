extends "res://tests/playtest_runner.gd"
## Scripted playthrough of the first mission, from New Game to the end card and back to the title:
## film (skipped) -> Moon Roof (page, skylight) -> loft (lands on the bed) -> library (gates, desk talk)
## -> lobby -> bar -> desk (starter choice) -> the region-1 door -> forest F1, F2 -> ruin R1 -> R2
## (readables, reading lamp save) -> R3 (Penance, the book, BOOK RECOVERED) -> home to the desk ->
## end card -> title -> Continue. Real input where it matters (talk keys, the prompt, attacks, doors);
## long walks are shortened by placing Inky near the trigger first.
## Prints PASS/FAIL and quits with the number of failures. With a display it saves screenshots to
## user://playtest_shots/flow_*.png.
## Run headless:  godot --headless --path . res://tests/first15_flow.tscn


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.PATH))
	_backup_settings()
	_check_dialogue()
	await _film_and_roof()
	await _loft_and_library_gates()
	await _lobby_and_bar()
	await _starter_and_door()
	await _forest_and_ruin()
	await _boss_and_home()
	await _end_and_continue()
	_restore_settings()
	scene().queue_free()
	await secs(0.2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.PATH))
	print("FIRST15 FLOW DONE: %d checks, %d failed" % [checks, failures])
	get_tree().quit(failures)


# --- helpers -------------------------------------------------------------------------------------

## Reads a talk to its end with F (skip typing, next), answering any prompt with option `answer`.
## Returns the speakers and ids seen, e.g. ["librarian:D1", "inky:D3"].
func read_talk(answer := 0, timeout := 60.0, stop_at_prompt := false) -> Array:
	var seen := []
	var t := 0.0
	var last := ""
	while Talk.active and t < timeout:
		if Talk._state == Talk.State.TYPING or Talk._state == Talk.State.WAITING:
			if Talk._line < Talk._lines.size():
				var tag := "%s:%s" % [Talk._lines[Talk._line].get("speaker", ""), Talk._lines[Talk._line].get("id", "")]
				if tag != last:
					last = tag
					seen.append(tag)
			if Talk._state == Talk.State.WAITING and not Talk._options.is_empty():
				if stop_at_prompt:
					return seen
				for i in answer:
					await tap("move_down")
				await tap("interact")
			else:
				await tap("interact")
		await frames(2)
		t += 4.0 / 60.0
	return seen


## Waits for a talk to open (rooms start some on their own), then reads it.
func expect_talk(what: String, first_id: String, answer := 0, wait := 4.0) -> Array:
	var opened := await until(func(): return Talk.active, wait)
	var seen := await read_talk(answer)
	# A talk with events, or one that is followed at once by another, goes on after a closed box.
	for i in 8:
		await until(func(): return Talk.active or not Story.event_running, 4.0)
		await frames(4)
		if not Talk.active and not Story.event_running:
			break
		seen.append_array(await read_talk(answer))
	ok(opened and not seen.is_empty() and str(seen[0]).ends_with(":" + first_id),
			"%s (talk starts with %s; saw %s)" % [what, first_id, str(seen).left(70)])
	await until(func(): return not Talk.active and not Story.event_running, 3.0)
	return seen


func place(x: float) -> void:
	scene().inky.place(Vector2(x, scene().inky.floor_y))
	await frames(3)


func free_to_move() -> bool:
	return scene() is Room and not scene().input_blocked()


## Every talk in the dialogue file must page into the box (3 rows, 172 px), and every objective and
## bark must fit its row.
func _check_dialogue() -> void:
	var talks: Dictionary = Story._data.get("talks", {})
	ok(talks.size() >= 30, "dialogue file loaded (%d talks, version %s)" % [talks.size(), Story._data.get("meta", {}).get("version", "?")])
	var bad := []
	var adv := int(Talk.FONT.data["lineAdvance"])
	for id in talks:
		for page in Talk._paginate(talks[id]):
			var rows := 0
			var right := 0
			for ch in Talk._layout_text(Talk._smart_quotes(page["text"])):
				if ch[0] == "\n":
					continue
				right = maxi(right, int(ch[1]) + int(Talk._glyph(ch[0])[2]) - 1)
				rows = maxi(rows, int(ch[2]) / adv + 1)
				if not Talk.FONT.data["glyphs"].has(ch[0]) and ch[0] != " ":
					bad.append("%s: no glyph '%s'" % [id, ch[0]])
			if rows > 3 or right > Talk.TEXT_WRAP:
				bad.append("%s: %d rows, right %d" % [id, rows, right])
	ok(bad.is_empty(), "every talk pages into the box and has its glyphs %s" % str(bad).left(200))
	bad = []
	var glyphs: Dictionary = Talk.FONT.data["glyphs"]
	for e in Objective._entries:
		if PixelText.width(str(e["text"])) > 300:
			bad.append(e["text"])
	for id in Story._data.get("barks", {}):
		for c in PixelText.smart(str(Story.bark(id)["text"])):
			if not glyphs.has(c) and c != " ":
				bad.append("%s: no glyph '%s'" % [id, c])
	ok(bad.is_empty(), "objectives fit one row and barks have their glyphs %s" % str(bad).left(200))
	bad = []
	for id in ["desk_first", "desk_before_lobby", "bartender_first", "starter_intro", "starter_confirm",
			"starter_chosen_nib", "starter_chosen_hardcover", "forest_enter", "ruin_enter", "read_forest_board",
			"read_forest_shard", "read_ruin_notice", "read_ruin_note", "read_ruin_scrapes", "boss_book_freed",
			"mission_return_desk", "lamp_save", "lamp_save_confirm", "roof_with_page", "roof_skip_task"]:
		if not Story.has_dialogue(id):
			bad.append(id)
	ok(bad.is_empty(), "every talk the flow uses exists %s" % str(bad))


# --- steps -------------------------------------------------------------------------------------

func _film_and_roof() -> void:
	get_tree().change_scene_to_file("res://scenes/title_screen.tscn")
	await frames(5)
	await secs(0.4)
	await tap("menu_accept")
	ok(await until(func(): return scene() != null and scene().scene_file_path == Story.FILM and not SceneManager.busy, 5.0),
			"New Game -> the opening film")
	PauseMenu.open()
	ok(PauseMenu.state == PauseMenu.State.CLOSED, "pause cannot open during the film")
	await secs(0.5)
	await shot("flow_film")
	await hold("interact", 1.3)
	ok(await wait_room("moon_roof", 5.0), "film: holding F skips to the Moon Roof")
	ok(Story.has_flag("film_seen") and Story.has_flag("film_skipped"), "film flags set (seen, skipped)")
	ok(Objective.current() == "Catch the blown page.", "objective: %s" % Objective.current())
	await expect_talk("roof: the skipped film's task line plays", "F2box")
	await secs(0.8)
	await shot("flow_roof")
	ok(not SaveGame.save_current(), "the roof cannot be saved")
	var roof := scene()
	roof.inky.place(Vector2(34, 146))
	await frames(3)
	await tap("move_down")
	await frames(10)
	ok(room_is("moon_roof"), "roof: the skylight is shut before the page")
	roof.inky.place(Vector2(100, 146))
	await frames(3)
	await tap("interact")
	await expect_talk("roof: the Librarian points the way before the page", "P0")
	# Up on the ledge by the lantern (a real jump from under it), then F takes the page.
	roof.inky.place(Vector2(258, 146))
	await frames(3)
	await hold("jump", 0.5)
	ok(await until(func(): return roof.inky.feet.y == 112.0, 2.0), "roof: a held jump lands on the page ledge %s" % roof.inky.feet)
	if Talk.active or await until(func(): return Talk.active, 0.6):
		await read_talk()  # the Librarian's line about the ledge
	await until(free_to_move, 2.0)
	await tap("interact")
	ok(await until(func(): return Story.has_flag("page_fetched"), 3.0), "roof: F by the page picks it up")
	await until(free_to_move, 2.0)
	roof.inky.place(Vector2(100, 146))
	await frames(3)
	await tap("interact")
	await expect_talk("roof: with the page, the Librarian sends Inky down", "T1")
	ok(await until(func(): return roof.skylight_open, 4.0), "roof: the Librarian opens the skylight")
	if await until(func(): return Talk.active, 2.0):
		await read_talk()
	await until(free_to_move, 3.0)
	await shot("flow_roof_skylight")
	roof.inky.place(Vector2(34, 146))
	await frames(3)
	await tap("move_down")
	ok(await wait_room("loft", 5.0), "roof: Down at the skylight -> loft")
	ok(Story.has_flag("roof_done"), "roof_done set")


func _loft_and_library_gates() -> void:
	ok(scene().arrived_at == "from_roof", "loft: arrived by 'from_roof'")
	ok(await until(func(): return near(feet(), Vector2(57, 117), 0.6), 3.0), "loft: Inky lands on the bed %s" % feet())
	await shot("flow_loft_bed")
	await hold("move_right", 0.8)
	ok(await until(func(): return feet().y == 129.0, 2.0), "loft: off the bed he stands on the floor %s" % feet())
	ok(Objective.current() == "Bring the page to the desk.", "objective: %s" % Objective.current())
	await place(149)
	await tap("move_down")
	ok(await wait_room("library", 5.0), "loft: hatch -> library")
	ok(near(feet(), Vector2(162, 199)), "library: from_loft arrival at x 162 %s" % feet())
	ok(not scene().feet_in(scene().layout["ladder"]["bottom_zone"]), "library: the arrival spot is outside the ladder zone")
	await tap("move_up")
	await frames(5)
	ok(not scene().inky.climbing and not Talk.active, "library: Up on arrival does nothing (outside the ladder)")
	await place(146)
	await tap("move_up")
	await expect_talk("library: the ladder is gated before the desk talk", "G2")
	ok(not scene().inky.climbing, "library: no climb before the desk talk")
	await place(30)
	await tap("interact")
	await expect_talk("library: the door is gated before the desk talk", "G1")
	ok(room_is("library"), "library: still in the library")
	await place(300)
	await tap("interact")
	var seen := await expect_talk("library: desk talk", "D1")
	ok(seen.has("inky:D3") and seen.has("librarian:D7") and seen.has("inky:D10"), "desk talk plays through the size beat to D10 (%d lines)" % seen.size())
	ok(Story.has_flag("met_librarian"), "met_librarian set")
	await shot("flow_library_desk")
	await tap("interact")
	await expect_talk("library: desk again before the lobby", "D11")
	ok(not SaveGame.save_current(), "no saving before the opening is done")


func _lobby_and_bar() -> void:
	await place(30)
	await tap("interact")
	await expect_talk("library: first time out the door", "X1")
	ok(await wait_room("lobby", 5.0), "library door -> lobby")
	await expect_talk("lobby: Inky's first line", "LB1")
	ok(Story.has_flag("opening_done"), "opening_done set in the lobby")
	scene().player.place(Vector2(249, 124))
	await frames(3)
	await expect_talk("lobby: the bar door hint near the door", "LB2")
	await hold("move_up", 0.9)
	ok(await wait_room("bar", 5.0), "lobby -> bar")
	await place(scene()._talk_zones["bartender"][0] + 4)
	await tap("interact")
	var seen := await expect_talk("bar: the bartender's first talk", "BT1")
	ok(seen.has("shroomy:BT3") and seen.has("inky:BT5"), "bar: Shroomy and Inky speak in it")
	ok(Story.has_flag("met_bartender") and scene()._bartender.mood == "cheerful", "met_bartender set, the bartender cheers up")
	ok(Objective.current() == "Go back to the Librarian.", "objective: %s" % Objective.current())
	await tap("interact")
	await expect_talk("bar: the bartender's repeat line", "BT8")
	await place(scene()._talk_zones["apprentice"][0] + 4)
	await tap("interact")
	await expect_talk("bar: Shroomy's first talk", "SH1")
	await hold("move_right", 4.0)
	ok(await wait_room("lobby", 6.0), "bar -> lobby")
	scene().player.place(Vector2(60, 96))
	await hold("move_up", 0.9)
	ok(await wait_room("library", 5.0), "lobby -> library")


func _starter_and_door() -> void:
	await place(392)
	await tap("interact")
	await frames(20)
	ok(room_is("library") and not Talk.active, "library: no region door before the starter")
	await place(300)
	await tap("interact")
	ok(await until(func(): return Talk.active, 2.0), "desk: the starter scene starts")
	if ResourceLoader.exists(scene().STARTER_SCENE):
		# The combat build's starter scene: the intro boxes, the stands and the goose are drawn, then Inky is
		# free to try the items; the book is greyed out; Up / F at the desk with an item asks to confirm.
		var intro := await read_talk(0, 60.0)
		ok(intro.has("librarian:S01"), "starter: the intro plays %s" % str(intro).left(60))
		var chooser: Node = null
		for c in scene().get_children():
			if c is StarterChoice:
				chooser = c
		ok(chooser != null and await until(func(): return chooser.running and free_to_move(), 12.0),
				"starter: the stands and the goose are drawn, then Inky is free")
		await shot("flow_starter_stands")
		await place(246)
		await frames(10)
		ok(chooser.held == "" and not Story.has_flag("starter_item"), "starter: the book is not ready yet (greyed out)")
		await place(210)
		await frames(10)
		ok(chooser.held == "nib", "starter: walking into the Nib's stand picks it up")
		await place(300)
		await tap("interact")
		ok(await until(func(): return Talk.active, 2.0), "starter: F at the desk with the Nib asks to confirm")
		await read_talk(1, 60.0)  # not yet
		await frames(10)
		ok(not Story.has_flag("starter_item") and chooser.running, "starter: 'not yet' goes back to trying")
		await tap("interact")
		await until(func(): return Talk.active, 2.0)
		await read_talk(0, 60.0, true)
		await tap("move_up")
		await tap("interact")  # ...yes.
		await until(func(): return Talk.active or Story.has_flag("starter_item"), 3.0)
		var seen := await read_talk()
		ok(seen.has("inky:S14f"), "starter: the Librarian gives the mission (to S14f) %s" % str(seen).left(60))
		ok(await until(func(): return Story.has_flag("starter_item"), 10.0), "starter chosen")
	else:
		var intro := await read_talk(0, 60.0, true)  # the intro; then the options
		ok(intro.has("librarian:S01") and Talk._options.size() == 4, "starter: the intro plays, then four options show")
		await shot("flow_starter_prompt")
		await tap("move_down")
		await tap("move_down")
		await tap("interact")  # the book: not ready
		await read_talk(0, 60.0, true)
		ok(not Story.has_flag("starter_item") and Talk._options.size() == 4, "starter: the book is not ready yet, the options come back")
		await tap("interact")  # the pen
		await read_talk(0, 60.0, true)
		ok(Talk._options.size() == 2, "starter: the Librarian asks to confirm (yes / not yet)")
		await tap("move_down")
		await tap("interact")  # not yet
		await read_talk(0, 60.0, true)
		ok(not Story.has_flag("starter_item") and Talk._options.size() == 4, "starter: 'not yet' goes back to the options")
		await tap("interact")  # the pen
		await read_talk(0, 60.0, true)
		await tap("interact")  # ...yes.
		var seen := await read_talk()
		ok(seen.has("inky:S14f"), "starter: the Librarian gives the mission (to S14f) %s" % str(seen).left(60))
	await until(func(): return not Talk.active, 3.0)
	ok(Story.get_flag("starter_item", "") == "nib" and Story.has_flag("region1_door_open") and Story.has_flag("mission1_given"),
			"starter_item = nib, the door is open, the mission is given")
	ok(Objective.current() == "Take the new door in the library.", "objective: %s" % Objective.current())
	await secs(0.6)
	await shot("flow_library_door")
	await tap("interact")
	await expect_talk("desk after the starter", "S17")
	await place(392)
	await tap("move_up")
	ok(await until(func(): return scene() is Room and scene().room_id.begins_with("region1") and not SceneManager.busy, 5.0),
			"the new door -> forest F1")


## Wins the room's fight. Combat rooms (they have an `arena`): the combat build's bot plays it with real
## inputs; the test keeps Inky's drops full so a bad exchange cannot end the run (the fights themselves
## are judged by tests/region_tests.tscn). Stand-in rooms: J on each PlaceholderFoe.
func fight(limit := 200.0) -> bool:
	var r := scene()
	if not "arena" in r:
		for f in r.foes.duplicate():
			var guard := 0
			while is_instance_valid(f) and f.alive and guard < 40:
				r.inky.facing = "right"
				r.inky.place(Vector2(f.feet.x - 16, r.inky.floor_y))
				await frames(2)
				await tap("attack")
				await secs(0.32)
				guard += 1
		return true
	var bot = load("res://tests/combat_bot.gd").new()
	bot.skill = 1.0
	add_child(bot)
	bot.attach(r)
	var t := 0.0
	while scene() == r and t < limit and (r.arena.living() > 0 or t < 0.5):
		r.comp.drops = maxi(r.comp.drops, 5)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	bot.release_all()
	bot.set_physics_process(false)  # kept, not freed: the arena's signals still point at its counters
	r.comp.use_real_input = true
	await frames(3)
	print("NOTE  fight in %s: %.0f s, %s" % [r.room_id, t, str(bot.stats)])
	return scene() == r and r.arena.living() == 0


## Reads every Readable in the room (F inside its zone) and checks its talk plays.
func read_all() -> int:
	var n := 0
	for c in scene().get_children():
		if c is Readable and c.enabled:
			await until(free_to_move, 4.0)
			scene().inky.place(Vector2(c.zone.get_center().x, scene().inky.floor_y))
			await frames(3)
			await tap("interact")
			await expect_talk("%s: %s reads" % [scene().room_id, c.talk_id], str(Story.dialogue(c.talk_id)[0].get("id", "")))
			n += 1
	return n


func use_lamp() -> Array:
	for c in scene().get_children():
		if c is ReadingLamp:
			scene().inky.place(Vector2(c.zone.get_center().x, scene().inky.floor_y))
			await frames(3)
			await tap("interact")
			return await expect_talk("%s: the reading lamp" % scene().room_id, "LS1")
	ok(false, "%s: no reading lamp found" % scene().room_id)
	return []


## Walks off the room's east side and waits for the next room; returns its id.
func go_east() -> String:
	var r := scene()
	await until(free_to_move, 4.0)
	await secs(1.2)  # the roots pull back
	r.inky.place(Vector2(r.inky.walk_max - 3.0, r.inky.floor_y))
	await frames(2)
	Input.action_press("move_right")
	await until(func(): return scene() != r and scene() is Room and not SceneManager.busy, 6.0)
	Input.action_release("move_right")
	await frames(2)
	return scene().room_id if scene() is Room else ""


func _forest_and_ruin() -> void:
	var f1 := str(scene().room_id)
	print("NOTE  region rooms: %s" % ("the combat build's" if "arena" in scene() else "the flow's stand-ins"))
	await expect_talk("forest: Inky's line on arrival", "FO1")
	ok(Story.has_flag("r1_entered") and Objective.current() == "Find the Librarian's book.", "objective: %s" % Objective.current())
	await shot("flow_forest")
	ok(await read_all() == 1, "F1: one readable (the warning board)")
	var r := scene()
	r.inky.place(Vector2(r.inky.walk_max - 1.0, r.inky.floor_y))
	await hold("move_right", 0.6)
	ok(scene() == r, "F1: the way east is closed while the Dog-Ear stands")
	ok(await fight(), "F1: the Dog-Ear is freed")
	ok(await until(func(): return Story.has_flag("r1_f1_cleared"), 4.0), "r1_f1_cleared set")
	var f2 := await go_east()
	ok(f2 != "" and f2 != f1, "F1 -> F2 (%s)" % f2)
	await until(free_to_move, 3.0)
	await shot("flow_forest2")
	ok(await fight(), "F2: both Dog-Ears are freed")
	ok(await until(func(): return Story.has_flag("r1_f2_cleared"), 4.0), "r1_f2_cleared set")
	ok(await read_all() == 1, "F2: one readable (the moon sliver)")
	var r1 := await go_east()
	ok(r1 != "" and r1 != f2, "F2 -> R1 (%s)" % r1)
	await expect_talk("ruin: Inky's line on arrival", "RU1")
	await shot("flow_ruin")
	ok(await fight(), "R1: the enemies are freed")
	ok(await until(func(): return Story.has_flag("r1_r1_cleared"), 4.0), "r1_r1_cleared set")
	ok(await read_all() == 1, "R1: one readable (the notice)")
	var r2 := await go_east()
	ok(r2 != "" and r2 != r1, "R1 -> R2 (%s)" % r2)
	await until(free_to_move, 3.0)
	await shot("flow_ruin2")
	var n := await read_all()
	ok(n >= 1, "R2: the note on the door reads (%d readables)" % n)
	if n < 2:
		print("NOTE  R2 has no scrape-marks readable (read_ruin_scrapes) in this build")
	var seen := await use_lamp()
	ok(seen == [":LS1", ":LS2"], "R2: the lamp says Saved. %s" % str(seen))
	ok(Story.has_flag("lamp_r1_lit") and FileAccess.file_exists(SaveGame.PATH), "lamp_r1_lit set, the save file exists")
	ok(Story.flags.get("checkpoint", {}).get("room", "") == r2, "checkpoint is the R2 lamp")
	await shot("flow_ruin_lamp")
	# A defeat comes back here.
	await Story.respawn()
	ok(await wait_room(r2, 5.0) and scene().arrived_at == "lamp" if "arrived_at" in scene() else true, "respawn: back at the R2 lamp %s" % feet())
	var r3 := await go_east()
	ok(r3 != "" and r3 != r2, "R2 -> the hall (%s)" % r3)
	await shot("flow_hall")


func _boss_and_home() -> void:
	await until(free_to_move, 3.0)
	var r := scene()
	if not "arena" in r:
		# The hall's ledges are 36 px above the floor: a held jump (80 px) must land on one.
		await place(28)
		await hold("jump", 0.5)
		ok(await until(func(): return scene().inky.on_floor() and feet().y == 104.0, 2.0),
				"hall: a held jump lands on the west ledge (top y 104) %s" % feet())
		await hold("move_right", 0.4)
		await until(func(): return feet().y == 140.0, 2.0)
		await place(24)
	Input.action_press("move_right")
	ok(await until(func(): return Story.has_flag("boss1_seen"), 6.0), "hall: walking in starts Penance's intro (boss1_seen)")
	Input.action_release("move_right")
	await secs(2.2)
	await shot("flow_boss_intro")
	ok(await until(free_to_move, 12.0), "hall: the intro ends and control returns")
	ok(not Objective._visible_now(), "hall: the objective line is hidden during the boss fight")
	ok(await fight(400.0), "Penance is beaten")
	ok(await until(func(): return Story.has_flag("boss1_defeated"), 6.0), "boss1_defeated set")
	ok(not Story.has_flag("mission1_book"), "the book is not Inky's until he picks it up")
	ok(Objective.current() == "Pick up the freed book.", "objective: %s" % Objective.current())
	# Walk onto the book (it lies where the heap fell) once the defeat beat is over.
	var book_x: float = (r.boss.book_point().x if r.boss.has_method("book_point") else r.boss.feet.x) if "boss" in r else r.BOSS_X
	if "book_ready" in r:
		await until(func(): return r.book_ready, 20.0)
	else:
		await secs(2.0)
	await until(free_to_move, 10.0)
	if "book_pos" in r:
		book_x = r.book_pos.x  # it drifts from the pile to the moon pool
	elif r.boss.has_method("book_point"):
		book_x = r.boss.book_point().x  # where the heap fell apart
	r.inky.place(Vector2(book_x, r.inky.floor_y))
	var seen := await expect_talk("hall: touching the book reads it", "FP1")
	ok(seen.size() >= 4, "the freed book's four lines play (%d boxes)" % seen.size())
	await secs(1.8)
	await shot("flow_book_recovered")
	ok(await until(func(): return Story.has_flag("mission1_book"), 8.0), "BOOK RECOVERED: mission1_book set")
	ok(await until(free_to_move, 6.0), "hall: control returns after the banner")
	ok(Objective.current() == "Rest at the reading lamp.", "objective: %s" % Objective.current())
	await use_lamp()
	ok(await wait_room("library", 8.0), "after the lamp: a fade home to the library")
	ok(scene().arrived_at == "desk_return", "home: Inky stands at the desk")
	seen = await expect_talk("home: the return talk", "MR1", 0, 6.0)
	ok(seen.has("inky:MR8") and seen.has("librarian:MR9"), "the return talk plays to MR9 (%d boxes)" % seen.size())


func _end_and_continue() -> void:
	var silent := []
	for n in ["telegraph_tick", "deflect_ting", "dogear_hurt", "dogear_death", "overdue_assemble", "overdue_hurt",
			"overdue_defeat", "roots_seal", "roots_unseal", "book_freed", "item_pickup",
			"lamp_light", "save_chime", "paper_rustle", "ui_choice_confirm"]:
		if not Ambience.played.has(n):
			silent.append(n)
	ok(silent.is_empty(), "the mission's sounds played (never heard: %s; played: %d kinds)" % [str(silent), Ambience.played.size()])
	ok(not Ambience.played.has("book_recovered_sting"), "BOOK RECOVERED: the SFX sting is not played on top of the music sting")
	var unplayed := []
	for id in ["moon_roof", "library", "lobby", "bar", "forest", "ruin", "save_lamp", "penance_p1", "penance_p2",
			"book_recovered"]:
		if not Music.played.has(id):
			unplayed.append(id)
	ok(unplayed.is_empty(), "the score played in every room and event (missing: %s; %s)" % [str(unplayed), str(Music.played)])
	ok(int(Music.played.get("book_recovered", 0)) == 1, "BOOK RECOVERED: the music sting once")
	ok(await until(func(): return scene() != null and scene().scene_file_path == Story.END_CARD and not SceneManager.busy, 6.0),
			"then the end card")
	ok(Music.is_playing("end_card") and Music.count_playing("library") == 0 and Music.current == "",
			"end card: its own piece plays, the library music is gone")
	ok(Story.has_flag("mission1_done"), "mission1_done set")
	await secs(3.6)
	await shot("flow_end_card")
	await tap("interact")
	await frames(10)
	ok(scene().scene_file_path == Story.END_CARD, "end card: a press before it has settled does nothing")
	await secs(1.2)
	await tap("interact")
	ok(await until(func(): return scene() != null and scene().name == "TitleScreen" and not SceneManager.busy, 5.0),
			"end card: F -> the title screen")
	ok(Ambience.current == "", "the title has no room ambience")
	await secs(0.4)
	await tap("move_down")
	await tap("menu_accept")  # Continue
	ok(await until(func(): return scene() is Room and "lamp" in scene().layout["spawns"] and not SceneManager.busy, 6.0),
			"Continue: back in the hall (the last lamp)")
	ok(Story.has_flag("mission1_book") and Story.get_flag("starter_item", "") == "nib", "Continue: the story flags are back")
	await until(free_to_move, 3.0)
	scene().inky.place(Vector2(scene().inky.walk_min + 2.0, scene().inky.floor_y))
	await hold("move_left", 0.6)
	ok(await wait_room("library", 6.0), "hall: walking out with the book also goes home")
	await expect_talk("home again: the return talk", "MR1", 0, 6.0)
	await until(func(): return scene() != null and scene().scene_file_path == Story.END_CARD and not SceneManager.busy, 6.0)
	await secs(5.0)
	await tap("interact")
	await until(func(): return scene() != null and scene().name == "TitleScreen" and not SceneManager.busy, 5.0)
