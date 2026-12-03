class_name CombatItem
extends RefCounted
## Base for Inky's starter items (prototype 1: the Nib and the Hardcover; the book is not in scope).
## The item decides what J, K and L do and which pose Inky shows; CombatComponent runs the rules.

var id := ""
var cfg: Dictionary
var comp: CombatComponent


func setup(c: CombatComponent) -> void:
	comp = c
	cfg = CombatTuning.item(id)


func drop() -> void:
	pass


func tick() -> void:
	pass


## Return true if the press was used (it leaves the buffer).
func j_press() -> bool:
	return false


func k_press() -> bool:
	return false  # false = normal block


func l_press() -> bool:
	return false


func tick_throw_state(_f: int) -> void:
	pass


func throw_recovering(_f: int) -> bool:
	return false


## [anim, frame] for InkyHkm, or [] for normal locomotion.
func pose() -> Array:
	return []


## A key for CombatVisuals: which body frame, item frame and hand position to show.
func visual_pose() -> String:
	return "carry"
