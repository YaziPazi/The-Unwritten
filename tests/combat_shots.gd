extends Node
## Renders scripted fight moments of the combat test room to PNG frames (not a test; needs a display):
##   xvfb-run -s "-screen 0 1280x960x24" godot --rendering-driver opengl3 --path . res://tests/combat_shots.tscn -- --out=/abs/dir
## Sequences: deflect -> riposte (Nib), throw -> catch (Hardcover), block, Inky hurt, Dog-Ear freed, asleep/folded.

const ROOM := preload("res://tests/combat_proto.tscn")
var room: CombatProtoRoom
var c: CombatComponent
var out := "user://combat_shots"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func fresh(item: String, step: int, inky_x: float, dx: float, backdrop := false) -> DogEar:
	if room:
		room.queue_free()
		await get_tree().process_frame
	room = ROOM.instantiate()
	add_child(room)
	room.auto_step = false
	c = room.comp
	c.use_real_input = false
	c.log_csv = false
	c.set_item(item)
	room.inky.place(Vector2(inky_x, CombatProtoRoom.FLOOR_Y))
	room.inky.facing = "right"
	room._backdrop.visible = backdrop
	var d := room.spawn_dog_ear(step, inky_x + dx)
	d.idle_left = 1
	d.lunge_unlocked = false
	await get_tree().process_frame
	return d


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func steps(n: int, prefix := "", every := 1, start := 0) -> void:
	for i in n:
		room.step_world()
		if prefix != "" and i % every == 0:
			await shot("%s_%03d" % [prefix, start + i])
		elif prefix == "":
			await get_tree().process_frame


func _run() -> void:
	# 1 deflect -> riposte (Nib)
	var d := await fresh("nib", 3, 90.0, 22.0)
	while not (d.state == DogEar.St.FLAP and d.state_f == 10):
		room.step_world()
	await shot("ring_flap")
	await steps(16, "deflect", 1, 0)  # state_f 26
	c.sim_press(&"block")
	c.sim_held[&"block"] = true
	await steps(6, "deflect", 1, 16)
	await shot("still_deflect")
	await steps(6, "deflect", 1, 22)
	c.sim_press(&"counter")
	await steps(40, "deflect", 1, 28)
	c.sim_held[&"block"] = false
	# riposte still: step a fresh fight to the impact tick
	d = await fresh("nib", 3, 90.0, 22.0)
	while not (d.state == DogEar.St.FLAP and d.state_f == 26):
		room.step_world()
	c.sim_press(&"block")
	c.sim_held[&"block"] = true
	for i in 13:
		room.step_world()
	c.sim_press(&"counter")
	for i in 30:
		room.step_world()
		if d.state == DogEar.St.STAGGER:
			break
	await shot("still_riposte")
	room.show_boxes = true
	await shot("still_riposte_boxes")
	room.show_boxes = false
	# 2 throw -> catch (Hardcover), over the library backdrop too
	for bd in [false, true]:
		d = await fresh("hardcover", 3, 40.0, 70.0, bd)
		d.idle_left = 999
		c.sim_press(&"counter")
		await steps(70, "throw_bd" if bd else "throw", 1, 0)
	# 3 block + Inky hurt + bash
	d = await fresh("hardcover", 3, 90.0, 22.0)
	while not (d.state == DogEar.St.FLAP and d.state_f == 18):
		room.step_world()
	c.sim_press(&"block")
	c.sim_held[&"block"] = true
	await steps(16, "block", 1, 0)
	c.sim_held[&"block"] = false
	d = await fresh("nib", 3, 90.0, 22.0)
	while not (d.state == DogEar.St.FLAP and d.state_f == 30):
		room.step_world()
	await steps(30, "hurt", 1, 0)
	d = await fresh("hardcover", 3, 90.0, 22.0)
	d.idle_left = 999
	c.sim_press(&"attack")
	await steps(24, "bash", 1, 0)
	# 4 freed
	d = await fresh("nib", 3, 90.0, 22.0)
	d.hp = 10
	d.idle_left = 999
	c.sim_press(&"attack")
	await steps(170, "freed", 2, 0)
	# 5 asleep / folded / lunge ring, and the library backdrop still
	d = await fresh("nib", 1, 60.0, 60.0)
	await steps(40)
	await shot("still_asleep")
	d = await fresh("nib", 2, 60.0, 40.0)
	await steps(10)
	await shot("still_folded")
	d = await fresh("nib", 3, 40.0, 50.0, true)
	d.lunge_unlocked = true
	while not (d.state == DogEar.St.LUNGE and d.state_f == 14):
		room.step_world()
	await shot("still_lunge_ring_backdrop")
	await steps(40, "lunge", 1, 0)
	print("SHOTS DONE -> ", out)
	get_tree().quit(0)
