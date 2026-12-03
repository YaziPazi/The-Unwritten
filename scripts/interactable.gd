class_name Interactable
extends Node2D
## A zone in a room (native px rect) that F / interact uses while Inky's feet are inside. Shows the F
## key hint above the zone while he stands in it. Subclasses override activate(). Children of a Room get
## input before the room itself, so a used press never reaches the room's own _on_interact.

var room: Room
var zone := Rect2()
var hint_at := Vector2.INF  # native point for the hint (default: the zone's top centre)
var enabled := true

var _hint: InputHint
var _busy := false


func _init(r: Rect2 = Rect2()) -> void:
	zone = r


func _ready() -> void:
	if room == null:
		room = get_parent() as Room
	_hint = InputHint.new()
	_hint.actions = [&"interact"]
	_hint.icon = InputHint.Icon.INTERACT
	_hint.delay = 0.35
	_hint.once = false
	_hint.armed = false
	var at := hint_at if hint_at != Vector2.INF else Vector2(zone.get_center().x, zone.position.y)
	_hint.position = at * Room.S
	add_child(_hint)


func inside() -> bool:
	if room == null or room.player == null:
		return false
	var f: Vector2 = room.player.feet
	return f.x >= zone.position.x and f.x <= zone.end.x and f.y >= zone.position.y and f.y <= zone.end.y


func _process(_delta: float) -> void:
	var on := enabled and not _busy and inside() and not room.input_blocked()
	if on != _hint.armed:
		_hint.armed = on


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or _busy or event.is_echo() or not event.is_action_pressed("interact"):
		return
	if room == null or room.input_blocked() or not inside():
		return
	get_viewport().set_input_as_handled()
	_busy = true
	await activate()
	_busy = false


func activate() -> void:
	pass
