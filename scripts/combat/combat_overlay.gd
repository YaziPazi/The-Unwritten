class_name CombatOverlay
extends CanvasLayer
## Screen-space beats for combat rooms, all stepped (no smooth tweens): letterbox bars that close in 3 px
## steps ("bars mean watch"), a name card under the top bar, and a banner (BOOK RECOVERED) in the UI font.
## The Integrator's Banner script is used for cards when it exists, so the game has one banner look.

const BAR := Color8(0x06, 0x04, 0x09)
const TEXT := Color8(0xf6, 0xeb, 0xc9)
const GOLD := Color8(0xff, 0xe9, 0xa6)
const BAR_MAX := 30  # 320x240 UI px

var bar := 0  # current bar height, UI px
var _target := 0
var _card := ""
var _card_y := 150.0
var _card_step := 0  # 0..4 (stepped in / out)
var _ui: Node2D
var _acc := 0.0
var veil := 0  # 0..4: the screen dims in steps (Inky is down)


func _ready() -> void:
	layer = 25
	_ui = Node2D.new()
	_ui.scale = Vector2(2, 2)
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ui)
	_ui.draw.connect(_draw_ui)


func bars(on: bool) -> void:
	_target = BAR_MAX if on else 0


func bars_done() -> bool:
	return bar == _target


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 / 30.0:
		return
	_acc = 0.0
	if bar != _target:
		bar += 3 * signi(_target - bar)
		_ui.queue_redraw()


## A line of lettering held for `seconds` (stepped in and out); await it.
func card(text: String, seconds: float, y := 150.0) -> void:
	var banner_path := "res://scripts/banner.gd"
	if ResourceLoader.exists(banner_path):
		var b = load(banner_path).show_on(get_parent(), text, seconds, y)
		await b.done
		return
	_card = text
	_card_y = y
	for i in range(1, 5):
		_card_step = i
		_ui.queue_redraw()
		await get_tree().create_timer(0.05).timeout
	await get_tree().create_timer(seconds).timeout
	for i in range(3, -1, -1):
		_card_step = i
		_ui.queue_redraw()
		await get_tree().create_timer(0.05).timeout
	_card = ""
	_ui.queue_redraw()


## The defeat beat: the room dims in four steps (stepped, no smooth fade).
func dim_out() -> void:
	for i in range(1, 5):
		veil = i
		_ui.queue_redraw()
		await get_tree().create_timer(0.12).timeout


func _draw_ui() -> void:
	if veil > 0:
		_ui.draw_rect(Rect2(0, 0, 320, 240), Color(BAR, veil * 0.22))
	if bar > 0:
		_ui.draw_rect(Rect2(0, 0, 320, bar), BAR)
		_ui.draw_rect(Rect2(0, 240 - bar, 320, bar), BAR)
	if _card != "" and _card_step > 0:
		# a dark band that opens in 4 steps, thin gold rules, the lettering at 2x UI (4x screen)
		var h := 6.0 * _card_step
		var cy := _card_y + 12.0
		_ui.draw_rect(Rect2(0, cy - h, 320, h * 2), BAR)
		_ui.draw_rect(Rect2(0, cy - h, 320, 1), GOLD)
		_ui.draw_rect(Rect2(0, cy + h - 1, 320, 1), GOLD)
		if _card_step == 4:
			_ui.draw_set_transform(Vector2(0, 0), 0.0, Vector2(2, 2))
			CombatText.draw_centered(_ui, 80.0, cy / 2.0 - 3.0, _card, TEXT, Color(0, 0, 0, 0))
			_ui.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
