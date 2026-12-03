class_name CombatDebug
extends Node2D
## Prototype debug overlay (design v2, 5.4): H draws the boxes (hit red, hurt green, guard cream,
## deflect window gold while open); the readout shows frames since the last K press, the last defence
## result (DEFLECT / BLOCK EARLY n / LATE n), the current deflect window after the spam shrink, ink,
## Dog-Ear's state and the keys. Debug-only text uses Godot's built-in fallback font.

var room: Node
var _label: Label
var _note := ""
var _note_t := 0


func _ready() -> void:
	z_index = 90
	var layer := CanvasLayer.new()
	layer.layer = 21
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(8, 52)
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_color", Color(0.8, 0.78, 0.74))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0))
	layer.add_child(_label)


func flash_note(t: String) -> void:
	_note = t
	_note_t = 120


func refresh() -> void:
	queue_redraw()
	var c: CombatComponent = room.comp
	var e: Node = null
	for x in room.enemies:
		if is_instance_valid(x):
			e = x
	var lines := PackedStringArray()
	lines.append("%s  %s%s  K: %s f  window %d f%s" % [c.item.id.to_upper(), c.state_name(),
			(" " + c.move_id) if c.move_id != "" else "", str(c.since_k_press) if c.since_k_press < 999 else "-",
			c.window, "  spam %d" % c.spam if c.spam > 0 else ""])
	lines.append("last: %s  %s" % [c.last_result, c.last_detail])
	lines.append("ink %d  drops %d%s%s" % [int(c.ink), c.drops, "  OPENING %d" % c.opening_left if c.opening_left > 0 else "",
			"  hitstop %d" % c.freeze if c.freeze > 0 else ""])
	if e:
		lines.append("%s %s  hp %d  poise %d  d %d" % [e.get_script().get_global_name(), e.state_name(), e.hp, e.poise, int(e.distance())])
	else:
		lines.append("no enemy (R Dog-Ear, G Spitter, O the Overdue)")
	lines.append("1 Nib 2 Hardcover  R respawn  T slow%s  H boxes  B backdrop  F5 reload" % (" ON" if room.slow_mo else ""))
	if _note_t > 0:
		_note_t -= 1
		lines.append(_note)
	_label.text = "\n".join(lines)


func _draw() -> void:
	if not room.show_boxes:
		return
	var c: CombatComponent = room.comp
	_box(c.hurtbox(), Color(0.3, 0.9, 0.4))
	_box(c.attack_box(), Color(0.95, 0.25, 0.2))
	var g := c.guard_box()
	if g.has_area():
		_box(g, Color(1.0, 0.95, 0.8) if c.k_f > c.window else Color(1.0, 0.85, 0.3), c.k_f <= c.window)
	if c.item is ItemHardcover:
		_box(c.item.shield_box(), Color(0.95, 0.25, 0.2))
	for e in room.enemies:
		if is_instance_valid(e):
			_box(e.hurtbox(), Color(0.3, 0.9, 0.4))
			_box(e.attack_box(), Color(0.95, 0.25, 0.2))
	for sh in room.shots:
		if is_instance_valid(sh):
			_box(sh.box(), Color(0.95, 0.25, 0.2))


func _box(r: Rect2, col: Color, filled := false) -> void:
	if not r.has_area():
		return
	var s := Room.S
	var rr := Rect2(r.position * s, r.size * s)
	if filled:
		draw_rect(rr, Color(col, 0.3))
	draw_rect(rr, col, false, 1.0)
