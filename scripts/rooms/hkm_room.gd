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
