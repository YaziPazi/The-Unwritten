class_name CombatHud
extends CanvasLayer
## Combat HUD placeholders at 2x UI scale (design v2, 5.1): 5 drops, the ink meter, the Hardcover's
## cooldown icon (8 steps). Drawn on a CanvasLayer so it never shakes.

const UI := 2
const DROP_FULL := preload("res://art/combat/hud/drop_full.png")
const DROP_EMPTY := preload("res://art/combat/hud/drop_empty.png")
const COVER := preload("res://art/combat/hud/cover_icon.png")
const INK_FILL := Color8(0x36, 0x31, 0x4f)
const INK_LIT := Color8(0x68, 0x62, 0x7c)
const FRAME := Color8(0xaa, 0xa3, 0x9e)
const DARK := Color8(0x0c, 0x0a, 0x14)
const GOLD := Color8(0xff, 0xe9, 0xa6)

var room: Node
var origin := Vector2(6, 6)  # UI px; region rooms move it below the objective line
var _c: Node2D


func _ready() -> void:
	layer = 20
	_c = Node2D.new()
	_c.scale = Vector2(UI, UI)
	_c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_c.draw.connect(_draw_hud)
	add_child(_c)


func queue_redraw() -> void:
	if _c:
		_c.queue_redraw()


func _draw_hud() -> void:
	var comp: CombatComponent = room.comp
	var max_d := int(comp.T["drops"])
	for i in max_d:
		_c.draw_texture(DROP_FULL if i < comp.drops else DROP_EMPTY, origin + Vector2(i * 9, 0))
	# ink meter: 52 x 4 inside a 1 px frame
	var x := origin.x
	var y := origin.y + 12.0
	_c.draw_rect(Rect2(x - 1, y - 1, 54, 6), FRAME)
	_c.draw_rect(Rect2(x, y, 52, 4), DARK)
	var w := floorf(52.0 * comp.ink_frac())
	if w > 0:
		_c.draw_rect(Rect2(x, y, w, 4), INK_FILL)
		_c.draw_rect(Rect2(x, y, w, 1), INK_LIT)
	if comp.state == CombatComponent.State.GUARD_BREAK and (room.world_tick / 4) % 2 == 0:
		_c.draw_rect(Rect2(x - 1, y - 1, 54, 6), GOLD, false)
	if comp.item is ItemHardcover:
		var hc: ItemHardcover = comp.item
		var cp := origin + Vector2(58, 7)
		_c.draw_texture(COVER, cp)
		var total := roundi(float(hc.cfg["cooldown_s"]) * 60.0)
		var steps := ceili(8.0 * float(hc.cooldown) / float(total)) if hc.cooldown > 0 else 0
		if hc.shield != ItemHardcover.Shield.HAND and steps == 0:
			steps = 8
		# 8-step shutter over the icon (covers from the top)
		if steps > 0:
			_c.draw_rect(Rect2(cp.x, cp.y, 7, steps), Color(0.02, 0.016, 0.035, 0.75))
