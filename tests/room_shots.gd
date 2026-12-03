extends Node
## Screenshots of rooms (needs a display): godot --path . res://tests/room_shots.tscn -- --out=/abs/dir --rooms=a,b
var out := "user://room_shots"
var rooms := ["region1_forest", "region1_forest2", "region1_ruin", "region1_ruin2", "region1_boss"]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--rooms="):
			rooms = a.substr(8).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	for r in rooms:
		SceneManager.goto(r, "from_west")
		while SceneManager.busy or get_tree().current_scene == self:
			await get_tree().process_frame
		for i in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(r + ".png"))
	print("ROOM SHOTS DONE")
	get_tree().quit(0)
