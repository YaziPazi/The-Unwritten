class_name SheetAnim
extends RefCounted
## Plays named animations from a sheet-anim JSON ({"animations": {name: {"sheet", "rects", "ms", "loop"}}})
## on a LitSprite. Stepped: frames change only on their ms marks. The sheets sit next to the JSON.

var done := false  # a one-shot has shown its last frame for its full time
var current := ""

var _anims := {}
var _sprite: LitSprite
var _frame := 0
var _t := 0.0


func _init(sprite: LitSprite, json_path: String) -> void:
	_sprite = sprite
	var dir := json_path.get_base_dir() + "/"
	var data: Dictionary = (load(json_path) as JSON).data
	for name in data["animations"]:
		var a: Dictionary = data["animations"][name]
		_anims[name] = {"tex": load(dir + str(a["sheet"])), "rects": a["rects"], "ms": a["ms"],
				"loop": a.get("loop", true)}


func has(name: String) -> bool:
	return _anims.has(name)


func play(name: String, restart := false) -> void:
	if not _anims.has(name) or (name == current and not restart):
		return
	current = name
	_frame = 0
	_t = 0.0
	done = false
	_show()


func advance(delta: float) -> void:
	if current == "" or done:
		return
	var a: Dictionary = _anims[current]
	_t += delta * 1000.0
	while _t >= float(a["ms"][_frame]):
		_t -= float(a["ms"][_frame])
		if _frame + 1 < a["ms"].size():
			_frame += 1
		elif a["loop"]:
			_frame = 0
		else:
			done = true
			return
		_show()


func _show() -> void:
	var a: Dictionary = _anims[current]
	var r: Array = a["rects"][_frame]
	_sprite.show_frame(a["tex"], Rect2(r[0], r[1], r[2], r[3]))
