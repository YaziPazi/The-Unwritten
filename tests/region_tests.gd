extends Node
## Scripted playthrough of region 1 with a bot (tests/combat_bot.gd), for both starter items:
## forest (the Dog-Ear tutorial) -> forest 2 (the pair, one attacks at a time) -> ruin (Dog-Ear + Spitter)
## -> ruin 2 (the lamp) -> Penance (intro, two phases, defeat, the book, BOOK RECOVERED) -> home.
## Also: a defeat sends Inky back to the checkpoint with full drops, and the boss intro is skipped on a retry.
##   godot --headless --path . res://tests/region_tests.tscn            (PASS / FAIL, exit code = failures)
##   ... -- --shots=/abs/dir   with a display: saves stills of each room and of the boss fight
##   ... -- --skill=0.3 --miss=0.2 --items=nib   bot tuning runs (prints fight lengths and hits taken)

var fails := 0
var checks := 0
var shots_dir := ""
var skill := 0.6
var miss := 0.1
var items := ["nib", "hardcover"]
var bot: CombatBot
var speed := 8.0
var report: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
			DirAccess.make_dir_recursive_absolute(shots_dir)
		elif a.begins_with("--skill="):
			skill = float(a.substr(8))
		elif a.begins_with("--miss="):
			miss = float(a.substr(7))
		elif a.begins_with("--items="):
			items = Array(a.substr(8).split(","))
		elif a.begins_with("--speed="):
			speed = float(a.substr(8))
	Engine.time_scale = speed
	Engine.max_physics_steps_per_frame = 32
	_run.call_deferred()


## Talks open on their own once the story layer is in the build (room entry lines, lamps, the book):
## this keeps pressing F so they never hold a test up.
var _skip_t := 0
var skip_talks := true


func _physics_process(_delta: float) -> void:
	_skip_t += 1
	if not skip_talks or not Talk.active or _skip_t % 8 != 0:
		return
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = pressed
		Input.parse_input_event(ev)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func room() -> Node:
	return get_tree().current_scene


func shot(name: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func goto(id: String, spawn := "from_west") -> void:
	if bot:
		bot.release_all()
	SceneManager.goto(id, spawn)
	await settle(id)


func settle(id: String) -> void:
	var t := 0
	while (SceneManager.busy or room() == null or not ("room_id" in room()) or room().room_id != id) and t < 1200:
		await get_tree().physics_frame
		t += 1
	for i in 10:
		await get_tree().physics_frame
	_bot()


func _bot() -> void:
	if bot:
		bot.release_all()
		bot.queue_free()
		bot = null
	var r := room()
	if r != null and "arena" in r:
		bot = CombatBot.new()
		bot.skill = skill
		bot.miss = miss
		bot.rng.seed = 7 + checks
		add_child(bot)
		bot.attach(r)


func press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().physics_frame


func leave(dir: int, to: String) -> void:
	bot.set_physics_process(false)
	bot.release_all()
	bot._move(dir)
	await settle(to)


## Waits until `cond` is true (max `ticks` physics frames). Returns the frames it took, or -1.
func wait_for(cond: Callable, ticks: int) -> int:
	for i in ticks:
		if cond.call():
			return i
		await get_tree().physics_frame
	return -1


func walk_to(x: float, ticks := 900) -> void:
	var r := room()
	bot.set_physics_process(false)
	for i in ticks:
		if room() != r or absf(r.inky.feet.x - x) < 2.0 or r.arena.locked:
			break
		bot._move(1 if x > r.inky.feet.x else -1)
		await get_tree().physics_frame
	bot._move(0)
	if is_instance_valid(bot):
		bot.set_physics_process(true)


func fight(label: String, max_ticks: int) -> bool:
	var r := room()
	var d0: int = r.comp.drops
	var n := [0]
	var tag := label.replace(" ", "_")
	var t: int = await wait_for(func():
		n[0] += 1
		if shots_dir != "" and n[0] % 100 == 0 and n[0] <= 800:
			shot("fight_%s_%03d" % [tag, n[0] / 100])
		return room() != r or r.arena.living() == 0 or r.comp.down, max_ticks)
	var won: bool = room() == r and r.arena.living() == 0 and not r.comp.down
	report.append("%s: %s in %.1f s, drops %d -> %d, %s" % [label, "won" if won else ("DOWN" if r.comp.down else "timeout"),
			t / 60.0, d0, r.comp.drops, str(bot.stats)])
	print("  ", report[-1])
	return won


## Tuning runs: the boss alone for a spread of bots. `-- --tune`
func tune() -> void:
	for item in items:
		for cfg in [[0.0, 0.0, true], [0.2, 0.3, false], [0.5, 0.15, false], [0.8, 0.05, false], [1.0, 0.0, false]]:
			CombatStory.reset_local()
			var st := CombatStory.story()
			if st != null and st.has_method("new_game"):
				st.new_game()
			CombatStory.item_override = item
			await goto("region1_ruin2")
			CombatStory.set_flag("boss1_seen")
			await leave(1, "region1_boss")
			bot.skill = cfg[0]
			bot.miss = cfg[1]
			bot.mash = cfg[2]
			var r := room()
			await walk_to(60.0)
			await wait_for(func(): return r.boss.state == Overdue.St.IDLE, 200)
			var t0: int = r.arena.world_tick
			await wait_for(func(): return room() != r or r.boss.is_freed() or r.comp.down, 60 * 240)
			if room() == r:
				report.append("%s skill %.1f miss %.2f%s: %s after %.1f s, boss hp %d, drops left %d, %s" % [item, cfg[0], cfg[1],
						" MASH" if cfg[2] else "", "WON" if r.boss.is_freed() else ("down" if r.comp.down else "timeout"),
						(r.arena.world_tick - t0) / 60.0, r.boss.hp, r.comp.drops, str(bot.stats)])
				print(report[-1])
			if r.comp.down:
				await settle("region1_ruin2")


func _run() -> void:
	if OS.get_cmdline_user_args().has("--tune"):
		await tune()
		Engine.time_scale = 1.0
		get_tree().quit(0)
		return
	for item in items:
		await play(item)
	await retry_check()
	print("--- fights ---")
	for l in report:
		print(l)
	print("REGION TESTS DONE: %d checks, %d failed" % [checks, fails])
	Engine.time_scale = 1.0
	get_tree().quit(fails)


func play(item: String) -> void:
	CombatStory.reset_local()
	var st := CombatStory.story()
	if st != null and st.has_method("new_game"):
		st.new_game()
	CombatStory.item_override = item
	# F1: the tutorial Dog-Ear
	await goto("region1_forest")
	var r := room()
	check(r is CombatRegionRoom and r.arena.living() == 1, "%s F1: one Dog-Ear, asleep" % item)
	check(not r.open_east and r.inky.walk_max < r.width - 24.0, "%s F1: the east is closed until it is freed" % item)
	await shot("f1_%s_enter" % item)
	var d: DogEar = r.arena.enemies[0]
	var won: bool = await fight("%s F1 tutorial" % item, 60 * 120)
	check(won, "%s F1: the tutorial Dog-Ear is freed" % item)
	check(CombatStory.has_flag("r1_f1_cleared"), "%s F1: clear flag set" % item)
	await wait_for(func(): return r.open_east, 120)
	check(r.open_east, "%s F1: the roots pull back" % item)
	await shot("f1_%s_clear" % item)
	await leave(1, "region1_forest2")
	# F2: the pair
	r = room()
	check(r.room_id == "region1_forest2" and r.arena.enemies.size() == 2 and r.arena.reserve == 1, "%s F2: two Dog-Ears, one more to come" % item)
	var overlap := [0]
	var probe := func():
		var n := 0
		for e in r.arena.enemies:
			if is_instance_valid(e) and not e.is_freed() and not e.ring_list().is_empty():
				n += 1
		if n > 1:
			overlap[0] += 1
	get_tree().physics_frame.connect(probe)
	await shot("f2_%s_enter" % item)
	won = await fight("%s F2 pair" % item, 60 * 150)
	get_tree().physics_frame.disconnect(probe)
	check(won, "%s F2: both Dog-Ears freed" % item)
	check(overlap[0] == 0, "%s F2: never two rings at once (attack token)" % item)
	await wait_for(func(): return r.open_east, 120)
	await leave(1, "region1_ruin")
	# R1: Dog-Ear + Spitter
	r = room()
	check(r.room_id == "region1_ruin" and r.arena.enemies.size() == 2 and r.arena.reserve == 1, "%s R1: a Dog-Ear and a Spitter, one more to come" % item)
	await shot("r1_%s_enter" % item)
	won = await fight("%s R1 spitter" % item, 60 * 150)
	check(won, "%s R1: both freed" % item)
	await wait_for(func(): return r.open_east, 120)
	await leave(1, "region1_ruin2")
	# R2: the lamp
	r = room()
	check(r.room_id == "region1_ruin2" and r.arena.living() == 0, "%s R2: no enemies" % item)
	r.comp.drops = 2
	await walk_to(float(r.cfg["lamp"]["x"]))
	await shot("r2_%s_lamp" % item)
	await press("interact")
	await wait_for(func(): return not Talk.active and r.comp.drops == 5, 300)
	for i in 8:  # close any lamp talk
		if Talk.active:
			await press("interact")
			for k in 30:
				await get_tree().physics_frame
	check(r.comp.drops == 5, "%s R2: the reading lamp refills the drops" % item)
	await leave(1, "region1_boss")
	# R3: Penance
	r = room()
	check(r is CombatBossRoom and r.boss.state == Overdue.St.HEAP, "%s R3: the heap lies dormant" % item)
	await shot("r3_%s_enter" % item)
	await walk_to(60.0)
	var t: int = await wait_for(func(): return r.arena.locked, 60)
	check(t >= 0 and r.busy, "%s R3: passing x 70 starts the intro (control locked)" % item)
	await wait_for(func(): return r.overlay.bar >= 30, 120)
	await shot("r3_%s_intro" % item)
	t = await wait_for(func(): return not r.arena.locked, 60 * 8)
	check(t >= 0 and t <= 60 * 6, "%s R3: the intro gives control back within 6 s (%d f)" % [item, t])
	check(CombatStory.has_flag("boss1_seen") and r.inky.walk_min >= 20.0, "%s R3: boss1_seen set, the entrance is sealed" % item)
	await wait_for(func(): return r.bar.state == BossBar.St.SHOWN, 120)
	check(r.bar.state == BossBar.St.SHOWN and r.bar.title == "Penance", "%s R3: the health bar inks in, named Penance" % item)
	var snap := [0]
	var boss: Overdue = r.boss
	var snapper := func():
		snap[0] += 1
		if shots_dir != "" and snap[0] % 240 == 0:
			shot("r3_%s_fight_%03d" % [item, snap[0] / 240])
	get_tree().physics_frame.connect(snapper)
	var saw_p2 := [false]
	boss.phase_changed.connect(func(): saw_p2[0] = true; shot("r3_%s_phase2" % item))
	won = await fight("%s R3 Penance" % item, 60 * 240)
	get_tree().physics_frame.disconnect(snapper)
	check(won, "%s R3: Penance is beaten" % item)
	check(r.bar != null and r.bar.state in [BossBar.St.BREAKING, BossBar.St.GONE], "%s R3: its health bar breaks apart" % item)
	check(saw_p2[0], "%s R3: phase 2 happened at 100 HP" % item)
	check(CombatStory.has_flag("boss1_defeated"), "%s R3: boss1_defeated set" % item)
	bot.release_all()
	t = await wait_for(func(): return r.book_ready, 60 * 10)
	check(t >= 0, "%s R3: the book lies ready after the defeat beat" % item)
	await shot("r3_%s_book" % item)
	check(r.inky.walk_min < 10.0, "%s R3: the roots have pulled back" % item)
	await walk_to(r.book_pos.x)  # the book drifts from the pile to the moon pool (the layout's book point)
	t = await wait_for(func(): return CombatStory.has_flag("mission1_book"), 60 * 12)
	check(t >= 0, "%s R3: touching the book -> BOOK RECOVERED, mission1_book set" % item)
	await shot("r3_%s_recovered" % item)
	await wait_for(func(): return not r.arena.locked, 120)
	check(r._lamp_lit, "%s R3: the hall's lamp is lit" % item)
	# walking out goes home
	await leave(-1, "library")
	check(room().room_id == "library", "%s R3: leaving with the book goes home to the library" % item)
	bot = null


## A defeat goes back to the checkpoint with full drops, and the boss intro is skipped on a retry.
func retry_check() -> void:
	CombatStory.reset_local()
	var st := CombatStory.story()
	if st != null and st.has_method("new_game"):
		st.new_game()
	CombatStory.item_override = "nib"
	await goto("region1_ruin2")
	await leave(1, "region1_boss")
	var r := room()
	bot.skill = 0.0
	bot.miss = 1.0  # takes every hit
	await walk_to(60.0)
	await wait_for(func(): return not r.arena.locked and r.fighting, 60 * 8)
	r.comp.drops = 1
	var t: int = await wait_for(func(): return r.comp.down, 60 * 60)
	check(t >= 0, "retry: Penance can beat a player who never defends")
	await settle("region1_ruin2")
	r = room()
	check(r.room_id == "region1_ruin2" and r.comp.drops == 5, "retry: back at the checkpoint before the arena with full drops")
	await leave(1, "region1_boss")
	r = room()
	await walk_to(60.0)
	t = await wait_for(func(): return r.boss.state != Overdue.St.HEAP, 60)
	await wait_for(func(): return r.boss.state == Overdue.St.IDLE, 120)
	check(t >= 0 and not r.arena.locked and r.overlay.bar == 0, "retry: the intro is skipped (no bars, no lock)")
	bot.release_all()
