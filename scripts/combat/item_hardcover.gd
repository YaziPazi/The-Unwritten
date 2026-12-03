class_name ItemHardcover
extends CombatItem
## The Hardcover (throwable shield): J bash (pushes 16 px; in the opening its x2 poise staggers Dog-Ear
## from one hit), K block (guard x0.6, window 12 f), L throw. The cover flies out at 180 px/s up to 96 px
## or a wall, pierces (each enemy once per pass), homes back at 240 px/s and is caught on touch.
## K while it's out recalls it (if K is still held at the catch, the guard comes up that frame).
## 3.0 s cooldown from release; a gold tick at his hand when it's ready. J does nothing while it's out
## (the shove is 1b).

enum Shield { HAND, OUT, BACK }

var shield := Shield.HAND
var shield_pos := Vector2.ZERO  # native, centre of the cover
var shield_dir := 1
var shield_travel := 0.0
var shield_hit: Array = []  # enemies hit this pass
var shield_spin_f := 0
var cooldown := 0  # frames
var catch_f := 0  # frames left of the catch pose
var ready_flash := false  # set for one tick when the cooldown ends with the cover in hand
var low_throw := false


func _init() -> void:
	id = "hardcover"


func j_press() -> bool:
	var c := comp
	if shield != Shield.HAND:
		return true  # nothing while it's out (shove is 1b); the press is used up
	if c.free_or_blocking():
		c.start_move("bash")
		return true
	return false


func k_press() -> bool:
	if shield == Shield.OUT:
		recall()
		return true
	return shield == Shield.BACK  # already coming back: K is used (guard comes up at the catch if held)


func l_press() -> bool:
	var c := comp
	if shield != Shield.HAND or cooldown > 0:
		return true  # a second L before the cooldown does nothing
	if c.free_or_blocking() or (c.state == CombatComponent.State.ATTACK and c.phase() == "recovery"):
		low_throw = c.inky.crouching
		c.start_throw()
		return true
	return false


func tick_throw_state(f: int) -> void:
	var m: Dictionary = cfg["moves"]["throw"]
	var s := int(m["startup"])
	if f == s + 1:
		_release(m)
	if f > s + 1 + int(m["recovery"]) - 1:
		comp._enter(CombatComponent.State.FREE)
		comp.move_id = ""


func throw_recovering(f: int) -> bool:
	return f > int(cfg["moves"]["throw"]["startup"]) + 1


func _release(m: Dictionary) -> void:
	var c := comp
	var hand: Array = m["low_hand"] if low_throw else m["hand"]
	shield_dir = c.facing_sign()
	shield_pos = c.inky.feet + Vector2(float(hand[0]) * shield_dir, float(hand[1]))
	shield = Shield.OUT
	shield_travel = 0.0
	shield_hit.clear()
	shield_spin_f = 0
	cooldown = roundi(float(cfg["cooldown_s"]) * 60.0)


func recall() -> void:
	if shield == Shield.OUT:
		shield = Shield.BACK
		shield_hit.clear()


func hand_point() -> Vector2:
	var hand: Array = cfg["moves"]["throw"]["hand"]
	return comp.inky.feet + Vector2(float(hand[0]) * comp.facing_sign(), float(hand[1]))


## Inky's timers (frozen during his hitstop): cooldown and catch pose.
func tick() -> void:
	ready_flash = false
	if catch_f > 0:
		catch_f -= 1
	if cooldown > 0:
		cooldown -= 1
		if cooldown == 0 and shield == Shield.HAND:
			ready_flash = true


## The cover in flight: called every world step by the room, never frozen (the throw hitstop
## freezes only the enemy it hits).
func tick_shield(wall_min: float, wall_max: float) -> void:
	if shield == Shield.HAND:
		return
	shield_spin_f += 1
	var m: Dictionary = cfg["moves"]["throw"]
	if shield == Shield.OUT:
		var v := float(m["speed_out_px_s"]) / 60.0
		shield_pos.x += v * shield_dir
		shield_travel += v
		if shield_travel >= float(m["range_px"]) or shield_pos.x <= wall_min + 6.0 or shield_pos.x >= wall_max - 6.0:
			shield_pos.x = clampf(shield_pos.x, wall_min + 6.0, wall_max - 6.0)
			shield = Shield.BACK
			shield_hit.clear()
			if comp.room and comp.room.has_method("shield_turned"):
				comp.room.shield_turned(shield_pos)
	else:
		var to := hand_point() - shield_pos
		var v := float(m["speed_back_px_s"]) / 60.0
		if to.length() <= v or shield_box().intersects(comp.hurtbox()):
			_catch()
		else:
			shield_pos += to.normalized() * v
			if to.x != 0.0:
				shield_dir = 1 if to.x > 0.0 else -1


func _catch() -> void:
	shield = Shield.HAND
	catch_f = 6
	if comp.room and comp.room.has_method("shield_caught"):
		comp.room.shield_caught(hand_point())
	if comp.held(CombatComponent.A_BLOCK) and comp.free_or_blocking() and comp.inky.on_floor():
		comp.raise_guard_now()
	if cooldown == 0:
		ready_flash = true


func shield_box() -> Rect2:
	if shield == Shield.HAND:
		return Rect2()
	return CombatTuning.box(cfg["moves"]["throw"]["box"], shield_pos, 1)


func shield_info() -> Dictionary:
	var m: Dictionary = cfg["moves"]["throw"]
	var back := shield == Shield.BACK
	return {"damage": int(m["damage_back"] if back else m["damage_out"]), "poise": int(m["poise"]),
			"weight": "throw", "dir": -1 if shield_pos.x < comp.inky.feet.x and back else shield_dir,
			"push_px": 0, "move": "throw_back" if back else "throw_out", "bonus": false}


func drop() -> void:
	shield = Shield.HAND


func pose() -> Array:
	match visual_pose():
		"bash_windup", "throw_windup": return ["crouch_enter", 0]
		"bash": return ["walk", 0]
		"throw_release": return ["walk", 2]
		"cover_follow": return ["land", 2]
		"cover_guard": return ["jump_anticipation", 0]
		"catch": return ["land", 0]
		"hurt": return ["jump_apex", 0]
		"guard_break": return ["land", 0]
	return []


func visual_pose() -> String:
	var c := comp
	match c.state:
		CombatComponent.State.ATTACK:
			match c.phase():
				"startup": return "bash_windup"
				"active": return "bash"
				_: return "bash" if c.recovery_f() <= 4 else "cover_follow"
		CombatComponent.State.THROW:
			return "throw_windup" if c.state_f <= int(cfg["moves"]["throw"]["startup"]) else "throw_release"
		CombatComponent.State.BLOCK:
			return "cover_guard"
		CombatComponent.State.HITSTUN:
			return "hurt"
		CombatComponent.State.GUARD_BREAK:
			return "guard_break"
	if catch_f > 0 and c.inky.on_floor():
		return "catch"
	return "carry" if shield == Shield.HAND else "empty"
