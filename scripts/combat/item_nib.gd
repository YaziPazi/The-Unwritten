class_name ItemNib
extends CombatItem
## The Nib (pen-rapier): J1 / J2 thrust string, deflect window 8 f, guard x1.5, +20 ink per deflect,
## riposte on L inside the opening (and up to 6 f after it), straight from a held K too.
## En garde, J3 and the air thrust are 1b.


func _init() -> void:
	id = "nib"


func j_press() -> bool:
	var c := comp
	match c.state:
		CombatComponent.State.FREE, CombatComponent.State.BLOCK:
			var next := "j2" if c.string_last == "j1" and c.string_idle <= int(c.T["string_reset_f"]) else "j1"
			c.start_move(next)
			return true
		CombatComponent.State.ATTACK:
			if c.move_id == "j1":
				if c.state_f < int(cfg["string_buffer_from_f"]):
					return true  # too early in J1: the press is dropped, not buffered
				if c.state_f >= int(cfg["string_earliest_f"]):
					c.start_move("j2")
					return true
	return false  # stays in the buffer


func l_press() -> bool:
	var c := comp
	if not c.l_counts():
		return false  # En garde is 1b. Outside the opening L waits in the buffer (8 f), so an L
		# pressed just before a deflect, or during its hitstop, still ripostes.
	var ok := c.free_or_blocking() or (c.state == CombatComponent.State.ATTACK and c.phase() == "recovery")
	if not ok:
		return false
	c.consume_opening()
	c.start_move("riposte", CombatComponent.State.RIPOSTE)
	return true


## The HKM frame to hold underneath: none, the combat sheet frames are shown by InkyCombatVisuals.
func pose() -> Array:
	return []


func visual_pose() -> String:
	var c := comp
	match c.state:
		CombatComponent.State.ATTACK:
			match c.phase():
				"startup": return "nib_windup"
				"active": return "nib_thrust"
				_: return "nib_thrust" if c.recovery_f() <= 4 else "nib_follow"
		CombatComponent.State.RIPOSTE:
			match c.phase():
				"startup": return "riposte_windup"
				"active": return "riposte_thrust"
				_: return "riposte_thrust" if c.recovery_f() <= 6 else "nib_follow"
		CombatComponent.State.BLOCK:
			return "nib_guard"
		CombatComponent.State.HITSTUN:
			return "hurt"
		CombatComponent.State.GUARD_BREAK:
			return "guard_break"
	return "carry"
