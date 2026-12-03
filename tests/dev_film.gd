extends Node
## Dev tool (not a test): plays the opening film and saves a frame at each listed time (seconds).
## xvfb-run godot --path . res://tests/dev_film.tscn -- <out dir> <speed> <t1,t2,...>
var out := "/tmp/film"
var times: Array = []
var film: Node

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: Engine.time_scale = float(a[1])
	if a.size() > 2:
		for s in a[2].split(","): times.append(float(s))
	DirAccess.make_dir_recursive_absolute(out)
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	film = load("res://scenes/opening_film.tscn").instantiate()
	get_tree().root.add_child.call_deferred(film)
	film.finished.connect(func(sk): print("finished skipped=", sk, " cues=", film.cues))

func _process(_d: float) -> void:
	if is_instance_valid(film) and not times.is_empty() and film.t >= times[0]:
		var tt: float = times.pop_front()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/f_%05.1f.png" % [out, tt])
	if times.is_empty() or not is_instance_valid(film):
		if is_instance_valid(film):
			get_tree().quit()
		else:
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/f_end.png" % out)
			print("scene after film: ", get_tree().current_scene.name, " inky ", get_tree().current_scene.inky.feet)
			get_tree().quit()
