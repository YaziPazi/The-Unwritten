extends Node
## Frame dumps of each Overdue attack in the real arena (needs a display):
##   godot --path . res://tests/boss_shots.tscn -- --out=/abs/dir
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
	CombatStory.reset_local()
	CombatStory.set_flag("boss1_seen")
	SceneManager.goto("region1_boss", "from_west")
	while SceneManager.busy or get_tree().current_scene == null or not ("arena" in get_tree().current_scene):
		await get_tree().physics_frame
	var room: CombatBossRoom = get_tree().current_scene
	var arena := room.arena
	arena.auto_step = false
	arena.comp.use_real_input = false
	arena.comp.log_csv = false
	arena.comp.harmless = true
	var boss := room.boss
	room._started = true
	room.fighting = true
	boss.wake(true)
	for i in 40:
		arena.step_world()
	for kind in ["swipe", "slam", "spit", "pulse", "swipe2", "spit2"]:
		if kind == "pulse":
			boss.take_hit({"damage": 9999, "poise": 0, "weight": "riposte", "dir": 1, "push_px": 0, "move": "x", "bonus": false})
			boss.hp = 180
			for i in 70:
				arena.step_world()
			await shot("phase2_idle")
		room.inky.place(Vector2(30.0 if kind.begins_with("spit") or kind == "pulse" else boss.feet.x - 62.0, 140))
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
	print("BOSS SHOTS DONE")
	get_tree().quit(0)
