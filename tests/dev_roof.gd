extends Node
## Dev tool (not a test): runs the Moon Roof, plays a short scripted route and saves screenshots.
## xvfb-run godot --path . res://tests/dev_roof.tscn -- <out dir>
var out := "/tmp/roof"

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	if get_parent() != get_tree().root:
		var me: Node = load("res://tests/dev_roof.gd").new()
		get_tree().root.add_child.call_deferred(me)
		return
	_run.call_deferred()

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func hold(action: String, t: float) -> void:
	Input.action_press(action)
	await get_tree().create_timer(t).timeout
	Input.action_release(action)

func tap(action: String) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(0.1).timeout
	var r := InputEventAction.new(); r.action = action; r.pressed = false
	Input.parse_input_event(r)
	await get_tree().create_timer(0.1).timeout

func _run() -> void:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	SceneManager.goto("moon_roof", "start")
	await get_tree().create_timer(1.2).timeout
	print("scene ", get_tree().current_scene)
	await shot("01_start")
	print("shot ok")
	var room = get_tree().current_scene
	Input.action_press("move_right")
	while room.inky.feet.x < 150: await get_tree().process_frame
	await shot("02_mid")
	while room.inky.feet.x < 236: await get_tree().process_frame
	Input.action_press("jump")
	await get_tree().create_timer(0.55).timeout
	Input.action_release("jump")
	Input.action_release("move_right")
	await get_tree().create_timer(0.6).timeout
	await shot("04_on_ledge")
	print("feet ", room.inky.feet, " talk ", Talk.active)
	if Talk.active:
		await get_tree().create_timer(1.5).timeout
		await shot("05_r2")
		await tap("interact"); await tap("interact")
		await get_tree().create_timer(0.6).timeout
	await tap("interact")
	await get_tree().create_timer(1.0).timeout
	await shot("06_page")
	print("has_page ", room.has_page)
	Input.action_press("move_left")
	while room.inky.feet.x > 190: await get_tree().process_frame
	Input.action_release("move_left")
	await shot("07_back")
	await tap("interact")
	await get_tree().create_timer(1.6).timeout
	await shot("08_t1")
	await tap("interact"); await tap("interact"); await get_tree().create_timer(1.6).timeout
	await tap("interact"); await tap("interact")
	await get_tree().create_timer(2.2).timeout
	await shot("09_skylight")
	await tap("interact"); await tap("interact")
	await get_tree().create_timer(0.8).timeout
	Input.action_press("move_left")
	while room.inky.feet.x > 36: await get_tree().process_frame
	Input.action_release("move_left")
	await get_tree().create_timer(0.3).timeout
	await shot("10_at_skylight")
	print("open ", room.skylight_open, " feet ", room.inky.feet)
	await tap("move_down")
	await get_tree().create_timer(0.35).timeout
	await shot("11_drop")
	await get_tree().create_timer(1.5).timeout
	await shot("12_loft")
	print("scene ", get_tree().current_scene.name)
	get_tree().quit()

