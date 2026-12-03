extends Node
## Headless acceptance tests for combat prototype 1 (design v2, 5.5, tests 1-11). Each test builds a fresh
## combat test room, turns off its auto stepping and real input, and steps the world tick by tick
## (frame-exact). Assertions are made on the impact tick. Prints PASS/FAIL and quits with the number of
## failures.  Run:  godot --headless --path . res://tests/combat_tests.tscn

const ROOM := preload("res://tests/combat_proto.tscn")

var failures := 0
var checks := 0
var room: CombatProtoRoom
var c: CombatComponent
var log_events: Array = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await t1_deflect()
	await t2_block()
	await t3_spam()
	await t4_buffer()
	await t5_riposte()
	await t6_hardcover()
	await t7_hitstun_iframes()
	await t8_freed()
	await t9_spacing()
	await t10_armour()
	await t11_lunge()
	await t12_pages()
	await t13_overdue()
	if room:
		room.queue_free()
	print("COMBAT TESTS DONE: %d checks, %d failed" % [checks, failures])
	get_tree().quit(failures)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)


# --- helpers ---------------------------------------------------------------------------------------

func fresh(item := "nib", step := 3, inky_x := 100.0, dog_dx := 22.0) -> DogEar:
	if room:
		room.queue_free()
		await get_tree().process_frame
	room = ROOM.instantiate()
	add_child(room)
	room.auto_step = false
	c = room.comp
	c.use_real_input = false
	c.log_csv = false
	room.screen_shake = false
	c.set_item(item)
	room.inky.place(Vector2(inky_x, CombatProtoRoom.FLOOR_Y))
	room.inky.facing = "right"
	var d := room.spawn_dog_ear(step, inky_x + dog_dx)
	d.idle_left = 1
	d.lunge_unlocked = false  # tests that want the Lunge turn it on
	log_events.clear()
	var ev := room.events
	ev.deflected.connect(func(_a, f): log_events.append(["deflected", room.world_tick, f, c.ink]))
	ev.blocked.connect(func(_a, f, cost): log_events.append(["blocked", room.world_tick, f, c.ink, cost]))
	ev.inky_hurt.connect(func(dr): log_events.append(["hurt", room.world_tick, dr]))
	ev.enemy_freed.connect(func(_e): log_events.append(["freed", room.world_tick]))
	ev.countered.connect(func(_e, dmg): log_events.append(["countered", room.world_tick, dmg]))
	ev.hit_landed.connect(func(_a, _t, dmg, res): log_events.append(["hit", room.world_tick, dmg, res]))
	await get_tree().process_frame
	return d


func step(n := 1) -> void:
	for i in n:
		room.step_world()


## Steps until cond is true (max n ticks). Returns true if it became true.
func step_until(cond: Callable, n := 600) -> bool:
	for i in n:
		if cond.call():
			return true
		room.step_world()
	return cond.call()


func press(a: StringName) -> void:
	c.sim_press(a)


func hold(a: StringName, on: bool) -> void:
	c.sim_held[a] = on


func last(kind: String) -> Array:
	for i in range(log_events.size() - 1, -1, -1):
		if log_events[i][0] == kind:
			return log_events[i]
	return []


## Steps until the Flap is `before` frames from its contact frame, then presses (and holds) K so the
## block starts on the next tick: contact then lands on press frame `before`.
func k_before_flap_contact(d: DogEar, before: int) -> void:
	await step_until(func(): return d.state == DogEar.St.FLAP and d.state_f == d.ring_f - before)
	press(CombatComponent.A_BLOCK)
	hold(CombatComponent.A_BLOCK, true)


# --- 1 ---------------------------------------------------------------------------------------------

func t1_deflect() -> void:
	for item in ["nib", "hardcover"]:
		var d := await fresh(item)
		c.ink = 50.0
		c.ink_since_spend = -100000  # no regen, so the refund is measured alone
		await k_before_flap_contact(d, 4)  # contact on press frame 5
		await step_until(func(): return not last("deflected").is_empty(), 60)
		var e := last("deflected")
		ok(not e.is_empty() and e[2] == 5, "1 %s: contact on press frame 5 -> deflected (frame %s)" % [item, str(e[2]) if e else "-"])
		var refund := 20 if item == "nib" else 10
		ok(not e.is_empty() and is_equal_approx(float(e[3]), 50.0 + refund), "1 %s: ink +%d on the deflect" % [item, refund])
		ok(d.state == DogEar.St.RECOIL, "1 %s: Dog-Ear in RECOIL on the impact tick" % item)
		step(8 + 23)
		var still := d.state == DogEar.St.RECOIL
		step(1)
		ok(still and d.state != DogEar.St.RECOIL, "1 %s: RECOIL lasts 24 f counted after the 8 f hitstop" % item)


# --- 2 ---------------------------------------------------------------------------------------------

func t2_block() -> void:
	for item in ["nib", "hardcover"]:
		var d := await fresh(item)
		c.ink = 100.0
		await k_before_flap_contact(d, 14)  # pressed 14 f before contact -> press frame 15
		await step_until(func(): return not last("blocked").is_empty(), 60)
		var e := last("blocked")
		var cost := 38 if item == "nib" else 15
		ok(not e.is_empty(), "2 %s: K 14 f before contact -> blocked" % item)
		ok(not e.is_empty() and is_equal_approx(float(e[3]), 100.0 - cost) and int(e[4]) == cost,
				"2 %s: ink -%d on the impact tick (ceil)" % [item, cost])
		var after := c.ink
		step(20)
		ok(is_equal_approx(c.ink, after), "2 %s: no regen inside the 30 f delay" % item)


# --- 3 ---------------------------------------------------------------------------------------------

func _tap_k() -> int:
	press(CombatComponent.A_BLOCK)
	hold(CombatComponent.A_BLOCK, true)
	step(1)
	var w := c.window
	hold(CombatComponent.A_BLOCK, false)
	step(w + 1)  # the guard holds for at least the window, then drops
	return w


func t3_spam() -> void:
	var d := await fresh("nib", 1, 40.0, 150.0)  # Dog-Ear asleep far away: nothing to hit
	var w1 := _tap_k()
	var w2 := _tap_k()
	var w3 := _tap_k()
	var w4 := _tap_k()
	ok(w1 == 8 and w2 == 5 and w3 == 2 and w4 == 2,
			"3: three whiffed K presses -> 4th window 30 %% (8 / 5 / 2 / %d)" % w4)
	step(31)
	var wr := _tap_k()
	ok(wr == 8, "3: 30 f with no K press resets the window (%d)" % wr)
	# a press that blocked a hit doesn't shrink the next one
	d = await fresh("nib")
	await k_before_flap_contact(d, 14)
	await step_until(func(): return not last("blocked").is_empty(), 60)
	hold(CombatComponent.A_BLOCK, false)
	step(3)
	press(CombatComponent.A_BLOCK)
	step(1)
	ok(not last("blocked").is_empty() and c.window == 8, "3: a press that blocked a hit doesn't count as spam (%d)" % c.window)


# --- 4 ---------------------------------------------------------------------------------------------

func t4_buffer() -> void:
	var d := await fresh("nib")
	await step_until(func(): return not last("hurt").is_empty(), 120)
	ok(c.freeze == CombatTuning.hitstop("inky_hit"), "4: Inky hit -> 6 f hitstop")
	step(2)
	press(CombatComponent.A_ATTACK)  # during the hitstop
	step(4)  # hitstop over
	ok(c.freeze == 0 and c._buffer.has(CombatComponent.A_ATTACK) and int(c._buffer[CombatComponent.A_ATTACK]) <= 1,
			"4: a J pressed during hitstop is still buffered afterwards (age held)")
	# J pressed 6 f before hit-stun ends fires on the first free frame
	d = await fresh("nib")
	await step_until(func(): return not last("hurt").is_empty(), 120)
	step(6)  # hitstop
	step(13)  # hit-stun frames 1..13 counted
	press(CombatComponent.A_ATTACK)  # read on hit-stun frame 14 = 6 f before it ends
	var fired_at := -1
	for i in 10:
		step(1)
		if c.state == CombatComponent.State.ATTACK and fired_at < 0:
			fired_at = i + 14
	ok(fired_at == 20, "4: J pressed 6 f before hit-stun ends fires on its first free frame (f %d)" % fired_at)


# --- 5 ---------------------------------------------------------------------------------------------

func t5_riposte() -> void:
	var d := await fresh("nib")
	c.ink = 50.0
	await k_before_flap_contact(d, 4)
	await step_until(func(): return not last("deflected").is_empty(), 60)
	press(CombatComponent.A_COUNTER)  # K still held: L straight from the guard
	await step_until(func(): return not last("countered").is_empty(), 40)
	var e := last("countered")
	ok(not e.is_empty() and int(e[2]) == 30, "5: L in the opening (from a held K) -> riposte 30 damage")
	ok(d.state == DogEar.St.STAGGER, "5: the riposte staggers Dog-Ear")
	# grace: L 4 f after the opening ends still counts
	d = await fresh("nib")
	await k_before_flap_contact(d, 4)
	await step_until(func(): return not last("deflected").is_empty(), 60)
	hold(CombatComponent.A_BLOCK, false)
	step(8)  # deflect hitstop
	await step_until(func(): return c.opening_left == 0, 40)
	step(3)
	press(CombatComponent.A_COUNTER)  # read on the 4th frame after the opening
	step(1)
	ok(c.state == CombatComponent.State.RIPOSTE, "5: L 4 f after the opening ends is still a riposte")
	d = await fresh("nib")
	await k_before_flap_contact(d, 4)
	await step_until(func(): return not last("deflected").is_empty(), 60)
	hold(CombatComponent.A_BLOCK, false)
	step(8)
	await step_until(func(): return c.opening_left == 0, 40)
	step(7)
	press(CombatComponent.A_COUNTER)
	step(1)
	ok(c.state != CombatComponent.State.RIPOSTE, "5: L 8 f after the opening is not a riposte")


# --- 6 ---------------------------------------------------------------------------------------------

func t6_hardcover() -> void:
	var d := await fresh("hardcover", 1, 40.0, 150.0)
	var hc: ItemHardcover = c.item
	press(CombatComponent.A_COUNTER)
	await step_until(func(): return hc.shield == ItemHardcover.Shield.OUT, 20)
	ok(hc.shield == ItemHardcover.Shield.OUT and c.state == CombatComponent.State.THROW, "6: L throws the cover")
	step(5)
	press(CombatComponent.A_BLOCK)
	step(1)
	ok(hc.shield == ItemHardcover.Shield.BACK, "6: K while it's out recalls it")
	await step_until(func(): return hc.shield == ItemHardcover.Shield.HAND, 60)
	ok(hc.shield == ItemHardcover.Shield.HAND, "6: the cover comes back and is caught")
	await step_until(func(): return c.state == CombatComponent.State.FREE, 30)
	var cd := hc.cooldown
	press(CombatComponent.A_COUNTER)
	step(1)
	ok(cd > 0 and hc.shield == ItemHardcover.Shield.HAND and c.state != CombatComponent.State.THROW,
			"6: a second L before 3.0 s does nothing (%d f left)" % cd)
	step(hc.cooldown + 1)
	press(CombatComponent.A_COUNTER)
	step(1)
	ok(c.state == CombatComponent.State.THROW, "6: after the cooldown L throws again")


# --- 7 ---------------------------------------------------------------------------------------------

func t7_hitstun_iframes() -> void:
	var d := await fresh("nib")
	await step_until(func(): return not last("hurt").is_empty(), 120)
	var drops := c.drops
	ok(drops == 4 and c.state == CombatComponent.State.HITSTUN, "7: Inky hit -> 1 drop lost, HITSTUN")
	step(6 + 19)
	var still := c.state == CombatComponent.State.HITSTUN
	step(1)
	ok(still and c.state == CombatComponent.State.FREE, "7: hit-stun lasts 20 f after the 6 f hitstop")
	var res := c.receive_attack(d, {"damage": 1, "guard": 25, "kind": "flap"})
	ok(res == "miss" and c.drops == drops, "7: a second hit during i-frames does no damage")
	step(60)
	res = c.receive_attack(d, {"damage": 1, "guard": 25, "kind": "flap"})
	ok(res == "hurt", "7: i-frames end 60 f after the hitstop")


# --- 8 ---------------------------------------------------------------------------------------------

func t8_freed() -> void:
	var d := await fresh("nib", 3, 100.0, 22.0)
	d.hp = 10
	d.idle_left = 999
	press(CombatComponent.A_ATTACK)
	await step_until(func(): return not last("freed").is_empty(), 30)
	ok(not last("freed").is_empty() and d.state == DogEar.St.FREED, "8: Dog-Ear at 0 HP -> enemy_freed")
	step(int(CombatTuning.section("dog_ear")["freed_remove_f"]) + 10)
	await get_tree().process_frame
	ok(not is_instance_valid(d) and room.enemies.is_empty(), "8: removed after its freed animation")


# --- 9 ---------------------------------------------------------------------------------------------

func t9_spacing() -> void:
	var bad: Array = []
	for dist in range(14, 41):
		var d := await fresh("nib", 2, 60.0, float(dist))
		d.idle_left = int(CombatTuning.section("dog_ear")["idle_between_f"])
		var got := await step_until(func(): return d.state == DogEar.St.FLAP, 180)
		if not got:
			bad.append(dist)
	ok(bad.is_empty(), "9: folded Dog-Ear reaches a Flap within 3 s from every distance 14..40 %s" % str(bad))


# --- 10 --------------------------------------------------------------------------------------------

func t10_armour() -> void:
	var d := await fresh("nib")
	await step_until(func(): return d.state == DogEar.St.FLAP and d.state_f == 5, 60)
	press(CombatComponent.A_ATTACK)
	await step_until(func(): return not last("hit").is_empty(), 20)
	var e := last("hit")
	ok(not e.is_empty() and e[3] == "armour" and d.hp == 30, "10: J during the Flap's ring does damage (hp %d)" % d.hp)
	ok(d.state == DogEar.St.FLAP, "10: ...and doesn't interrupt it")
	d = await fresh("nib", 2)
	d.idle_left = 999
	press(CombatComponent.A_ATTACK)
	await step_until(func(): return not last("hit").is_empty(), 20)
	e = last("hit")
	ok(not e.is_empty() and e[3] == "bounce" and d.hp == 40, "10: FOLDED Dog-Ear takes 0 from J (bounces)")


# --- 11 --------------------------------------------------------------------------------------------

func t11_lunge() -> void:
	for dist in [40, 48, 56]:
		var d := await fresh("nib", 3, 40.0, float(dist))
		d.lunge_unlocked = true
		var contact := [-1]  # lambdas capture locals by value: use a container
		room.events.inky_hurt.connect(func(_dr): contact[0] = d.active_f(), CONNECT_ONE_SHOT)
		await step_until(func(): return contact[0] >= 0, 120)
		var contact_a: int = contact[0]
		var x0 := d.feet.x
		step(10)
		ok(contact_a == 6, "11: Lunge from %d px -> contact on active frame %d" % [dist, contact_a])
		ok(is_equal_approx(d.feet.x, x0) and d.lunge_stopped, "11: Lunge from %d px stops on contact" % dist)


# --- first-region additions (miniboss.md): projectiles and the Overdue -------------------------------

## A page fired at Inky from the right at `height` above the floor (centre), 90 px/s.
func _page(x: float, height: float) -> CombatShot:
	var shot := CombatShot.new()
	shot.setup("page", Vector2(x, CombatProtoRoom.FLOOR_Y - height), Vector2(-1.5, 0), Vector2(7, 5),
			{"damage": 1, "guard": 15, "kind": "page"}, DogEar.PAGE_TEX, 5, 2)
	shot.cfg = {"speed_mult": 1.5, "damage": 12, "poise": 2}
	room.arena.add_shot(shot)
	return shot


func _k_before_shot(shot: CombatShot, before: int) -> void:
	await step_until(func(): return not shot.ring_list(c).is_empty() and int(shot.ring_list(c)[0]["left"]) <= before)
	press(&"block")
	hold(&"block", true)


func t12_pages() -> void:
	# ring: it travels with the page and closes as it arrives
	var d := await fresh("nib", 3, 60.0, 120.0)
	d.idle_left = 99999
	var shot := _page(150.0, 11.0)
	await step_until(func(): return not shot.ring_list(c).is_empty())
	var r0: Dictionary = shot.ring_list(c)[0]
	ok(int(r0["left"]) >= 24 and r0["pos"] == shot.pos, "12: a page carries its own ring for at least 24 f (%d f left when it shows)" % int(r0["left"]))
	# Nib: a deflect cuts it (+20 ink)
	await _k_before_shot(shot, 3)
	c.ink = 50.0
	c.ink_since_spend = 0  # no regen in the next frames, so the refund is the only change
	await step_until(func(): return not shot.alive or last("deflected").size() > 0, 60)
	ok(last("deflected").size() > 0 and not shot.alive and c.ink == 70.0, "12 nib: a deflected page is cut, ink +20 (ink %.1f)" % c.ink)
	hold(&"block", false)
	# crouch under a high page
	d = await fresh("nib", 3, 60.0, 120.0)
	d.idle_left = 99999
	shot = _page(150.0, 21.0)
	Input.action_press("move_down")
	c.inky.crouching = true
	var passed := await step_until(func(): c.inky.crouching = true; return shot.pos.x < 40.0, 200)
	Input.action_release("move_down")
	ok(passed and c.drops == 5 and last("hurt").is_empty(), "12: a high page (18-24 px up) passes over a crouching Inky")
	# standing, undefended: it hits
	d = await fresh("nib", 3, 60.0, 120.0)
	d.idle_left = 99999
	shot = _page(150.0, 21.0)
	await step_until(func(): return not shot.alive or shot.pos.x < 40.0, 200)
	ok(c.drops == 4, "12: the same page hits him standing (1 drop)")
	# Hardcover: a deflect sends it back at x1.5 and it hurts the enemy it reaches
	d = await fresh("hardcover", 3, 60.0, 120.0)
	d.idle_left = 99999
	shot = _page(150.0, 11.0)
	await _k_before_shot(shot, 3)
	await step_until(func(): return shot.reflected, 60)
	ok(shot.reflected and is_equal_approx(shot.vel.x, 2.25), "12 hardcover: a deflected page flies back at x1.5")
	hold(&"block", false)
	var hp0 := d.hp
	await step_until(func(): return not shot.alive, 200)
	ok(d.hp == hp0 - 12, "12 hardcover: the reflected page hits the Dog-Ear for 12")
	# a floor wave: jumped
	d = await fresh("nib", 3, 60.0, 120.0)
	d.idle_left = 99999
	var wave := CombatShot.new()
	wave.setup("wave", Vector2(150.0, CombatProtoRoom.FLOOR_Y - 5.0), Vector2(-140.0 / 60.0, 0), Vector2(16, 10),
			{"damage": 1, "guard": 40, "kind": "wave", "double": true}, Overdue.WAVE_TEX, 6, 2)
	wave.ring_window = 24.0
	room.arena.add_shot(wave)
	await step_until(func(): return not wave.ring_list(c).is_empty() and int(wave.ring_list(c)[0]["left"]) <= 8)
	Input.action_press("jump")
	c.use_real_input = false
	await step(2)
	await step_until(func(): return wave.pos.x < 40.0, 120)
	Input.action_release("jump")
	ok(c.drops == 5, "12: a Shard Pulse wave is jumped (pressed 8 f before it arrives)")


func _overdue(item: String, inky_x: float) -> Overdue:
	var d := await fresh(item, 3, inky_x, 150.0)
	room.arena.remove_enemies()
	var o := Overdue.new()
	o.setup(room.arena, 150.0)
	room.arena.add_enemy(o)
	o.wake(true)
	await step_until(func(): return o.state == Overdue.St.IDLE, 120)
	return o


func t13_overdue() -> void:
	var D: Dictionary = CombatTuning.section("overdue")
	# Swipe: single ring 30 f, contact on its close; a deflect recoils it and opens it
	var o := await _overdue("nib", 150.0 - 40.0 - 20.0)
	o.forced_next = "swipe"
	o.idle_left = 1
	await step_until(func(): return o.state == Overdue.St.SWIPE)
	ok(o.ring_list().size() == 1 and not o.ring_list()[0]["double"] and int(o.ring_list()[0]["left"]) >= 29, "13: Page Swipe shows a single ring for 30 f")
	ok(o.armoured(), "13: it is armoured from the ring's first frame")
	var hp0 := o.hp
	await step(4)
	press(&"attack")
	await step(10)
	ok(o.hp == hp0 - 3 and o.state == Overdue.St.SWIPE, "13: J during the ring does guarded damage (10 x 0.25 -> 3) and doesn't interrupt")
	await step_until(func(): return int(o.ring_list()[0]["left"]) <= 3 if not o.ring_list().is_empty() else true)
	press(&"block")
	hold(&"block", true)
	await step_until(func(): return o.state == Overdue.St.RECOIL, 30)
	ok(o.state == Overdue.St.RECOIL and c.opening_left > 0, "13: a deflected Swipe -> RECOIL and Inky's opening")
	hold(&"block", false)
	hp0 = o.hp
	press(&"counter")
	await step_until(func(): return o.hp < hp0, 40)
	ok(hp0 - o.hp == 30, "13: the riposte lands in full on an open Overdue (30)")
	# Slam: double ring 40 f; stepping back gets out; then it is stuck 50 f with no armour and takes full damage
	o = await _overdue("nib", 150.0 - 40.0 - 30.0)
	o.forced_next = "slam"
	o.idle_left = 1
	await step_until(func(): return o.state == Overdue.St.SLAM)
	ok(o.ring_list()[0]["double"] and int(o.ring_list()[0]["left"]) >= 39, "13: Spine Slam shows a double ring for 40 f")
	Input.action_press("move_left")
	await step_until(func(): return o.ring_list().is_empty(), 60)
	Input.action_release("move_left")
	await step(6)
	ok(c.drops == 5 and last("hurt").is_empty() and last("blocked").is_empty(), "13: walking back from the ring's start gets out of the Slam")
	ok(o.is_open() and not o.armoured(), "13: after the Slam it is stuck: open, no armour")
	# phase 2 at half HP: armoured change, then the Pulse is every 3rd pick
	o = await _overdue("nib", 60.0)
	o.hp = int(D["phase2_at"]) + 2
	o.take_hit({"damage": 50, "poise": 1, "weight": "riposte", "dir": 1, "push_px": 0, "move": "riposte", "bonus": false})
	ok(o.phase == 2 and o.state == Overdue.St.PHASE and o.hp == int(D["phase2_at"]), "13: phase 2 starts at half HP")
	var r := o.take_hit({"damage": 50, "poise": 1, "weight": "riposte", "dir": 1, "push_px": 0, "move": "riposte", "bonus": false})
	ok(r == "armour" and o.hp == int(D["phase2_at"]), "13: no damage during the phase change")
	var kinds := []
	o.ring_started.connect(func(k, _f): if k != "swipe2": kinds.append(k))
	c.harmless = true
	await step_until(func(): return kinds.size() >= 6, 60 * 40)
	ok(kinds.size() >= 6 and kinds[2] == "pulse" and kinds[5] == "pulse", "13: in phase 2 every 3rd attack is the Shard Pulse %s" % str(kinds))
	var same3 := false
	for i in range(2, kinds.size()):
		if kinds[i] == kinds[i - 1] and kinds[i] == kinds[i - 2]:
			same3 = true
	ok(not same3, "13: never the same attack 3 times in a row")
	# defeat
	o.hp = 5
	o.state = Overdue.St.RECOIL
	o.stun_left = 30
	r = o.take_hit({"damage": 30, "poise": 1, "weight": "riposte", "dir": 1, "push_px": 0, "move": "riposte", "bonus": false})
	ok(r == "freed" and o.is_freed() and o.freeze == int(D["defeat_hitstop_f"]), "13: at 0 HP it is defeated with a 20 f hitstop")
