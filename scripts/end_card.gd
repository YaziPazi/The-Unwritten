extends Node2D
## The end of the first mission: the title, "to be continued...", "Thank you for playing." on black,
## stepped in one after another (text from the dialogue file, cards.end). After a moment any confirm,
## interact or pause press goes back to the title screen. The credit line is left out until Yazzy
## confirms it.

const TITLE := "res://scenes/title_screen.tscn"
const TEXT := Color("f2e6c8")
const GOLD := Color("e8c66a")
const DIM := Color("8a7f9a")
const STEPS := 6
const READY_AFTER := 4.5

var _card := {}
var _t := 0.0
var _leaving := false


func _ready() -> void:
	scale = Vector2(2, 2)
	_card = Story.card("end")
	Story.set_flag("demo_end_seen")


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _t < READY_AFTER or SceneManager.busy or event.is_echo():
		return
	for a in ["interact", "ui_accept", "pause", "jump"]:
		if InputMap.has_action(a) and event.is_action_pressed(a):
			_leaving = true
			SceneManager.goto_scene(TITLE)
			return


## Alpha of something that starts stepping in at `from` seconds.
func _a(from: float) -> float:
	return clampf(floorf((_t - from) / 0.08), 0.0, STEPS) / STEPS


func _centre(text: String, y: float, colour: Color, zoom := 1) -> void:
	var w := PixelText.width(PixelText.smart(text)) * zoom
	draw_set_transform(Vector2(floorf((320 - w) / 2.0), y), 0.0, Vector2(zoom, zoom))
	PixelText.draw(self, Vector2.ZERO, text, colour)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), Color("07050b"))
	_centre(str(_card.get("title", "THE UNWRITTEN")), 84, Color(TEXT, _a(0.6)), 2)
	draw_rect(Rect2(120, 108, 80, 1), Color(GOLD, 0.7 * _a(1.2)))
	_centre(str(_card.get("line", "to be continued...")), 118, Color(GOLD, _a(1.8)))
	_centre(str(_card.get("small", "Thank you for playing.")), 150, Color(TEXT, _a(3.0)))
	if _t >= READY_AFTER and int(_t * 2.0) % 2 == 0:
		_centre("press F", 214, DIM)
