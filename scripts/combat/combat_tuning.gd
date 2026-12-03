class_name CombatTuning
extends RefCounted
## Loads data/combat_tuning.json once (every combat number lives there). reload() re-reads it
## (F5 in the test room). Read with CombatTuning.get_data()["inky"]["buffer_f"] or the helpers.

const PATH := "res://data/combat_tuning.json"

static var _data: Dictionary = {}


static func get_data() -> Dictionary:
	if _data.is_empty():
		reload()
	return _data


static func reload() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("combat_tuning.json missing")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_data = parsed


static func section(name: String) -> Dictionary:
	return get_data()[name]


static func item(id: String) -> Dictionary:
	return get_data()["items"][id]


static func hitstop(kind: String) -> int:
	return int(get_data()["hitstop"][kind])


## A [x, y, w, h] box from the JSON placed at `feet`, mirrored when `facing` is -1.
static func box(a: Array, feet: Vector2, facing: int) -> Rect2:
	var x: float = a[0]
	var w: float = a[2]
	if facing < 0:
		x = -x - w
	return Rect2(feet.x + x, feet.y + float(a[1]), w, float(a[3]))
