extends Node
## Music tests (scripts/music.gd): the right track for each room and event, crossfades, no restart between
## rooms that share a track, the Penance phase-2 switch, no double-play, the lamp and pause ducks, the bus.
## The fades are stepped by hand (Music.manual + Music.step(dt)) so the numbers are exact; part 2 walks real
## rooms through SceneManager. Nothing here is heard: it checks which players play and at what volume.
## Run headless:  godot --headless --path . res://tests/music_tests.tscn   (exit code = failures)

var failures := 0
var checks := 0


class FakeRoom:
	extends Node
	var room_id := ""
	var film_mode := false


func _ready() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
	print("PASS  " if cond else "FAIL  ", what)


func room(id: String, film := false) -> FakeRoom:
	var r := FakeRoom.new()
	r.room_id = id
	r.film_mode = film
	return r


func enter(id: String) -> void:
	var r := room(id)
	Music.enter_room(r)
	r.free()


func step(seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		var dt := minf(0.05, seconds - t)
		Music.step(dt)
		t += dt


func player_of(id: String) -> AudioStreamPlayer:
	var v = Music._voice(id)
	return null if v == null else v.player


func room_voices() -> Array:
	return Music.voices.filter(func(v): return v.room)


func _run() -> void:
	await get_tree().process_frame
	Music.manual = true
	Music.stop_all(0.0)
	_tracks()
	_crossfades()
	_penance()
	_one_shots_and_ducks()
	_film_and_end()
	_bus()
	Music.manual = false
	await _real_rooms()
	print("MUSIC TESTS DONE: %d checks, %d failed" % [checks, failures])
	Music.stop_all(0.0)
	await get_tree().create_timer(0.3).timeout  # a few audio mixes, so the streams are let go before quitting
	get_tree().quit(failures)


# 1. Every room id in the game maps to the right file, and every file is there with the right loop.
func _tracks() -> void:
	var want := {"moon_roof": "moon_roof", "library": "library", "loft": "library", "lobby": "lobby", "bar": "bar",
		"region1_forest": "forest", "region1_forest2": "forest", "region1_ruin": "ruin", "region1_ruin2": "ruin",
		"region1_boss": "ruin"}
	for id in SceneManager.ROOMS:
		ok(want.has(id), "every room has a track: %s" % id)
	for id in want:
		Music.stop_all(0.0)
		enter(id)
		ok(Music.current == want[id] and Music.count_playing(want[id]) == 1, "room %s -> %s" % [id, Music.current])
	for id in Music.TRACKS:
		var path: String = Music.DIR + Music.TRACKS[id] + ".ogg"
		var st = load(path) if ResourceLoader.exists(path) else null
		ok(st is AudioStreamOggVorbis, "file exists: %s" % path)
		if st is AudioStreamOggVorbis:
			ok(st.loop == Music.LOOPS.has(id), "%s: loop %s in its import settings" % [id, str(st.loop)])
	var p2: AudioStreamOggVorbis = load(Music.DIR + "mus_penance_p2.ogg")
	ok(is_equal_approx(p2.loop_offset, 2.857143), "Penance p2 loops from 2.857143 s (%.6f)" % p2.loop_offset)
	Music.stop_all(0.0)
	var r := room("moon_roof", true)
	Music.enter_room(r)
	r.free()
	ok(Music.voices.is_empty() and Music.current == "", "the roof in film mode starts no music (the film's cues do)")


# 2. Crossfades and the shared tracks.
func _crossfades() -> void:
	Music.stop_all(0.0)
	enter("library")
	step(1.0)
	var lib := player_of("library")
	var n: int = Music.played["library"]
	enter("loft")
	step(0.5)
	enter("library")
	step(0.5)
	ok(player_of("library") == lib and Music.played["library"] == n and Music.count_playing("library") == 1,
			"library <-> loft: the same stream keeps playing (no restart)")
	ok(is_equal_approx(Music.gain("library"), 1.0), "library <-> loft: at full level")
	enter("lobby")
	ok(room_voices().size() == 2, "library -> lobby: both play during the crossfade")
	step(0.3)
	ok(Music.gain("library") > 0.0 and Music.gain("library") < 1.0 and Music.gain("lobby") > 0.0 and Music.gain("lobby") < 1.0,
			"library -> lobby: library fading out (%.2f), lobby fading in (%.2f)" % [Music.gain("library"), Music.gain("lobby")])
	step(0.6)
	ok(Music.count_playing("library") == 0 and room_voices().size() == 1 and is_equal_approx(Music.gain("lobby"), 1.0),
			"library -> lobby: after 0.8 s only the lobby plays, at full level")
	# A door bounce: going back while the old track is still fading brings it back without a restart.
	enter("bar")
	step(0.2)
	var lobby := player_of("lobby")
	enter("lobby")
	step(0.8)
	ok(player_of("lobby") == lobby and Music.count_playing("lobby") == 1 and Music.count_playing("bar") == 0,
			"lobby -> bar -> lobby quickly: the lobby comes back, not restarted; the bar is gone")
	enter("region1_forest")
	step(1.0)
	var forest := player_of("forest")
	enter("region1_forest2")
	step(0.5)
	ok(player_of("forest") == forest and Music.count_playing("forest") == 1, "forest <-> forest2: no restart")
	enter("region1_ruin")
	step(1.5)
	ok(Music.gain("forest") > 0.3 and Music.gain("ruin") > 0.3 and Music.gain("ruin") < 0.95,
			"forest -> ruin: a 3 s crossfade (halfway: forest %.2f, ruin %.2f)" % [Music.gain("forest"), Music.gain("ruin")])
	step(1.6)
	ok(Music.count_playing("forest") == 0 and is_equal_approx(Music.gain("ruin"), 1.0), "forest -> ruin: done after 3 s")
	var ruin := player_of("ruin")
	enter("region1_ruin2")
	enter("region1_boss")
	step(0.5)
	ok(player_of("ruin") == ruin and Music.count_playing("ruin") == 1, "ruin -> ruin2 -> boss hall: the ruin keeps playing")
	enter("moon_roof")
	step(2.0)
	ok(Music.gain("moon_roof") > 0.4 and Music.gain("moon_roof") < 0.95, "the roof fades in over 4 s (at 2 s: %.2f)" % Music.gain("moon_roof"))
	step(2.1)
	ok(is_equal_approx(Music.gain("moon_roof"), 1.0), "the roof is at full level after 4 s")


# 3. Penance: intro hush, phase 1 on the card, phase 2 at the change, out on the defeat, the sting.
func _penance() -> void:
	Music.stop_all(0.0)
	enter("region1_boss")
	step(1.0)
	Music.penance_intro()
	step(1.0)
	ok(Music.gain("ruin") > 0.0 and Music.gain("ruin") < 1.0 and Music.current == "", "intro: the ruin fades out over 2 s")
	step(1.1)
	ok(Music.voices.is_empty(), "intro: silence before the name card")
	var n1 := int(Music.played.get("penance_p1", 0))
	Music.penance_start()
	Music.penance_start()
	step(0.1)
	ok(Music.count_playing("penance_p1") == 1 and int(Music.played["penance_p1"]) == n1 + 1 and Music.current == "penance_p1",
			"name card: phase 1 starts, once (started twice -> one player)")
	ok(is_equal_approx(Music.gain("penance_p1"), 1.0), "phase 1 is at full level on the card")
	step(5.0)
	var n2 := int(Music.played.get("penance_p2", 0))
	Music.penance_phase2()
	ok(Music.count_playing("penance_p2") == 1 and is_equal_approx(Music.gain("penance_p2"), 1.0),
			"phase change: phase 2 starts at full volume")
	var p2 := player_of("penance_p2")
	ok(p2.playing and p2.get_playback_position() < 0.2, "phase change: phase 2 starts from 0 (its intro covers the change)")
	step(0.5)
	ok(Music.gain("penance_p1") > 0.5 and Music.gain("penance_p1") < 0.8, "phase change: phase 1 fades (equal power: %.2f at 0.5 s)" % Music.gain("penance_p1"))
	Music.penance_phase2()
	step(0.6)
	ok(Music._voice("penance_p1") == null and Music.count_playing("penance_p2") == 1 and int(Music.played["penance_p2"]) == n2 + 1,
			"phase change: phase 1 gone after 1 s, one phase 2 player (a second call does nothing)")
	Music.stop_all(0.0)
	Music.play_room("penance_p2", 0.0)
	Music.penance_defeated()
	step(0.3)
	ok(Music.gain("penance_p2") > 0.0 and Music.gain("penance_p2") < 1.0, "defeat: phase 2 fading out")
	step(0.3)
	ok(Music.voices.is_empty() and Music.current == "", "defeat: silence after 0.5 s")
	var nb := int(Music.played.get("book_recovered", 0))
	Music.one_shot("book_recovered")
	Music.one_shot("book_recovered")
	ok(Music.count_playing("book_recovered") == 1 and int(Music.played["book_recovered"]) == nb + 1,
			"BOOK RECOVERED: the sting plays once (no double-play)")
	var v = Music._voice("book_recovered")
	v.player.finished.emit()
	ok(Music._voice("book_recovered") == null, "BOOK RECOVERED: its player is freed when it ends")
	# The boss room's own wiring (lines added to combat_boss_room.gd).
	var src: String = FileAccess.get_file_as_string("res://scripts/rooms/combat_boss_room.gd")
	ok(not src.contains("book_recovered_sting"), "boss room: the duplicate SFX sting call is gone")
	for call in ["Music.penance_intro()", "Music.penance_start()", "Music.penance_phase2", "Music.penance_defeated", "Music.one_shot(\"book_recovered\")"]:
		ok(src.contains(call), "boss room calls %s" % call)


# 4. The lamp phrase ducks the room; the pause menu ducks everything.
func _one_shots_and_ducks() -> void:
	Music.stop_all(0.0)
	Music.lamp_duck = 0.0
	Music._lamp_target = 0.0
	enter("region1_ruin2")
	step(1.0)
	var ruin := player_of("ruin")
	ok(is_equal_approx(ruin.volume_db, Music.BASE_DB), "room music plays at -9 dB (%.1f)" % ruin.volume_db)
	Music.lamp_phrase()
	Music.lamp_phrase()
	ok(Music.count_playing("save_lamp") == 1, "lamp: the phrase plays once (pressed twice)")
	step(0.15)
	ok(Music.lamp_duck < -2.0 and Music.lamp_duck > -8.0, "lamp: the duck is on its way (%.1f dB at 0.15 s)" % Music.lamp_duck)
	step(0.2)
	ok(is_equal_approx(ruin.volume_db, Music.BASE_DB - 8.0), "lamp: the room is ducked -8 dB (%.1f)" % ruin.volume_db)
	var phrase := player_of("save_lamp")
	ok(is_equal_approx(phrase.volume_db, Music.BASE_DB), "lamp: the phrase itself is not ducked (%.1f)" % phrase.volume_db)
	phrase.finished.emit()
	step(0.75)
	ok(Music.lamp_duck > -6.0 and Music.lamp_duck < -2.0, "lamp: the room comes back over 1.5 s (%.1f dB at 0.75 s)" % Music.lamp_duck)
	step(0.8)
	ok(is_equal_approx(ruin.volume_db, Music.BASE_DB) and player_of("ruin") == ruin, "lamp: the room is back, same stream")
	PauseMenu.state = PauseMenu.State.OPEN
	step(0.3)
	ok(is_equal_approx(ruin.volume_db, Music.BASE_DB + Music.PAUSE_DUCK_DB), "pause: the music ducks %.0f dB (%.1f)" % [Music.PAUSE_DUCK_DB, ruin.volume_db])
	SettingsMenu.is_open = true
	step(0.3)
	ok(is_equal_approx(ruin.volume_db, Music.BASE_DB), "pause > Settings: full level, so the Music slider is heard as set")
	SettingsMenu.is_open = false
	step(0.3)
	PauseMenu.state = PauseMenu.State.CLOSED
	step(0.3)
	ok(is_equal_approx(ruin.volume_db, Music.BASE_DB) and ruin.playing, "pause closed: back to -9 dB, still playing")


# 5. The film cues and the end card.
func _film_and_end() -> void:
	Music.stop_all(0.0)
	Music.film_cue("CUE-02 moon note")
	ok(Music.is_playing("film_cue02"), "film: CUE-02 plays the moon note")
	Music.film_cue("CUE-03 melody in")
	ok(Music.is_playing("film_cue03"), "film: CUE-03 plays the melody")
	Music.film_cue("CUE-03 cut")
	ok(not Music.is_playing("film_cue03"), "film: the cut stops the melody")
	Music.film_cue("CUE-04 pad in")
	Music.film_cue("CUE-04 pad out")
	ok(Music.is_playing("film_cue04") and is_equal_approx(Music.gain("film_cue04"), 1.0), "film: the pad plays; 'pad out' leaves it to fade itself")
	Music.film_finished(true)
	step(0.6)
	ok(not Music.is_playing("film_cue04") and Music.current == "moon_roof", "film skipped: the cues fade, the roof track takes over")
	Music.stop_all(0.0)
	enter("library")
	step(1.0)
	Music.end_card()
	step(0.1)
	ok(Music.is_playing("end_card") and Music.current == "", "end card: its piece plays")
	step(1.5)
	ok(Music.count_playing("library") == 0 and Music._voice("library") == null, "end card: the library music has faded out")
	var ec := player_of("end_card")
	ok(ec != null and not (ec.stream as AudioStreamOggVorbis).loop, "end card: plays once (no loop)")
	# stop_all(0) stops everything at once, also tracks that are already fading out
	Music.stop_all(0.0)
	enter("region1_forest")
	step(1.0)
	enter("region1_ruin")
	Music.one_shot("book_recovered")
	Music.lamp_phrase()
	step(0.2)
	ok(Music.voices.size() == 4, "4 voices before stop_all (%s)" % str(Music.voices.map(func(v): return v.id)))
	Music.stop_all(0.0)
	ok(Music.voices.is_empty() and Music.get_children().filter(func(c): return not c.is_queued_for_deletion()).is_empty(),
			"stop_all(0): every voice stops now, fading ones too")
	enter("region1_forest")
	step(1.0)
	enter("region1_ruin")
	step(1.0)
	Music.fade_room(0.5)
	step(0.55)
	ok(Music.voices.is_empty(), "a faster fade-out overrides a slow one already running (forest -> ruin, then 0.5 s)")
	step(0.1)


# 6. Every music player is on the Music bus; the Settings Music slider sets that bus.
func _bus() -> void:
	enter("bar")
	Music.one_shot("book_recovered")
	ok(Music.voices.all(func(v): return v.player.bus == &"Music"), "every music player is on the Music bus")
	var before: float = Settings.get_value("audio", "music")
	Settings.set_value("audio", "music", 0.5)
	var bus := AudioServer.get_bus_index("Music")
	ok(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.01, "Settings Music 50 %% -> Music bus %.2f dB" % AudioServer.get_bus_volume_db(bus))
	Settings.set_value("audio", "music", before)
	Music.stop_all(0.0)


# 7. Real rooms through SceneManager (Room._ready calls Music.enter_room).
func _real_rooms() -> void:
	SceneManager.goto("library", "from_loft")
	await _wait_scene("library")
	await get_tree().create_timer(0.8).timeout
	ok(Music.current == "library" and Music.count_playing("library") == 1, "real library: library music")
	var lib := player_of("library")
	var n := int(Music.played["library"])
	SceneManager.goto("loft", "")
	await _wait_scene("loft")
	await get_tree().create_timer(0.5).timeout
	ok(player_of("library") == lib and int(Music.played["library"]) == n, "real loft: the library stream carried over")
	SceneManager.goto("region1_forest", "")
	await _wait_scene("region1_forest")
	await get_tree().create_timer(1.0).timeout
	ok(Music.current == "forest" and Music.count_playing("forest") == 1 and Music.count_playing("library") == 0,
			"real forest: forest music, library gone")
	var boss_scene := "region1_boss"
	SceneManager.goto(boss_scene, "")
	await _wait_scene(boss_scene)
	await get_tree().create_timer(0.3).timeout
	var r := get_tree().current_scene
	ok(Music.current == "ruin", "real boss hall before the fight: the ruin")
	if r is CombatBossRoom and r.boss != null and not r.boss.is_queued_for_deletion():
		ok(r.boss.phase_changed.is_connected(Music.penance_phase2) and r.boss.defeated.is_connected(Music.penance_defeated),
				"real boss hall: the phase change and the defeat reach Music")
	Music.stop_all(0.0)
	await get_tree().create_timer(0.1).timeout


func _wait_scene(id: String) -> void:
	var t := 0.0
	while t < 6.0:
		var s := get_tree().current_scene
		if s != null and s.get("room_id") == id and not SceneManager.busy:
			return
		await get_tree().process_frame
		t += get_process_delta_time()
