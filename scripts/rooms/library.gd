extends HkmRoom
## The library ground floor (art/rooms/library_v2/, HKM side view). See its FRAME.md. Layers back to
## front: library_bg.png, the Librarian, library_front.png (the desk), Inky.
## The square door on the left leads to the lobby (Up or F). At the ladder's bottom zone, Up makes Inky
## climb along climb_path_native; at the top the screen fades and the loft loads.
## The floating books are separate sprites that hover (scripts/floating_books.gd).

const LAYOUT: JSON = preload("res://art/rooms/library_v2/library_layout.json")
const DIR := "res://art/rooms/library_v2/"
# The old slice line (the desk talks now come from data/dialogue_first15.json); the playtest still measures it.
const LIBRARIAN_LINE := "Oh hello little Inky, here for a story?"
# The ladder's rungs, measured from library_bg: top edges at y 192, 185, ... 17 (every 7 native px).
const STARTER_SCENE := "res://scenes/starter/starter_choice.tscn"
const REGION_DOOR := [384, 150, 404, 199]  # the region-1 door's zone (native), right of the desk
const FIRST_RUNG_Y := 192.0
const RUNG_PITCH := 7.0
# The room's lights [x, y, glow radius, kind], found from the brightest warm pixels in the art (the layout
# has none): the chandelier's six candles, the two balcony sconces, a shelf candle, the balcony-end lamp,
# the lamp on the right, the desk lamp, the lamp and candle by the door and the lamp by the ladder.
# They glow (LampGlow) and set the side of the character rim.
const LIGHTS := [[265, 28, 6, "candle"], [284, 31, 6, "candle"], [259, 33, 6, "candle"], [271, 34, 6, "candle"],
		[290, 35, 6, "candle"], [278, 37, 6, "candle"], [33, 54, 8, "lamp"], [51, 61, 8, "lamp"],
		[209, 76, 5, "candle"], [235, 94, 6, "lamp"], [337, 144, 8, "lamp"], [300, 157, 10, "lamp"],
		[15, 159, 8, "lamp"], [49, 163, 6, "candle"], [118, 159, 8, "lamp"]]


var _librarian: LibrarianNpc
var _door: RegionDoor
var _last_pick := 0


func _build() -> void:
	room_id = "library"
	layout = LAYOUT.data.duplicate(true)
	# Arrivals: from the loft he stands clear of the ladder's zone (so Up does not send him straight back
	# up); from region 1 at its door; home with the book, in front of the desk.
	layout["spawns"]["from_loft"] = [162, 199]
	layout["spawns"]["from_region1"] = [392, 199]
	layout["spawns"]["desk_return"] = [268, 199]
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	for l in LIGHTS:
		lamps.append(Vector2(l[0], l[1]))
	add_layer(load(DIR + "library_bg.png"))
	add_child(FloatingBooks.new("library"))
	_librarian = LibrarianNpc.new()
	_librarian.room = self
	_librarian.setup(Vector2(layout["librarian"]["feet"][0], layout["librarian"]["feet"][1]))
	add_child(_librarian)
	add_layer(load(DIR + "library_front.png"))
	_door = RegionDoor.new(rect(REGION_DOOR), Story.has_flag("region1_door_open"))
	add_child(_door)
	add_inky(layout["floor_y"], layout["walk_x"])
	add_child(LampGlow.new(LIGHTS))


func _arrived() -> void:
	if arrived_at == "desk_return":
		_mission_return()
	elif arrived_at == "from_loft" and not Story.has_flag("met_librarian"):
		_librarian.glance()


func _on_up() -> void:
	if feet_in(layout["doors"]["to_lobby"]["rect"]):
		_leave()
	elif feet_in(layout["ladder"]["bottom_zone"]):
		if Story.has_flag("met_librarian"):
			_climb()
		else:
			Story.say("library_gate_ladder")
	elif feet_in(REGION_DOOR):
		_region_door()


func _on_interact() -> void:
	if feet_in(layout["doors"]["to_lobby"]["rect"]):
		_leave()
	elif feet_in(REGION_DOOR):
		_region_door()
	elif feet_in(layout["talk_zones"]["librarian"]):
		_desk()


func _leave() -> void:
	if not Story.has_flag("met_librarian"):
		Story.say("library_gate_door")
		return
	if not Story.has_flag("library_door_used"):
		Story.set_flag("library_door_used")
		await Story.say("library_door_first_after_talk")
	var door: Dictionary = layout["doors"]["to_lobby"]
	SceneManager.goto(door["target"], door["spawn"])


## The door to the first region, on the right past the desk: shut (and unseen) until Inky has a starter item.
func _region_door() -> void:
	if not Story.has_flag("region1_door_open"):
		return  # no door there yet
	Story.set_flag("r1_entered")
	SceneManager.goto(first_region_room(), "from_west")


## The forest edge: the first room in data/region1_rooms.json (the combat build's region rooms).
static func first_region_room() -> String:
	if FileAccess.file_exists("res://data/region1_rooms.json"):
		var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/region1_rooms.json"))
		if cfg is Dictionary:
			for k in cfg:
				if not str(k).begins_with("_") and SceneManager.ROOMS.has(k):
					return k
	return "region1_forest"


func _desk() -> void:
	if not Story.has_flag("met_librarian"):
		await Story.say_events("desk_first", {"size_beat": _size_beat})
		Story.set_flag("met_librarian")
	elif not Story.has_flag("met_bartender"):
		Story.say("desk_before_lobby")
	elif not Story.has_flag("starter_item"):
		await _starter()
	elif not Story.has_flag("mission1_book"):
		if Story.has_flag("desk_after_starter_seen") and not Story.has_flag("starter_book_more_seen"):
			Story.set_flag("starter_book_more_seen")
			Story.say("starter_book_more")
		else:
			Story.set_flag("desk_after_starter_seen")
			Story.say("desk_after_starter")
	else:
		_mission_return()


## D6d trails off ("I'd fetch them, but I'm a bit..."): the Librarian looks up at the shelves and the
## room is quiet for a moment before they go on.
func _size_beat() -> void:
	_librarian.glance()
	await get_tree().create_timer(1.1).timeout


## The starter choice. The combat build's scene (scenes/starter/starter_choice.tscn: begin(room), signal
## chosen(item)) runs if it exists; until then a plain talk-box chooser stands in (PLACEHOLDER: no
## stands, no goose, no try-out; the book is greyed out as "not ready yet").
func _starter() -> void:
	var item := ""
	if ResourceLoader.exists(STARTER_SCENE):
		cutscene = true
		var chooser: Node = load(STARTER_SCENE).instantiate()
		add_child(chooser)
		chooser.begin(self)
		item = await chooser.chosen
		Ambience.sfx("res://audio/sfx/combat/ui_choice_confirm.ogg", -4.0)
		chooser.queue_free()
		cutscene = false
	else:
		if not Story.has_flag("starter_intro_seen"):
			Story.set_flag("starter_intro_seen")
			await Story.say("starter_intro")
		item = await _placeholder_choice()
		if item == "":
			return
		await Story.say("starter_chosen_" + item)
	Story.set_flag("starter_item", item)
	Story.set_flag("mission1_given")
	Story.set_flag("region1_door_open")
	_door.open()


func _placeholder_choice() -> String:
	while true:
		await Story.play([{"speaker": "", "text": "Three things lie on the desk: a pen, a hard cover and a book.",
				"prompt_options": ["the pen", "the cover", "the book", "not yet"]}])
		match Talk.choice:
			0, 1:
				_last_pick = Talk.choice
				await Story.play(Story.dialogue("starter_confirm"))
				if Talk.choice == 0:
					return ["nib", "hardcover"][_last_pick]
			2:
				await Story.play([Story.bark("BK-book-grey")])
			_:
				return ""
	return ""


## The first mission's end: Inky is back at the desk with the book. Then the end card.
func _mission_return() -> void:
	cutscene = true
	await faded_in()
	_librarian.glance()
	await get_tree().create_timer(0.5).timeout
	cutscene = false
	await Story.say("mission_return_desk")
	Story.end_demo()


func _climb() -> void:
	if inky.climbing:
		return
	var ladder: Dictionary = layout["ladder"]
	var path: Array = ladder["climb_path_native"]
	var bottom := Vector2(path[0][0], path[0][1])
	var top := Vector2(path[path.size() - 1][0], path[path.size() - 1][1])
	# One foothold per rung, on the ladder's centreline (the climb path), x snapped per rung so the
	# lean never makes him jitter sideways.
	var rungs: Array[Vector2] = []
	var y := FIRST_RUNG_Y
	while y > top.y:
		var x := bottom.x + (y - bottom.y) * (top.x - bottom.x) / (top.y - bottom.y)
		rungs.append(Vector2(roundf(x), y))
		y -= RUNG_PITCH
	rungs.append(top)
	inky.place(bottom)
	await inky.climb(rungs)
	SceneManager.goto(ladder["target"], ladder["spawn"])


func input_blocked() -> bool:
	return super() or (inky != null and inky.climbing)
