class_name HkmRoom
extends Room
## Shared setup for the side-view rooms: one floor line and a walk range, Inky in HKM mode.

var inky: InkyHkm


func add_inky(floor_y: float, walk: Array) -> InkyHkm:
	inky = InkyHkm.new()
	inky.room = self
	inky.floor_y = floor_y
	inky.walk_min = walk[0]
	inky.walk_max = walk[1]
	add_child(inky)
	player = inky
	return inky


func talk_line(speaker: String, text: String) -> void:
	Talk.start([{"speaker": speaker, "text": text}])


## Walks Inky to native x `to_x` by script (input must be locked by the caller: `cutscene = true`).
func walk_inky_to(to_x: float, speed := 60.0) -> void:
	inky.scripted_move = signf(to_x - inky.feet.x)
	while absf(to_x - inky.feet.x) > 1.0 and signf(to_x - inky.feet.x) == inky.scripted_move:
		await get_tree().physics_frame
	inky.scripted_move = 0.0
