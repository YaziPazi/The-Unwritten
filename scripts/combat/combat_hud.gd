class_name CombatHud
extends CanvasLayer
## Combat HUD placeholders at 2x UI scale (design v2, 5.1): 5 drops, the ink meter, the Hardcover's
## cooldown icon (8 steps). Drawn on a CanvasLayer so it never shakes.

const UI := 2
const DROP_FULL := preload("res://art/combat/hud/drop_full.png")
const DROP_EMPTY := preload("res://art/combat/hud/drop_empty.png")
const COVER := preload("res://art/combat/hud/cover_icon.png")
const PLATE := preload("res://art/combat/hud/hud_plate.png")  # a dark backing so the HUD reads over bright art
const INK_FILL := Color8(0x68, 0x62, 0x7c)
const INK_LIT := Color8(0xb6, 0xdc, 0xf6)
const INK_LOW := Color8(0xd8, 0xc0, 0x8a)
const FRAME := Color8(0xaa, 0xa3, 0x9e)
const DARK := Color8(0x0c, 0x0a, 0x14)
const GOLD := Color8(0xff, 0xe9, 0xa6)

var room: Node
var origin := Vector2(6, 6)  # UI px; region rooms move it below the objective line
var _c: Node2D
var _last_drops := 99
var _lost_at := -999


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
	if comp.drops < _last_drops:
		_lost_at = room.world_tick
	_last_drops = comp.drops
	_c.draw_texture(PLATE, origin + Vector2(-4, -3))
	for i in max_d:
		var full: bool = i < comp.drops
		# the drop just lost blinks for a moment before it empties
		if i == comp.drops and room.world_tick - _lost_at < 24 and ((room.world_tick - _lost_at) / 4) % 2 == 0:
			full = true
		_c.draw_texture(DROP_FULL if full else DROP_EMPTY, origin + Vector2(i * 9, 0))
	# ink meter: 52 x 4 inside a 1 px frame
	var x := origin.x
	var y := origin.y + 12.0
	_c.draw_rect(Rect2(x - 1, y - 1, 54, 6), FRAME)
	_c.draw_rect(Rect2(x, y, 52, 4), DARK)
	var w := floorf(52.0 * comp.ink_frac())
	if w > 0:
		var low: bool = comp.ink_frac() < 0.3 and (room.world_tick / 8) % 2 == 0  # low ink blinks
		_c.draw_rect(Rect2(x, y, w, 4), INK_LOW if low else INK_FILL)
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
