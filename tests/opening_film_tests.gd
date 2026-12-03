extends Node
## Opening film tests: the film plays to its end (sped up), every music marker fires, and it ends INSIDE
## the Moon Roof with the player in control, in the same frame; then a second run is skipped by holding F.
## Run headless:  godot --headless --path . res://tests/opening_film_tests.tscn   (exit code = failures)

var failures := 0
var checks := 0


func _ready() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
	print("PASS  " if cond else "FAIL  ", what)


func until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time() / Engine.time_scale
	return cond.call()


func _start_film() -> Node:
	var story := get_node_or_null("/root/Story")
	if story:
		story.new_game()
	var old := get_tree().current_scene
	if old:
		old.queue_free()
	var film: Node = load("res://scenes/opening_film.tscn").instantiate()
	get_tree().root.add_child(film)
	get_tree().current_scene = film
	return film


func _run() -> void:
	var story := get_node_or_null("/root/Story")
	# 1. The whole film, 12x speed.
	var film := _start_film()
	var ended := [false, false]
	film.finished.connect(func(skipped): ended[0] = true; ended[1] = skipped)
	var cues: Array = film.cues
	await get_tree().process_frame
	ok(film._room.film_mode and film._room.input_blocked(), "film: the roof is locked while the film plays")
	ok(not film.is_in_group("pausable") and not film._room.is_in_group("pausable"), "film: nothing pausable during the film")
	Engine.time_scale = 12.0
	var shots := {}
	var captions := {}
	while not ended[0] and film.t < 80.0:
		shots[film.shot] = true
		if film._caption.visible:
			captions[film._caption.text] = true
		await get_tree().process_frame
	Engine.time_scale = 1.0
	ok(ended[0] and not ended[1], "film: plays to its end (not skipped)")
	ok(shots.size() == 10, "film: all 10 shots of the cut were on screen (%s)" % str(shots.keys()))
	ok(captions.size() == 7, "film: all 7 captions were shown (%d)" % captions.size())
	ok(cues.size() == 5, "film: 5 silent music markers fired %s" % str(cues.map(func(c): return c[1])))
	var room := get_tree().current_scene
	ok(room != null and room.get("room_id") == "moon_roof", "film: ends inside the Moon Roof (current scene)")
	ok(not room.film_mode and not room.input_blocked(), "roof: the player has control in the same frame")
	ok(room.is_in_group("pausable"), "roof: pausable again")
	ok(room.inky.visible and room.inky.feet == room.spawn_point("after_film"), "roof: Inky stands where the film left him %s" % room.inky.feet)
	if story:
		ok(story.has_flag("film_seen") and not story.has_flag("film_skipped"), "flags: film_seen, not skipped")
	await get_tree().process_frame
	ok(not is_instance_valid(film), "film: the film node is gone")
	var x0: float = room.inky.feet.x
	Input.action_press("move_right")
	await get_tree().create_timer(0.5).timeout
	Input.action_release("move_right")
	ok(room.inky.feet.x > x0 + 15.0, "roof: Inky walks right after the film (%.1f -> %.1f)" % [x0, room.inky.feet.x])
	ok(await until(func(): return room.position.y == 0.0, 2.0), "roof: the picture has settled to the game framing")
	ok(not Talk.active, "roof: no task box after a watched film")
	# 2. Skip: hold F for 1 s.
	film = _start_film()
	await get_tree().create_timer(0.4).timeout
	Input.action_press("interact")
	await get_tree().create_timer(0.6).timeout
	ok(is_instance_valid(film) and not film.done, "skip: 0.6 s of F is not enough")
	await get_tree().create_timer(0.7).timeout
	Input.action_release("interact")
	room = get_tree().current_scene
	ok(room != null and room.get("room_id") == "moon_roof" and not room.film_mode, "skip: holding F 1 s lands in the Moon Roof")
	if story:
		ok(story.has_flag("film_skipped"), "skip: film_skipped set")
	ok(await until(func(): return Talk.active, 3.0), "skip: the task line is shown once as a box")
	print("OPENING FILM TESTS DONE: %d checks, %d failed" % [checks, failures])
	room.queue_free()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(failures)
