extends Node
## Frame dumps of each Penance attack in the real arena (needs a display):
##   godot --path . res://tests/boss_shots.tscn -- --out=/abs/dir [--intro]
## --intro: first the real first-time intro (bars, roots, assemble, the name card), in real time.
var out := "user://boss_shots"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func _run() -> void:
	var intro := "--intro" in OS.get_cmdline_user_args()
	CombatStory.reset_local()
	if not intro:
		CombatStory.set_flag("boss1_seen")
	SceneManager.goto("region1_boss", "from_west")
	while SceneManager.busy or get_tree().current_scene == null or not ("arena" in get_tree().current_scene):
		await get_tree().physics_frame
	var room: CombatBossRoom = get_tree().current_scene
	var arena := room.arena
	if intro:
		await shot("intro_000_dormant")
		room.inky.place(Vector2(float(room.cfg["boss"]["trigger_x"]) + 4.0, room.floor_y))
		for i in 330:
			await get_tree().physics_frame
			if i % 10 == 0:
				await shot("intro_%03d" % (i + 1))
		while room.busy:
			await get_tree().physics_frame
		await shot("intro_end")
	arena.auto_step = false
	arena.comp.use_real_input = false
	arena.comp.log_csv = false
	arena.comp.harmless = true
	var boss := room.boss
	room._started = true
	room.fighting = true
	if not intro:
		boss.wake(true)
		room.bar.ink_in()
	for i in 40:
		arena.step_world()
		if i % 3 == 0:
			await shot("bar_ink_in_%03d" % i)
	for kind in ["swipe", "slam", "spit", "pulse", "swipe2", "spit2"]:
		if kind == "pulse":
			# the phase change, frame by frame (every 4th)
			room.inky.place(Vector2(40, room.floor_y))
			boss.hp = 190
			boss.state = Overdue.St.RECOIL
			boss.stun_left = 30
			await shot("phase_before")
			boss.take_hit({"damage": 30, "poise": 0, "weight": "riposte", "dir": 1, "push_px": 0, "move": "x", "bonus": false})
			for i in 110:
				arena.step_world()
				if i % 4 == 0:
					await shot("phase_change_%03d" % i)
			await shot("phase2_idle")
		room.inky.place(Vector2(30.0 if kind.begins_with("spit") or kind == "pulse" else boss.feet.x - 62.0, room.floor_y))
		room.inky.facing = "right"
		boss.facing = -1
		boss.state = Overdue.St.IDLE
		boss.idle_left = 1
		boss.behind_f = 0
		boss.forced_next = kind.trim_suffix("2")
		for i in 130:
			arena.step_world()
			if i % 6 == 0:
				await shot("%s_%03d" % [kind, i])
	# the final blow and the bar breaking apart
	boss.hp = 5
	boss.state = Overdue.St.RECOIL
	boss.stun_left = 30
	boss.take_hit({"damage": 30, "poise": 0, "weight": "riposte", "dir": 1, "push_px": 0, "move": "x", "bonus": false})
	for i in 80:
		arena.step_world()
		if i % 5 == 0:
			await shot("defeat_%03d" % i)
	print("BOSS SHOTS DONE")
	get_tree().quit(0)
