extends Node
## The score (autoload "Music"), on the Music bus. Files and their rules: audio/music/MUSIC_MAP.md.
## - Rooms: each room id has a track (ROOM_TRACKS). Room._ready() calls enter_room(); a new track crossfades in
##   (old out 0.8 s, new in 0.6 s; forest <-> ruin 3 s), and a room with the same track as the one playing
##   keeps the stream going (library <-> loft, forest <-> forest2, ruin <-> ruin2 <-> the boss hall).
## - Opening film: the film's music_cue(id) markers start the three film cues on the film's own clock; when
##   the film hands the roof over (or is skipped), the Moon Roof track fades in over 4 s.
## - Penance: penance_intro() fades the ruin out (2 s), penance_start() starts phase 1 on the name card,
##   penance_phase2() starts phase 2 at full volume and fades phase 1 out (1 s, equal power),
##   penance_defeated() fades the fight out (0.5 s). BOOK RECOVERED: one_shot("book_recovered").
## - The reading lamp: lamp_phrase() ducks the room music -8 dB (0.3 s), plays the phrase, then brings the
##   room back over 1.5 s. The pause menu ducks all music while it is open (not while Settings is open over
##   it, so the Music slider is heard at its real level).
## - The end card plays its own piece once; the title screen keeps Yazzy's audio/menu_music.ogg (played by
##   the title itself), so the score stops there.
## Fades run on real time (combat slow motion and the pause do not stretch them). Every player is on the
## Music bus at -9 dB (the menu music's level); the Settings Music slider sets that bus.

const DIR := "res://audio/music/"
const BASE_DB := -9.0
const SILENT_DB := -80.0
const TRACKS := {
	"moon_roof": "mus_moon_roof", "library": "mus_library", "lobby": "mus_lobby", "bar": "mus_bar",
	"forest": "mus_forest", "ruin": "mus_ruin", "penance_p1": "mus_penance_p1", "penance_p2": "mus_penance_p2",
	"save_lamp": "mus_save_lamp", "book_recovered": "mus_book_recovered", "end_card": "mus_end_card",
	"film_cue02": "film_cue02_moon_note", "film_cue03": "film_cue03_melody", "film_cue04": "film_cue04_pad",
}
## Looping tracks and their loop start (seconds); everything else plays once.
const LOOPS := {"moon_roof": 0.0, "library": 0.0, "lobby": 0.0, "bar": 0.0, "forest": 0.0, "ruin": 0.0,
		"penance_p1": 0.0, "penance_p2": 2.857143}
const ROOM_TRACKS := {
	"moon_roof": "moon_roof", "library": "library", "loft": "library", "lobby": "lobby", "bar": "bar",
	"region1_forest": "forest", "region1_forest2": "forest", "region1_ruin": "ruin", "region1_ruin2": "ruin",
	"region1_boss": "ruin",
}
const FILM_CUES := {"CUE-02 moon note": "film_cue02", "CUE-03 melody in": "film_cue03", "CUE-04 pad in": "film_cue04"}
const FADE_OUT := 0.8
const FADE_IN := 0.6
const REGION_FADE := 3.0  # forest <-> ruin
const ROOF_FADE_IN := 4.0
const LAMP_DUCK_DB := -8.0
const LAMP_ATTACK := 0.3
const LAMP_RELEASE := 1.5
const PAUSE_DUCK_DB := -10.0
const PAUSE_TIME := 0.25
const TITLE_SCRIPT := "res://scripts/title_screen.gd"
const END_CARD_SCRIPT := "res://scripts/end_card.gd"

## One playing file. `p` is the fade position 0..1; the gain is sin(p * PI/2) (equal power).
class Voice:
	var id := ""
	var player: AudioStreamPlayer
	var room := false  # a room / fight track (ducked by the lamp phrase); else a one-shot
	var p := 0.0
	var target := 1.0
	var rate := 0.0  # p per second towards target (0 = jump)
	var stopping := false

var current := ""  # the room / fight track that should be playing ("" = none)
var played := {}  # track id -> times started (tests: right track, no double-play)
var voices: Array[Voice] = []
var lamp_duck := 0.0  # dB, applied to room tracks
var pause_duck := 0.0  # dB, applied to everything
var manual := false  # tests: true = only step(dt) moves the fades
var _lamp_target := 0.0
var _last_us := 0
var _film: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_us = Time.get_ticks_usec()
	get_tree().node_added.connect(_on_node_added)


## The film, the title and the end card are not rooms: they are recognised when they enter the tree.
func _on_node_added(node: Node) -> void:
	if node.has_signal("music_cue") and node.has_signal("finished") and node.get("cues") is Array:
		_hook_film(node)
		return
	var s: Script = node.get_script()
	if s == null or node.get_parent() != get_tree().root:
		return
	if s.resource_path == TITLE_SCRIPT:
		stop_all(0.3)  # the title plays Yazzy's menu music itself
	elif s.resource_path == END_CARD_SCRIPT:
		end_card()


## Closing the window: stop every player at once, so the audio server can let go of the streams before the
## engine quits (a stream still playing at exit is reported as leaked; the title does the same for its music).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		for v in voices.duplicate():
			_kill(v)


# --- rooms -----------------------------------------------------------------------------------------

## The track a room wants ("" = none). The boss hall's fight music is started by the fight itself.
func track_for_room(room: Node) -> String:
	return str(ROOM_TRACKS.get(str(room.get("room_id")), ""))


## Called by Room._ready(). The roof during the film is the film's (its cues play instead).
func enter_room(room: Node) -> void:
	if room.get("film_mode") == true:
		return
	var id := track_for_room(room)
	var fade_in := FADE_IN
	var fade_out := FADE_OUT
	if (current == "forest" and id == "ruin") or (current == "ruin" and id == "forest"):
		fade_in = REGION_FADE
		fade_out = REGION_FADE
	elif id == "moon_roof":
		fade_in = ROOF_FADE_IN
	play_room(id, fade_in, fade_out)


## Crossfades to the room / fight track `id` ("" = fade out). Same track already playing: nothing restarts.
func play_room(id: String, fade_in := FADE_IN, fade_out := FADE_OUT) -> void:
	var same := _room_voice(id)
	if id != "" and same != null:
		current = id
		_fade(same, 1.0, fade_in)  # a track that was fading out comes back without a restart
		for v in voices.duplicate():
			if v.room and v != same:
				_fade_out(v, fade_out)
		return
	current = id
	for v in voices.duplicate():
		if v.room:
			_fade_out(v, fade_out)
	if id != "":
		_start(id, true, fade_in)


## Fades the room / fight music out and forgets it (the defeat, the hush before the fight).
func fade_room(time: float) -> void:
	current = ""
	for v in voices.duplicate():
		if v.room:
			_fade_out(v, time)


# --- the opening film ------------------------------------------------------------------------------

func _hook_film(film: Node) -> void:
	stop_all(0.3)
	_film = film
	film.music_cue.connect(film_cue)
	film.finished.connect(film_finished)


## The film's markers (scripts/opening_film.gd): cue 02 and 04 play out and fade by themselves; cue 03
## ends on the blink by itself, the "cut" stops it as a safety; "pad out" needs nothing.
func film_cue(id: String) -> void:
	if FILM_CUES.has(id):
		one_shot(FILM_CUES[id])
	elif id == "CUE-03 cut":
		var v := _voice("film_cue03")
		if v != null:
			_kill(v)


## The film handed the roof over: the roof track fades in over 4 s (a skip also fades the film cues out).
func film_finished(skipped: bool) -> void:
	_film = null
	for v in voices.duplicate():
		if v.id.begins_with("film_"):
			if skipped:
				_fade_out(v, 0.5)
	play_room("moon_roof", ROOF_FADE_IN, FADE_OUT)


# --- Penance ---------------------------------------------------------------------------------------

## The intro starts: the ruin fades out over 2 s (the name card follows about 1.9 s later).
func penance_intro() -> void:
	fade_room(2.0)


## Phase 1 on the name card (the file opens on a downbeat); on a retry (no card) straight away.
func penance_start() -> void:
	if current == "penance_p1" or current == "penance_p2":
		return
	play_room("penance_p1", 0.05, 1.0)


## Phase 2: starts at 0 at full volume, phase 1 fades out over 1 s (equal power). Its intro covers the change.
func penance_phase2() -> void:
	if current == "penance_p2":
		return
	play_room("penance_p2", 0.0, 1.0)


## The last hit: the fight music fades out over 0.5 s; the hall stays quiet until BOOK RECOVERED.
func penance_defeated() -> void:
	fade_room(0.5)


# --- one-shots -------------------------------------------------------------------------------------

## A piece that plays once over whatever is playing (BOOK RECOVERED, the film cues). Not restarted while
## it is still playing.
func one_shot(id: String) -> void:
	var v := _voice(id)
	if v != null and not v.stopping and v.player.playing:
		return
	_start(id, false, 0.0)


## The reading lamp's phrase: the room music ducks -8 dB over 0.3 s, comes back over 1.5 s after it ends.
func lamp_phrase() -> void:
	var v := _voice("save_lamp")
	if v != null and not v.stopping and v.player.playing:
		return
	_lamp_target = LAMP_DUCK_DB
	v = _start("save_lamp", false, 0.0)
	if v != null:
		v.player.finished.connect(func(): _lamp_target = 0.0)
	else:
		_lamp_target = 0.0


## The end card: the room music fades (1.5 s) and the end card piece plays once, then silence.
func end_card() -> void:
	fade_room(1.5)
	one_shot("end_card")


func stop_all(time := 0.3) -> void:
	current = ""
	_lamp_target = 0.0
	for v in voices.duplicate():
		_fade_out(v, time)


# --- queries (tests, debugging) --------------------------------------------------------------------

## Voices of `id` that are playing and not on their way out.
func count_playing(id: String) -> int:
	var n := 0
	for v in voices.duplicate():
		if v.id == id and not v.stopping and v.player.playing:
			n += 1
	return n


func is_playing(id: String) -> bool:
	return count_playing(id) > 0


## The equal-power gain (0..1) of the newest voice of `id`, 0 if none.
func gain(id: String) -> float:
	var v := _voice(id)
	return 0.0 if v == null else sin(v.p * PI / 2.0)


# --- internals -------------------------------------------------------------------------------------

func _start(id: String, room: bool, fade_in: float) -> Voice:
	var path := DIR + str(TRACKS.get(id, "")) + ".ogg"
	if not TRACKS.has(id) or not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:  # belt and braces: the .import files say the same
		stream.loop = LOOPS.has(id)
		stream.loop_offset = float(LOOPS.get(id, 0.0))
	var v := Voice.new()
	v.id = id
	v.room = room
	v.player = AudioStreamPlayer.new()
	v.player.stream = stream
	v.player.bus = &"Music"
	add_child(v.player)
	voices.append(v)
	played[id] = int(played.get(id, 0)) + 1
	if fade_in <= 0.0:
		v.p = 1.0
	_fade(v, 1.0, fade_in)
	_apply(v)
	v.player.play()
	if not LOOPS.has(id):
		v.player.finished.connect(func(): _kill(v))
	return v


func _fade(v: Voice, to: float, time: float) -> void:
	v.target = to
	v.stopping = to <= 0.0
	if time <= 0.0:
		v.p = to
		v.rate = 0.0
	else:
		v.rate = 1.0 / time


## Fades a voice out over `time` (0 = stop now). A voice already fading out only ever gets faster.
func _fade_out(v: Voice, time: float) -> void:
	if time <= 0.0:
		_kill(v)
	elif not v.stopping or v.p * (1.0 / time) > v.rate:
		_fade(v, 0.0, time / maxf(v.p, 0.001) if v.stopping else time)  # rate = p / time: done in `time`


func _kill(v: Voice) -> void:
	if v in voices:
		voices.erase(v)
	v.stopping = true
	if is_instance_valid(v.player):
		v.player.stop()
		v.player.queue_free()


func _voice(id: String) -> Voice:
	for i in range(voices.size() - 1, -1, -1):
		if voices[i].id == id:
			return voices[i]
	return null


func _room_voice(id: String) -> Voice:
	for i in range(voices.size() - 1, -1, -1):
		if voices[i].room and voices[i].id == id:
			return voices[i]
	return null


func _apply(v: Voice) -> void:
	var g := sin(clampf(v.p, 0.0, 1.0) * PI / 2.0)
	var db := SILENT_DB if g <= 0.0001 else linear_to_db(g)
	v.player.volume_db = maxf(SILENT_DB, BASE_DB + db + pause_duck + (lamp_duck if v.room else 0.0))


func _pause_open() -> bool:
	var pm := get_node_or_null("/root/PauseMenu")
	var sm := get_node_or_null("/root/SettingsMenu")
	return pm != null and int(pm.get("state")) != 0 and not (sm != null and sm.get("is_open") == true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_us) / 1000000.0, 0.1)
	_last_us = now
	if not manual:
		step(dt)


## One tick of the fades and ducks (`dt` real seconds). Public so tests can drive it.
func step(dt: float) -> void:
	var pause_target := PAUSE_DUCK_DB if _pause_open() else 0.0
	pause_duck = move_toward(pause_duck, pause_target, absf(PAUSE_DUCK_DB) / PAUSE_TIME * dt)
	var lamp_rate := absf(LAMP_DUCK_DB) / (LAMP_ATTACK if _lamp_target < lamp_duck else LAMP_RELEASE)
	lamp_duck = move_toward(lamp_duck, _lamp_target, lamp_rate * dt)
	for v in voices.duplicate():
		if v.rate > 0.0:
			v.p = move_toward(v.p, v.target, v.rate * dt)
		if v.stopping and v.p <= 0.0:
			_kill(v)
			continue
		_apply(v)
