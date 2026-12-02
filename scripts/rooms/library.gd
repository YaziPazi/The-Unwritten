extends HkmRoom
## The library ground floor (art/rooms/library_v2/, HKM side view). See its FRAME.md. Layers back to
## front: library_bg.png, the Librarian, library_front.png (the desk), Inky.
## The square door on the left leads to the lobby (Up or F). At the ladder's bottom zone, Up makes Inky
## climb along climb_path_native; at the top the screen fades and the loft loads.
## The floating books are separate sprites that hover (scripts/floating_books.gd).

const LAYOUT: JSON = preload("res://art/rooms/library_v2/library_layout.json")
const DIR := "res://art/rooms/library_v2/"
const LIBRARIAN_LINE := "Oh hello little Inky, here for a story?"
# The ladder's rungs, measured from library_bg: top edges at y 192, 185, ... 17 (every 7 native px).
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


func _build() -> void:
	room_id = "library"
	layout = LAYOUT.data
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	for l in LIGHTS:
		lamps.append(Vector2(l[0], l[1]))
	add_layer(load(DIR + "library_bg.png"))
	add_child(FloatingBooks.new("library"))
	var librarian := LibrarianNpc.new()
	librarian.room = self
	librarian.setup(Vector2(layout["librarian"]["feet"][0], layout["librarian"]["feet"][1]))
	add_child(librarian)
	add_layer(load(DIR + "library_front.png"))
	add_inky(layout["floor_y"], layout["walk_x"])
	add_child(LampGlow.new(LIGHTS))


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
