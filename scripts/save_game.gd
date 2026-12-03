extends Node
## Minimal local save (autoload "SaveGame"): remembers the room, its movement mode and Inky's feet
## position (native px) in user://save.json, plus the story flags (Story) under 'flags'.

const PATH := "user://save.json"


## Saves the current room. Returns false if there is nothing to save or the write failed.
func save_current() -> bool:
	var room := get_tree().current_scene
	if room == null or not room.has_method("get_save_data"):
		return false
	if room.has_method("can_save") and not room.can_save():
		return false  # the opening (film, roof) and debug rooms
	if not Story.has_flag("opening_done"):
		return false  # opening script v3: "Not saved" until opening_done
	var data: Dictionary = room.get_save_data()
	data["flags"] = Story.save_data()
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return file.get_error() == OK


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


## Loads the save and goes to its room. Returns false if there is no usable save.
func continue_game() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary or not SceneManager.ROOMS.has(str(data.get("room", ""))):
		return false
	Story.load_data(data.get("flags"))
	SceneManager.goto_position(data["room"], Vector2(data.get("x", 0.0), data.get("y", 0.0)))
	return true
