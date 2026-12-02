extends HkmRoom
## The library ground floor (art/rooms/library_v2/, HKM side view). See its FRAME.md. Layers back to
## front: library_bg.png, the Librarian, library_front.png (the desk), Inky.
## The square door on the left leads to the lobby (Up or F). At the ladder's bottom zone, Up makes Inky
## climb along climb_path_native; at the top the screen fades and the loft loads.
## The floating books are separate sprites that hover (scripts/floating_books.gd).

const LAYOUT: JSON = preload("res://art/rooms/library_v2/library_layout.json")
const DIR := "res://art/rooms/library_v2/"
const LIBRARIAN_LINE := "Oh hello little Inky, here for a story?"
# Lamps for the character rim, estimated from the art (the layout has none): the chandelier, the
# balcony sconces, the two lamps by the door, the lamp between the shelves and the desk lamp.
const LAMPS := [Vector2(275, 40), Vector2(30, 60), Vector2(48, 62), Vector2(15, 158), Vector2(48, 158),
		Vector2(120, 155), Vector2(300, 152)]


func _build() -> void:
	room_id = "library"
	layout = LAYOUT.data
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	lamps.assign(LAMPS)
	add_layer(load(DIR + "library_bg.png"))
	add_child(FloatingBooks.new("library"))
	var librarian := LibrarianNpc.new()
	librarian.room = self
	librarian.setup(Vector2(layout["librarian"]["feet"][0], layout["librarian"]["feet"][1]))
	add_child(librarian)
	add_layer(load(DIR + "library_front.png"))
	add_inky(layout["floor_y"], layout["walk_x"])


func _on_up() -> void:
	if feet_in(layout["doors"]["to_lobby"]["rect"]):
		_leave()
	elif feet_in(layout["ladder"]["bottom_zone"]):
		_climb()


func _on_interact() -> void:
	if feet_in(layout["doors"]["to_lobby"]["rect"]):
		_leave()
	elif feet_in(layout["talk_zones"]["librarian"]):
		talk_line("librarian", LIBRARIAN_LINE)


func _leave() -> void:
	var door: Dictionary = layout["doors"]["to_lobby"]
	SceneManager.goto(door["target"], door["spawn"])


func _climb() -> void:
	if inky.climbing:
		return
	var ladder: Dictionary = layout["ladder"]
	var path: Array[Vector2] = [inky.feet]
	for p in ladder["climb_path_native"]:
		path.append(Vector2(p[0], p[1]))
	await inky.climb(path)
	SceneManager.goto(ladder["target"], ladder["spawn"])


func input_blocked() -> bool:
	return super() or (inky != null and inky.climbing)
