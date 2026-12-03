extends Node
## Background ambience (autoload "Ambience"): one looping bed at a time on the SFX bus. Rooms name their
## bed (Room.ambience, "" = silence); a change steps the old one out and the new one in (6 steps), so a
## door never cuts the sound. Also plays one-shot sounds that must survive a scene change (sfx()).

const STEPS := 6
const STEP_TIME := 0.08

var current := ""
var played := {}  # one-shot name -> times played this run (the flow test checks the fights are not silent)
var _player: AudioStreamPlayer
var _target_db := 0.0
var _busy := false
var _want := ""
var _want_db := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.bus = &"SFX"
	add_child(_player)
	get_tree().node_added.connect(_on_node_added)


## Every fight gets its sounds: a CombatSfx listener on each CombatArena (see scripts/combat_sfx.gd).
func _on_node_added(node: Node) -> void:
	if node is CombatArena:
		node.add_child.call_deferred(CombatSfx.new())


## Switches to the bed at `path` ("" = silence) at `db`.
func play(path: String, db := -6.0) -> void:
	_want = path
	_want_db = db
	if not _busy:
		_run()


func _run() -> void:
	_busy = true
	while _want != current:
		var next := _want
		var db := _want_db
		if _player.playing:
			var from := _player.volume_db
			for i in range(1, STEPS + 1):
				await get_tree().create_timer(STEP_TIME, true, false, true).timeout
				_player.volume_db = lerpf(from, -40.0, float(i) / STEPS)
			_player.stop()
		current = next
		if next != "" and ResourceLoader.exists(next):
			var stream: AudioStream = load(next)
			if stream is AudioStreamOggVorbis:
				stream.loop = true
			_player.stream = stream
			_player.volume_db = -40.0
			_player.play()
			for i in range(1, STEPS + 1):
				await get_tree().create_timer(STEP_TIME, true, false, true).timeout
				_player.volume_db = lerpf(-40.0, db, float(i) / STEPS)
	_busy = false


## A one-shot on the SFX bus that keeps playing through a room change. Missing files are skipped.
## Each call gets its own player, so a sound is never cut off by the next one (ring ticks, hits).
## `from`: seconds into the file to start at (the boss's quick re-assemble uses the end of its long sound).
func sfx(path: String, db := 0.0, pitch_lo := 1.0, pitch_hi := 1.0, from := 0.0) -> void:
	if not ResourceLoader.exists(path):
		return
	played[path.get_file().get_basename()] = int(played.get(path.get_file().get_basename(), 0)) + 1
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = db
	if pitch_hi > pitch_lo:
		p.pitch_scale = randf_range(pitch_lo, pitch_hi)  # a small random pitch so repeats do not sound stamped
	elif pitch_lo != 1.0:
		p.pitch_scale = pitch_lo
	p.bus = &"SFX"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play(from)
