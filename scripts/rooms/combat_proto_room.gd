class_name CombatProtoRoom
extends HkmRoom
## Combat prototype 1 test room (design v2, 5.1): one screen, 213x160 native, floor y 140, walls x 4 / 209,
## a 48 px ledge at x 140-188, 40 px up. Inky (x 30) vs Dog-Ear (x 160). The fight itself is a CombatArena.
## Debug: 1 / 2 switch item (Nib / Hardcover; 3 = book, not built), R respawn Dog-Ear (folded, step 2),
## Shift+R from asleep, G spawn a Spitter, O spawn the Overdue, T slow motion 0.25x, H boxes, F5 reload
## tuning, B library backdrop (readability check). Esc / Start pause (P is next to L, so it doesn't pause).

const BG := Color8(0x06, 0x04, 0x09)
const FLOOR := Color8(0x16, 0x09, 0x0a)
const FLOOR_Y := 140.0
const LIB_BG := preload("res://art/rooms/library_v2/library_bg_native_410x230.png")

var arena: CombatArena
var wall_min := 4.0
var wall_max := 209.0
# Shortcuts into the arena (tests and tools use these).
var events: CombatEvents
var comp: CombatComponent
var fx: CombatFx
var visuals: InkyCombatVisuals
var enemies: Array:
	get: return arena.enemies
var world_tick: int:
	get: return arena.world_tick
var auto_step: bool:
	get: return arena.auto_step
	set(v): arena.auto_step = v
var show_boxes: bool:
	get: return arena.show_boxes
	set(v): arena.show_boxes = v
var screen_shake: bool:
	get: return arena.screen_shake
	set(v): arena.screen_shake = v
var slow_mo: bool:
	get: return arena.slow_mo
	set(v): arena.slow_mo = v
var _backdrop: Sprite2D


func _build() -> void:
	room_id = "combat_proto"
	mode = "hkm"
	size_native = Vector2(213, 160)
	layout = {"spawns": {"start": [30, FLOOR_Y]}}
	var bg := _RoomDraw.new()
	add_child(bg)
	_backdrop = Sprite2D.new()
	_backdrop.texture = LIB_BG
	_backdrop.centered = false
	_backdrop.region_enabled = true
	_backdrop.region_rect = Rect2(150, 70, 213, 160)  # the library's ground floor around the desk
	_backdrop.scale = Vector2(S, S)
	_backdrop.visible = false
	_backdrop.z_index = -5
	add_child(_backdrop)
	add_inky(FLOOR_Y, [wall_min + 5.0, wall_max - 5.0])
	inky.platforms = [Rect2(140, 100, 48, 1)]
	arena = CombatArena.new()
	add_child(arena)
	arena.setup(self, _start_item(), FLOOR_Y, wall_min, wall_max)
	arena.add_debug()
	events = arena.events
	comp = arena.comp
	fx = arena.fx
	visuals = arena.visuals
	arena.arm_glyph("j")
	spawn_dog_ear(1)


func _start_item() -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--hardcover":
			return "hardcover"
	return "nib"


## One Dog-Ear at a time in the test room (R): the old one is removed.
func spawn_dog_ear(step := 2, x := -1.0, variant := "") -> DogEar:
	arena.remove_enemies()
	arena.clear_shots()
	var d := arena.spawn_dog_ear(step, x, variant)
	d.teaches = true
	return d


func step_world() -> void:
	arena.step_world()


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked() or not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	match event.physical_keycode:
		KEY_1:
			comp.set_item("nib")
		KEY_2:
			comp.set_item("hardcover")
		KEY_3:
			arena.debug.flash_note("the book isn't built (not ready yet)")
		KEY_R:
			spawn_dog_ear(1 if event.shift_pressed else 2)
		KEY_G:
			spawn_dog_ear(3, 170.0, "spitter")
		KEY_O:
			arena.remove_enemies()
			arena.clear_shots()
			var o := Overdue.new()
			o.setup(arena, 150.0)
			arena.add_enemy(o)
			o.wake(true)
		KEY_T:
			slow_mo = not slow_mo
		KEY_H:
			show_boxes = not show_boxes
		KEY_B:
			_backdrop.visible = not _backdrop.visible
		KEY_F5:
			CombatTuning.reload()
			comp.reload_tuning()
			arena.debug.flash_note("tuning reloaded")


## P sits next to L, so in combat rooms only Esc / Start pause (design 2.3). Asked by PauseMenu.
func pause_event_allowed(event: InputEvent) -> bool:
	return not (event is InputEventKey and event.physical_keycode == KEY_P)


## Debug room: never written to the save slot (it would replace a real save).
func can_save() -> bool:
	return false


class _RoomDraw:
	extends Node2D

	func _ready() -> void:
		z_index = -10

	func _draw() -> void:
		var s := Room.S
		draw_rect(Rect2(0, 0, 213 * s, 160 * s), BG)
		draw_rect(Rect2(0, FLOOR_Y * s, 213 * s, (160 - FLOOR_Y) * s), FLOOR)
		draw_rect(Rect2(0, 0, 4 * s, 160 * s), FLOOR)
		draw_rect(Rect2(209 * s, 0, 4 * s, 160 * s), FLOOR)
		draw_rect(Rect2(140 * s, 100 * s, 48 * s, 3 * s), FLOOR)
