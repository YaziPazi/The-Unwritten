extends Node
## Story state (autoload "Story"): the persistent world flags of the first mission, the dialogue data and
## the big flow steps (film -> roof -> loft, the demo's end card). Flags are saved with the game
## (SaveGame puts them under "flags" in user://save.json).
## Flag list and who sets what: /home/claude/studio/status/integrator.md and HANDOFF.md "Story flags".

signal flag_changed(name: String, value: Variant)
signal lamp_rested  # a reading lamp was used (combat refills Inky's drops)

const DIALOGUE_PATH := "res://data/dialogue_first15.json"
const FILM := "res://scenes/opening_film.tscn"
const END_CARD := "res://scenes/end_card.tscn"
## Flags an old save (made before the story flags existed) is given: the opening is over.
const LEGACY_FLAGS := {"film_seen": true, "page_fetched": true, "roof_done": true, "met_librarian": true,
		"opening_done": true, "met_bartender": true, "met_shroomy": true, "library_door_used": true,
		"bar_hint_seen": true, "starter_intro_seen": false}

var flags := {}
var _data := {}


func _ready() -> void:
	var f := FileAccess.open(DIALOGUE_PATH, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_data = d


func get_flag(name: String, default: Variant = false) -> Variant:
	return flags.get(name, default)


func has_flag(name: String) -> bool:
	var v = flags.get(name, false)
	if v is bool:
		return v
	if v is String:
		return v != ""
	return v != null


func set_flag(name: String, value: Variant = true) -> void:
	if flags.has(name) and typeof(flags[name]) == typeof(value) and flags[name] == value:
		return
	flags[name] = value
	flag_changed.emit(name, value)


func new_game() -> void:
	flags = {}
	flag_changed.emit("", null)


## Flags for SaveGame (a copy).
func save_data() -> Dictionary:
	return flags.duplicate(true)


## From a save: `data` is the save's "flags" (null for a save made before flags existed).
func load_data(data: Variant) -> void:
	flags = (data as Dictionary).duplicate(true) if data is Dictionary else LEGACY_FLAGS.duplicate()
	flag_changed.emit("", null)


# --- Dialogue data ------------------------------------------------------------------------------

## A talk from the dialogue file, ready for Talk.start(). An unknown id gives a visible TODO line
## rather than nothing.
func dialogue(id: String) -> Array:
	var talks: Dictionary = _data.get("talks", {})
	if not talks.has(id):
		push_warning("Story.dialogue: no talk '%s'" % id)
		return [{"speaker": "", "text": "TODO: missing talk %s" % id}]
	var out := []
	for l in talks[id]:
		out.append((l as Dictionary).duplicate())
	return out


## The option texts of a prompt (dialogue file "prompts").
func prompt_options(id: String) -> Array:
	return _data.get("prompts", {}).get(id, {}).get("options", ["yes", "no"])


func has_dialogue(id: String) -> bool:
	return _data.get("talks", {}).has(id)


func bark(id: String) -> Dictionary:
	return _data.get("barks", {}).get(id, {"speaker": "", "text": ""})


func card(id: String) -> Dictionary:
	return _data.get("cards", {}).get(id, {})


func captions() -> Dictionary:
	return _data.get("captions", {})


## Plays a talk and waits for it to close.
func say(id: String) -> void:
	await play(dialogue(id))


## Plays a talk whose lines may carry "after": "<event>": the talk is split after each such line, the
## matching handler in `events` (event name -> Callable, may await) runs with the box closed and input
## locked (Talk is not active, so rooms check `Story.event_running`), then the talk goes on.
func say_events(id: String, events: Dictionary) -> void:
	var lines := dialogue(id)
	var chunk := []
	for l in lines:
		chunk.append(l)
		var ev: String = l.get("after", "")
		if ev != "":
			await play(chunk)
			chunk = []
			event_running = true
			if events.has(ev):
				await events[ev].call()
			event_running = false
	await play(chunk)


var event_running := false


func play(lines: Array) -> void:
	if Talk.active or lines.is_empty():
		return
	Talk.start(lines)
	await Talk.finished


# --- Flow ----------------------------------------------------------------------------------------

## Title > New Game.
func start_new_game() -> void:
	new_game()
	if ResourceLoader.exists(FILM):
		SceneManager.goto_scene(FILM)
	else:
		film_finished(true)


## The film calls this once, when it ends or is skipped.
func film_finished(skipped: bool) -> void:
	set_flag("film_seen")
	set_flag("film_skipped", skipped)
	SceneManager.goto("moon_roof", "start")


## The roof calls this when Inky drops through the skylight.
func roof_done() -> void:
	set_flag("roof_done")
	SceneManager.goto("loft", "from_roof")


## The end of the first mission: the "to be continued" card.
func end_demo() -> void:
	set_flag("mission1_done")
	SceneManager.goto_scene(END_CARD)


# --- Checkpoints -----------------------------------------------------------------------------------

## Where Inky comes back after a defeat: the room he last entered (set by the region rooms) or the last
## reading lamp he used. Saved with the flags.
func set_checkpoint(room: String, spawn: String) -> void:
	flags["checkpoint"] = {"room": room, "spawn": spawn}


## Combat calls this when Inky runs out of drops: fade to the checkpoint, drops refilled (lamp_rested).
func respawn() -> void:
	var cp: Dictionary = flags.get("checkpoint", {"room": "library", "spawn": "from_region1"})
	await SceneManager.goto(str(cp.get("room", "library")), str(cp.get("spawn", "")))
	lamp_rested.emit()


## A bark from the dialogue file floating over a native point of `room` (no box, no control loss).
func bark_at(room: Node, id: String, at: Vector2) -> Bark:
	var b := Bark.new(str(bark(id).get("text", "")), at)
	room.add_child(b)
	return b
