class_name CombatSfx
extends Node
## The fights' sounds (studio/audio/combat/SFX_MAP.md: file, volume, pitch range per event), played on
## the SFX bus. One of these is added to every CombatArena by the Ambience autoload when the arena enters
## the tree; it only listens (arena.events, each enemy's own ring_started / phase / defeat signals) and
## never changes the fight. Attack sounds that have no event of their own (flap, lunge, swipe, slam,
## spit, pulse, peck) are timed from the ring: the ring's length is the time to contact.
## Not wired (no event to hang them on): thrust whiffs, the Hardcover throw / catch, steps, stagger,
## the low-drop pulse, the shard hum bed.

const DIR := "res://audio/sfx/combat/"
const TICK := 1.0 / 60.0

var arena: Node
var _known := {}  # enemy instance id -> true (its own signals are connected)
var _scan := 0
var _alt := 0


func _ready() -> void:
	arena = get_parent()
	_hook.call_deferred()


func _hook() -> void:
	var ev: Node = arena.get("events")
	if ev == null:
		return
	ev.ring_started.connect(_on_ring)
	ev.blocked.connect(func(_a, _f, _c): play("block_thump", -2.0, 0.85, 0.92) if _item() == "hardcover" else play("block_thump", -2.0, 0.94, 1.06))
	ev.deflected.connect(func(_a, _f): play("deflect_ting", -4.0, 0.98, 1.02))
	ev.opening_started.connect(func(): play_in(0.1, "punish_chime", -7.0))
	ev.guard_broken.connect(func(): play("guard_break", -3.0, 0.96, 1.04))
	ev.inky_hurt.connect(func(_d): play("inky_hurt", -4.0, 0.96, 1.06))
	ev.hit_landed.connect(_on_hit)
	ev.countered.connect(func(_t, _d): play("nib_riposte", 0.0, 0.98, 1.02))
	ev.enemy_freed.connect(func(e): if e is DogEar: play("dogear_death", -4.0, 0.97, 1.04))


func _item() -> String:
	var comp = arena.get("comp")
	return str(comp.item.id) if comp != null and comp.get("item") != null else ""


func _physics_process(_delta: float) -> void:
	_scan += 1
	if _scan % 10 != 0 or arena == null:
		return
	for e in arena.get("enemies"):
		_know(e)


## Connects an enemy's own signals once (they carry the ring length, the phase change and the defeat).
func _know(e: Node) -> void:
	if e == null or _known.has(e.get_instance_id()):
		return
	_known[e.get_instance_id()] = true
	if e.has_signal("ring_started"):
		e.ring_started.connect(_on_enemy_ring.bind(e))
	if e is Overdue:
		e.phase_changed.connect(func(): play("overdue_phase2", -2.0))
		e.defeated.connect(func(): play_in(20 * TICK, "overdue_defeat", -2.0))


## A red ring appears: the tick (two ticks for the guard-crush rings).
func _on_ring(enemy: Node, kind: String) -> void:
	_know(enemy)
	play("telegraph_tick_crush" if kind in ["slam", "pulse"] else "telegraph_tick", 0.0)


## The same ring from the enemy itself, with its length in frames: the attack's own sound at contact.
func _on_enemy_ring(kind: String, ring_f: int, e: Node) -> void:
	var t := ring_f * TICK
	if e is Overdue:
		match kind:
			"swipe", "swipe2": play_in(t - 0.2, "overdue_swipe", -3.0, 0.95, 1.05, e)
			"slam": play_in(t, "overdue_slam", 3.0, 0.97, 1.03, e)
			"spit": play_in(t, "overdue_spit", -3.0, 0.92, 1.08, e)
			"pulse":
				play_in(t - 0.7, "overdue_pulse_charge", -4.0, 1.0, 1.0, e)
				play_in(t, "overdue_pulse_wave", -2.0, 0.97, 1.03, e)
	elif e is DogEar:
		match kind:
			"flap": play_in(t, "dogear_flap", -6.0, 0.92, 1.10, e)
			"lunge": play_in(t - 0.27, "dogear_lunge", -5.0, 0.95, 1.06, e)
			"spit": play_in(t, "spitter_spit", -1.0, 0.94, 1.08, e)
	elif kind == "peck":
		play_in(t, "goose_peck", 2.0, 0.95, 1.08, e)


## Inky's hit lands: the weapon's sound and the target's.
func _on_hit(_attacker: Node, target: Node, _damage: int, res: String) -> void:
	if res == "none":
		return
	if res == "bounce":
		play("dogear_fold_bounce", -1.0, 0.95, 1.08)
		return
	var boss := target is Overdue
	_alt += 1
	if _item() == "hardcover":
		play("hc_bash", -4.0 if boss else 0.0, 0.94, 1.06)
	else:
		play("nib_hit_01" if _alt % 2 == 0 else "nib_hit_02", -4.0 if boss else -1.0, 0.94, 1.06)
	if boss:
		play("overdue_hurt", -2.0, 0.92, 1.08)
	elif target is DogEar:
		var damp: bool = str(target.variant) == "damp"
		play("dogear_hurt", 0.0, 0.85 if damp else 0.92, 0.85 if damp else 1.10)
	elif res != "freed":
		play("goose_thud", -2.0, 0.96, 1.04)


func play(file: String, db := 0.0, pitch_lo := 1.0, pitch_hi := 1.0) -> void:
	Ambience.sfx(DIR + file + ".ogg", db, pitch_lo, pitch_hi)


## Plays after `delay` seconds (at once if it is not positive); skipped if `owner_node` is gone by then.
func play_in(delay: float, file: String, db := 0.0, pitch_lo := 1.0, pitch_hi := 1.0, owner_node: Node = null) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if owner_node != null and not is_instance_valid(owner_node):
		return
	play(file, db, pitch_lo, pitch_hi)
