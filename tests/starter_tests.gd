extends Node
## The starter choice in the library: stands, touch pick-up, the greyed-out book, the practice goose
## (real ring, no damage), the desk confirm, and a clean hand-back of Inky to the room.
##   godot --headless --path . res://tests/starter_tests.tscn   (-- --shots=/abs/dir with a display)

var fails := 0
var checks := 0
var shots_dir := ""
var got := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
			DirAccess.make_dir_recursive_absolute(shots_dir)
	_run.call_deferred()


## Talks open on their own once the story layer is in the build (room entry lines, lamps, the book):
## this keeps pressing F so they never hold a test up.
var _skip_t := 0
var skip_talks := true


func _physics_process(_delta: float) -> void:
	_skip_t += 1
	if not skip_talks or not Talk.active or _skip_t % 8 != 0:
		return
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = pressed
		Input.parse_input_event(ev)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func shot(name: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await frames(1)


func _run() -> void:
	CombatStory.reset_local()
	SceneManager.goto("library", "from_lobby")
	while SceneManager.busy or get_tree().current_scene == null or not ("room_id" in get_tree().current_scene):
		await get_tree().physics_frame
	await frames(10)
	var room: HkmRoom = get_tree().current_scene
	room.inky.place(Vector2(268, room.inky.floor_y))
	var s: StarterChoice = load("res://scenes/starter/starter_choice.tscn").instantiate()
	room.add_child(s)
	s.chosen.connect(func(item): got = item)
	s.begin(room)
	# Stand-alone run: the library itself is not driving the scene, so a stray F at the desk must not make it
	# start a second chooser (with the flag set it only says its "after the starter" line).
	CombatStory.set_flag("starter_item", "nib")
	var t := 0
	while not s.running and t < 3000:
		await get_tree().physics_frame
		t += 1
	check(s.running and s.goose != null and s._stand_nodes.size() == 3, "the goose and three stands are drawn in, then Inky is free")
	check(room.inky.combat != null and s.arena.comp.item.id == "none", "empty hands at first: J / K / L do nothing yet")
	await shot("starter_01_stands")
	var comp: CombatComponent = s.arena.comp
	comp.use_real_input = false
	comp.log_csv = false
	# the book: greyed out
	room.inky.place(Vector2(246, room.inky.floor_y))
	await frames(5)
	check(s.held == "" and not s.arena._barks.is_empty(), "the book can't be picked up: the Librarian says it isn't ready")
	await shot("starter_02_book_grey")
	# pick up the Nib, then the Hardcover (the Nib goes back)
	room.inky.place(Vector2(210, room.inky.floor_y))
	await frames(5)
	check(s.held == "nib" and comp.item.id == "nib" and not s._stand_nodes["nib"]["item"].visible, "walking into the Nib's stand picks it up")
	await shot("starter_03_nib")
	room.inky.place(Vector2(228, room.inky.floor_y))
	await frames(5)
	check(s.held == "hardcover" and s._stand_nodes["nib"]["item"].visible, "walking into the Hardcover's stand swaps: the Nib goes back")
	room.inky.place(Vector2(210, room.inky.floor_y))
	await frames(5)
	check(s.held == "hardcover", "the item just put back can't be re-picked for 1 s")
	await frames(70)
	check(s.held == "nib", "after the lock it can be picked up again")
	# the goose: a hit wobbles it, its peck has the real ring and costs nothing
	room.inky.place(Vector2(194, room.inky.floor_y))
	room.inky.facing = "left"
	await frames(3)
	comp.sim_press(&"attack")
	await frames(12)
	check(s.goose.hits_taken == 1, "J hits the goose (it wobbles, no HP)")
	t = 0
	while s.goose.ring_list().is_empty() and t < 400:
		await get_tree().physics_frame
		t += 1
	check(t < 400, "the goose pecks with the real telegraph ring")
	await frames(10)
	await shot("starter_04_goose_ring")
	while not s.goose.ring_list().is_empty() and int(s.goose.ring_list()[0]["left"]) > 3:
		await get_tree().physics_frame
	var deflected := [false]
	s.arena.events.deflected.connect(func(_a, _f): deflected[0] = true)
	comp.sim_press(&"block")
	comp.sim_held[&"block"] = true
	await frames(8)
	check(deflected[0], "K on the ring's close deflects the peck")
	await shot("starter_05_ting")
	comp.sim_held[&"block"] = false
	t = 0
	var hurt := [false]
	s.arena.events.inky_hurt.connect(func(_d): hurt[0] = true)
	while not hurt[0] and t < 500:
		await get_tree().physics_frame
		t += 1
	check(hurt[0] and comp.drops == 5, "an unblocked peck lands but costs no drop")
	await frames(90)
	# the desk
	room.inky.place(Vector2(280, room.inky.floor_y))
	await frames(5)
	await press("interact")
	t = 0
	while got == "" and t < 600:
		if Talk.active:
			await press("interact")
		await get_tree().physics_frame
		t += 1
	check(got == "nib", "Up / F at the desk while holding an item chooses it (got '%s')" % got)
	await frames(5)
	check(room.inky.combat == null and not room.inky.external_step, "Inky is handed back to the room (no combat hook left)")
	var hints := 0
	for ch in room.inky.get_children():
		if ch is InputHint and not ch.is_queued_for_deletion():
			hints += 1
	check(hints == 0, "no J / K / L hint is left over Inky after the choice (%d)" % hints)
	if "cutscene" in room:
		room.cutscene = false  # the library does this itself after `chosen`
	t = 0
	while (Talk.active or room.input_blocked()) and t < 900:
		await get_tree().physics_frame
		t += 1
	var x0: float = room.inky.feet.x
	Input.action_press("move_left")
	await frames(20)
	Input.action_release("move_left")
	check(room.inky.feet.x < x0 - 5.0, "and he walks normally again")
	await shot("starter_06_done")
	print("STARTER TESTS DONE: %d checks, %d failed" % [checks, fails])
	get_tree().quit(fails)
