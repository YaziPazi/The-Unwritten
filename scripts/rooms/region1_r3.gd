extends Region1Room
## R3, the collapsed reading hall: the Overdue (miniboss.md). One screen, camera locked.
## Flow: Inky passes x 70 -> the heap wakes, its bark, the name card, Inky's bark (skipped on a retry:
## flag boss1_seen) -> the fight -> last hit: its last bark, the heap sags, the small book lies there ->
## Inky touches the book: boss_book_freed, his bark, BOOK RECOVERED, flag mission1_book -> the hall's
## reading lamp lights -> resting there saves and fades home to the Librarian's desk (so does walking out).
## PLACEHOLDER: the boss is a PlaceholderFoe (no attacks) and there is no sting.
## The combat build replaces the fight; keep the flags and the after-fight sequence (or call
## `boss_defeated()` from the real boss).

const BOSS_X := 140.0
const TRIGGER_X := 70.0
const LAMP_AT := Vector2(84, 96)  # the hall's own reading lamp (top-left of its 24x44 sprite)
const LAMP_X := 96.0

var _boss: PlaceholderFoe
var _lamp: ReadingLamp
var _seal: Sprite2D  # the roots over the entrance during the fight
var _book_ready := false
var _busy := false


func _build() -> void:
	setup("r3")
	checkpoint = false  # a defeat goes back to the lamp in R2
	_seal = Sprite2D.new()
	_seal.texture = ROOTS
	_seal.centered = false
	_seal.region_enabled = true
	_seal.region_rect = Rect2(0, 0, 24, 44)
	_seal.scale = Vector2(S, S)
	_seal.position = Vector2(2, 96) * S
	add_child(_seal)
	_lamp = add_lamp(LAMP_AT, "", Story.has_flag("mission1_book"))
	_lamp.rested.connect(_go_home)
	if Story.has_flag("boss1_defeated"):
		_boss = PlaceholderFoe.new("overdue", Vector2(BOSS_X, floor_y), 1)
		add_child(_boss)
		_boss.alive = false
		_boss._awake = true
		_boss._die = 5.0
		_boss.visible = not Story.has_flag("mission1_book")
		_book_ready = not Story.has_flag("mission1_book")
	else:
		_boss = add_foe("overdue", BOSS_X, 12)
		_boss.phase2.connect(_phase2)
		_boss.low.connect(func(): Story.bark_at(self, "OV-low", Vector2(BOSS_X, floor_y - 66)))
	finish()


func _seal_entrance(shut: bool) -> void:
	for frame in ([1, 2, 3] if shut else [2, 1, 0]):
		await get_tree().create_timer(0.11).timeout
		_seal.region_rect = Rect2(frame * 24, 0, 24, 44)


func hide_objective() -> bool:
	return _busy


func _room_step(_delta: float) -> void:
	if _busy:
		return
	if not Story.has_flag("boss1_defeated") and not _boss._awake and inky.feet.x > TRIGGER_X:
		_intro()
	elif _book_ready and absf(inky.feet.x - BOSS_X) < 8.0:
		_pick_up()


func _intro() -> void:
	_busy = true
	cutscene = true
	var retry := Story.has_flag("boss1_seen")
	_boss.wake()
	_seal_entrance(true)
	if not retry:
		Story.set_flag("boss1_seen")
		await get_tree().create_timer(0.8).timeout
		Story.bark_at(self, "OV-B1", Vector2(BOSS_X, floor_y - 66))
		await get_tree().create_timer(1.6).timeout
		await Banner.show_on(self, "THE OVERDUE", 1.5).done
		bark_once("OV-B1-inky")
	else:
		await get_tree().create_timer(0.5).timeout
	cutscene = false
	_busy = false


func _phase2() -> void:
	Story.bark_at(self, "OV-B2", Vector2(BOSS_X, floor_y - 66))
	await get_tree().create_timer(1.8).timeout
	bark_once("OV-B2-inky")


func _physics_process(delta: float) -> void:
	super(delta)
	if input_blocked():
		return
	# The entrance (the layout's door): walking into the west wall leaves, unless the roots hold it.
	if inky.feet.x <= inky.walk_min + 0.5 and Input.is_action_pressed("move_left"):
		if Story.has_flag("mission1_book"):
			_go_home()
		elif not (_boss._awake and _boss.alive):
			var door: Dictionary = layout["doors"]["entrance"]
			SceneManager.goto(door["target"], door["spawn"])


func _try_doors() -> void:
	pass


func _cleared() -> void:
	boss_defeated()


## The fight is won (the real boss calls this too).
func boss_defeated() -> void:
	Story.set_flag("boss1_defeated")
	Story.bark_at(self, "OV-B3", Vector2(BOSS_X, floor_y - 60))
	_seal_entrance(false)
	await get_tree().create_timer(1.6).timeout
	_book_ready = true


func _pick_up() -> void:
	_book_ready = false
	_busy = true
	await Story.say("boss_book_freed")
	cutscene = true
	_boss.visible = false
	bark_once("OV-B4")
	await get_tree().create_timer(1.4).timeout
	await Banner.show_on(self, str(Story.card("book_recovered").get("title", "BOOK RECOVERED")), 2.0, 60.0).done
	Story.set_flag("mission1_book")
	# The hall's reading lamp lights itself ("can you leave the light on?").
	set_lamp_lit(true)
	cutscene = false
	_busy = false


## Home with the book: a fade straight to the Librarian's desk.
func _go_home() -> void:
	SceneManager.goto("library", "desk_return")
