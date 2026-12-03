extends CanvasLayer
## Talk scenes (autoload "Talk"), drawn in the 320x240 UI space and shown at 2x.
## The room dims, the speaker's big portrait slides in from the right (0.25 s, ease-out, whole
## pixels) and the 9-slice text box sits in front of it. Only one portrait is ever on screen: when
## the speaker changes, the old portrait slides out before the new one slides in.
## The text types out at the Settings text speed (normal: 40 letters/s; instant shows it at once); F (interact) finishes the line, then goes to the next one.
## While a line types, the speaker's talk blip plays (HANDOFF.md, "Talk blips").
## A "\n" in a line's text is a forced line break; long lines still wrap at TEXT_WRAP.
## A line with "portrait": false keeps its speaker's blips but shows no portrait and no tail
## (an off-screen voice, or a speaker already visible in the room).
## line_typed(index, skipped) fires when a line has finished typing, so cutscenes can hang events on it.
## Layout measured from references/previews/rooms/talk_mockup_*_3x.png.

signal finished
## A line has finished typing: `index` is its position in the Array given to start() (not the page
## number when a long line is paged); `skipped` is true when F cut the typing short. Fires once per
## line, when its last page has typed, before the continue arrow shows.
signal line_typed(index: int, skipped: bool)
## A line with "prompt": <id> was answered: `index` is the chosen option (0 = the first). Also in `choice`.
signal chosen(index: int)

const SCREEN := Vector2i(320, 240)
const BOX_RECT := Rect2i(6, 180, 190, 54)
const BOX_MARGIN := 8
const TAIL_POS := Vector2i(195, 194)
const TEXT_POS := Vector2i(15, 190)
const TEXT_WRAP := 172
const MAX_ROWS := 3  # a 4th row would sit on the box's bottom border and the continue arrow
const ARROW_POS := Vector2i(181, 224)
const INK := Color("2a1c2a")
const DIM_COLOR := Color("0b0810")
const DIM_ALPHA := 0.47
const DIM_STEPS := 6
const SLIDE_TIME := 0.25
const ARROW_FRAME_TIME := 0.25
const BLIP_VOLUME := 0.5
const BLIP_INTERVAL := 0.1  # bartender and Shroomy: one blip every 0.1 s, overlapping
const LIBRARIAN_EVERY := 3  # the Librarian: every 3rd letter, random file, pitch +-8 %
const LIBRARIAN_PITCH := 0.08
const BLIPS := "res://audio/_placeholders_noncommercial/"
# Inky: no portrait. One soft blip every 2nd letter (pitch +-8 %); a "." is silent and holds the typing
# for INKY_DOT_HOLD. While he answers a portrait speaker, that portrait stays, dropped and dimmed.
const INKY_BLIPS := ["res://audio/opening/inky_blip_candidate_01.ogg"]
const INKY_EVERY := 2
const INKY_PITCH := 0.08
const INKY_DOT_HOLD := 0.16
const LISTEN_DROP := 4
const LISTEN_DIM := 0.6
const PROMPT_W := 70

const BOX: Texture2D = preload("res://art/ui/dialogue/dialogue_box_9slice_48.png")
const TAIL: Texture2D = preload("res://art/ui/dialogue/dialogue_tail.png")
const ARROWS := [preload("res://art/ui/dialogue/continue_arrow_0.png"), preload("res://art/ui/dialogue/continue_arrow_1.png")]
const FONT_TEX: Texture2D = preload("res://art/title/ui_font.png")
const FONT: JSON = preload("res://data/ui_font.json")
const LIBRARIAN_LOOP: JSON = preload("res://art/characters/librarian/librarian_reading_loop.json")

# Portraits: x is the left edge on the 320x240 screen; all are bottom-anchored on y 240.
# The Librarian has no portrait art yet, so their breathing sheet stands in at 2x (as the earlier build did).
const PORTRAITS := {
	"bartender": {"texture": preload("res://art/characters/bar_duo/portraits/bartender_portrait.png"), "x": 127},
	"shroomy": {"texture": preload("res://art/characters/bar_duo/portraits/apprentice_portrait.png"), "x": 187},
	"librarian": {"texture": preload("res://art/characters/librarian/librarian_breathing.png"),
			"frame": Vector2i(136, 116), "frames": 6, "scale": 2, "bottom_pad": 3, "x": 56},
}

enum State { IDLE, SLIDE_IN, TYPING, WAITING, SLIDE_OUT, CLOSING }

var active := false  # true from start() until the closing fade has finished
var choice := -1  # the option picked at the last prompt (-1 = none yet)

var _state := State.IDLE
var _lines: Array = []
var _line := 0
var _speaker := ""  # speaker whose portrait is on screen ("" = none)
var _voice := ""  # speaker of the current line: whose blips play ("" = none)
var _tail := false  # draw the box tail for the current line
var _portrait_x := float(SCREEN.x)
var _slide_from := 0.0
var _slide_to := 0.0
var _t := 0.0
var _dim_step := 0
var _chars := 0.0
var _shown := 0  # letters shown so far in the current line
var _arrow_t := 0.0
var _start_frame := -1
var _layout: Array = []  # [char, x, y] per character of the current line
var _blip_t := 0.0
var _letters := 0  # letters typed in the current line (for the Librarian's every-3rd rule)
var _blips: Array[AudioStreamPlayer] = []
var _breath_frame := 0
var _breath_t := 0.0
var _rng := RandomNumberGenerator.new()
var _streams := {}
var _hold := 0.0  # typing pause (Inky's dots)
var _auto_t := -1.0  # >= 0: seconds until an auto_next line goes on by itself
var _options: Array = []  # the current line's prompt options ([] = none)
var _option := 0

@onready var _ui: Node2D = $Ui


func _ready() -> void:
	_ui.draw.connect(_draw_ui)
	_streams["bartender"] = _load_blips(["bartender_blip.ogg"])
	_streams["shroomy"] = _load_blips(["shroomy_blip.ogg"])
	_streams["librarian"] = _load_blips(range(1, 7).map(func(i): return "librarian_blip_%02d.ogg" % i))
	_streams["inky"] = []
	for f in INKY_BLIPS:
		if ResourceLoader.exists(f):
			_streams["inky"].append(load(f))


## The blips are non-commercial placeholders that export builds leave out: talk stays silent then.
func _load_blips(files: Array) -> Array:
	var out := []
	for f in files:
		if ResourceLoader.exists(BLIPS + f):
			out.append(load(BLIPS + f))
	return out


## Plays a conversation: an Array of {"speaker": "librarian" | "bartender" | "shroomy" | "inky" | "", "text": ...}.
## "inky": no portrait (the portrait already on screen stays, dimmed), his own blips, dots pause.
## Optional per line: "auto_next": true (+ "hold": seconds) goes on by itself (a talked-over line);
## "prompt": <id in the dialogue file's "prompts"> shows options after the line (see `chosen`, `choice`).
## A speaker of "" shows the box with no portrait and no blips (room messages).
## Optional per line: "portrait": false (blips play, no portrait, no tail). "text" may contain "\n".
func start(lines: Array) -> void:
	if active or lines.is_empty():
		return
	active = true
	_lines = _paginate(lines)
	_line = 0
	_speaker = ""
	_voice = ""
	_dim_step = 0
	_start_frame = Engine.get_process_frames()
	_begin_line()


## The speaker whose line is typing right now ("" when nobody is): NPCs play their talk loop on it.
func speaking() -> String:
	return _voice if active and _state == State.TYPING else ""


func _begin_line() -> void:
	var line: Dictionary = _lines[_line]
	var who: String = _portrait_of(line)
	_voice = line.get("speaker", "")
	_tail = _voice != "" and _voice != "inky" and line.get("portrait", true) and PORTRAITS.has(_voice)
	_hold = 0.0
	_auto_t = -1.0
	_options = []
	_layout = _layout_text(_smart_quotes(line["text"]))
	_chars = 0.0
	_shown = 0
	_letters = 0
	_blip_t = 0.0
	if who != _speaker and _speaker != "":
		_slide(State.SLIDE_OUT, _portrait_x, SCREEN.x)
	elif who != _speaker:
		_speaker = who
		_enter_portrait()
	else:
		_state = State.TYPING


## The portrait a line wants on screen: its speaker, or "" when it has "portrait": false.
func _portrait_of(line: Dictionary) -> String:
	var who: String = line.get("speaker", "")
	if who == "inky":
		return _speaker  # he has no portrait: whoever he is talking to stays on screen, listening
	if not PORTRAITS.has(who):
		return ""
	return who if line.get("portrait", true) else ""


func _enter_portrait() -> void:
	if _speaker == "" or not PORTRAITS.has(_speaker):
		_state = State.TYPING
		return
	_slide(State.SLIDE_IN, SCREEN.x, PORTRAITS[_speaker]["x"])


func _slide(state: State, from: float, to: float) -> void:
	_state = state
	_slide_from = from
	_slide_to = to
	_portrait_x = from
	_t = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if _state == State.WAITING and not _options.is_empty():
		_prompt_input(event)
		return
	if not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if Engine.get_process_frames() == _start_frame:
		return  # the press that opened the talk
	match _state:
		State.TYPING:
			_chars = _layout.size()
			_finish_typing(true)
		State.WAITING:
			_next()


## A prompt is on screen: Up/Down (or Left/Right) move, interact or confirm picks.
func _prompt_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	for a in ["move_up", "move_left", "ui_up", "ui_left"]:
		if event.is_action_pressed(a):
			_option = maxi(_option - 1, 0)
			get_viewport().set_input_as_handled()
			return
	for a in ["move_down", "move_right", "ui_down", "ui_right"]:
		if event.is_action_pressed(a):
			_option = mini(_option + 1, _options.size() - 1)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if Engine.get_process_frames() == _start_frame:
			return
		choice = _option
		_options = []
		chosen.emit(choice)
		_next()


func _next() -> void:
	_auto_t = -1.0
	_line += 1
	if _line < _lines.size():
		_begin_line()
		return
	_layout = []
	if _speaker != "" and PORTRAITS.has(_speaker):
		_slide(State.CLOSING, _portrait_x, SCREEN.x)
	else:
		_state = State.CLOSING
		_t = SLIDE_TIME


func _finish_typing(skipped := false) -> void:
	_shown = _layout.size()
	_state = State.WAITING
	_arrow_t = 0.0
	_stop_blips()
	var line: Dictionary = _lines[_line]
	if line.get("_last", true):
		if line.has("prompt") or line.has("prompt_options"):
			_options = line["prompt_options"] if line.has("prompt_options") else Story.prompt_options(str(line["prompt"]))
			_option = 0
			choice = -1
		elif line.get("auto_next", false):
			_auto_t = float(line.get("hold", 0.0))  # a talked-over line: the next one cuts in
		line_typed.emit(int(line.get("_src", _line)), skipped)


func _process(delta: float) -> void:
	if not active:
		return
	_step_breath(delta)
	match _state:
		State.SLIDE_IN, State.SLIDE_OUT, State.CLOSING:
			_t += delta
			var k := minf(_t / SLIDE_TIME, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)  # ease-out
			_portrait_x = roundf(lerpf(_slide_from, _slide_to, e))
			if _state != State.CLOSING:
				_dim_step = mini(_dim_step + 1, DIM_STEPS)
			else:
				_dim_step = int(roundf(DIM_STEPS * (1.0 - k)))
			if k >= 1.0:
				_end_slide()
		State.TYPING:
			_dim_step = mini(_dim_step + 1, DIM_STEPS)
			_type(delta)
		State.WAITING:
			_arrow_t += delta
			if _auto_t >= 0.0:
				_auto_t -= delta
				if _auto_t < 0.0:
					_next()
	_ui.queue_redraw()


func _end_slide() -> void:
	match _state:
		State.SLIDE_IN:
			_state = State.TYPING
		State.SLIDE_OUT:
			_speaker = _portrait_of(_lines[_line])
			_enter_portrait()
		State.CLOSING:
			_state = State.IDLE
			_speaker = ""
			_voice = ""
			active = false
			_ui.queue_redraw()
			finished.emit()


func _type(delta: float) -> void:
	var before := _shown
	var cps := Settings.text_chars_per_second()  # Settings > Text speed; 0 = instant
	if _voice == "inky" and cps > 0.0:
		_type_inky(delta, cps)
		return
	_chars = _layout.size() if cps <= 0.0 else minf(_chars + delta * cps, _layout.size())
	_shown = int(_chars)
	if _voice == "librarian":
		for i in range(before, _shown):
			var c: String = _layout[i][0]
			if _is_letter(c):
				_letters += 1
				if _letters % LIBRARIAN_EVERY == 1:  # the first letter, then every 3rd
					_blip("librarian", 1.0 + _rng.randf_range(-LIBRARIAN_PITCH, LIBRARIAN_PITCH))
	elif _voice in ["bartender", "shroomy"]:
		_blip_t -= delta
		if _blip_t <= 0.0:
			_blip(_voice, 1.0)
			_blip_t += BLIP_INTERVAL
	if _shown >= _layout.size():
		_finish_typing()


## Inky types letter by letter so each "." can hold the line for a moment (his "..." is a real pause).
func _type_inky(delta: float, cps: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		return
	_chars = minf(_chars + delta * cps, _layout.size())
	while _shown < int(_chars):
		var c: String = _layout[_shown][0]
		_shown += 1
		if c == "." or c == "…":
			_hold = INKY_DOT_HOLD
			_chars = _shown
			break
		if _is_letter(c):
			_letters += 1
			if _letters % INKY_EVERY == 1:
				_blip("inky", 1.0 + _rng.randf_range(-INKY_PITCH, INKY_PITCH))
	if _shown >= _layout.size() and _hold <= 0.0:
		_finish_typing()


func _blip(who: String, pitch: float) -> void:
	var pool: Array = _streams.get(who, [])
	if pool.is_empty():
		return
	var p := AudioStreamPlayer.new()
	p.stream = pool[_rng.randi() % pool.size()]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(BLIP_VOLUME)
	p.bus = &"Voice"
	add_child(p)
	_blips.append(p)
	p.finished.connect(func():
		_blips.erase(p)
		p.queue_free())
	p.play()


func _stop_blips() -> void:
	for p in _blips:
		p.stop()
		p.queue_free()
	_blips.clear()


func _is_letter(c: String) -> bool:
	return c.to_lower() != c.to_upper() or (c >= "0" and c <= "9")


func _step_breath(delta: float) -> void:
	var ms: Array = LIBRARIAN_LOOP.data["breathing_ms"]
	_breath_t += delta * 1000.0
	while _breath_t >= float(ms[_breath_frame]):
		_breath_t -= float(ms[_breath_frame])
		_breath_frame = (_breath_frame + 1) % ms.size()


# --- Text --------------------------------------------------------------------------------------

## Straight quotes become the font's curly ones (ui_font_data.md: opening after a line start, space,
## "(", "[", "-" or an em dash; closing otherwise). An apostrophe is the closing single quote.
func _smart_quotes(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		if c == "'" or c == "\"":
			var prev := text[i - 1] if i > 0 else " "
			var opening := prev in [" ", "(", "[", "-", "—", "\n"]
			if c == "'":
				c = "‘" if opening else "’"
			else:
				c = "“" if opening else "”"
		out += c
	return out


func _glyph(c: String) -> Array:
	var g: Dictionary = FONT.data["glyphs"]
	return g.get(c, g[FONT.data["fallback"]])


## Splits any line longer than MAX_ROWS rows into pages; each page is shown as its own line (same
## speaker, so the portrait stays and F goes to the next page). A page ends after its last forced
## break ("\n") or full sentence when it has one, so no page is left with a single orphaned word.
## Each page keeps "_src" (its index in the caller's Array) and "_last" (true on the line's last page).
func _paginate(lines: Array) -> Array:
	var out := []
	for src in lines.size():
		var l: Dictionary = lines[src]
		var first := out.size()
		var page: Array[String] = []
		for word in _tokens(str(l["text"])):
			if not page.is_empty() and word != "\n" and _rows(_join(page + [word])) > MAX_ROWS:
				var cut := page.size()
				for i in range(page.size() - 1, 0, -1):
					if page[i - 1] == "\n" or page[i - 1].right(1) in [".", "!", "?"]:
						cut = i
						break
				out.append(_page(l, src, page.slice(0, cut)))
				page = page.slice(cut)
				while not page.is_empty() and page[0] == "\n":
					page.remove_at(0)
			page.append(word)
		out.append(_page(l, src, page))
		for i in range(first, out.size()):
			out[i]["_last"] = i == out.size() - 1
	return out


## Words of a text, with each forced break as its own "\n" token.
func _tokens(text: String) -> Array[String]:
	var out: Array[String] = []
	var rows := text.replace("\r\n", "\n").split("\n")
	for r in rows.size():
		if r > 0:
			out.append("\n")
		for word in rows[r].split(" "):
			out.append(word)
	return out


## Joins tokens back into text: words with spaces, no space around a "\n".
func _join(tokens: Array) -> String:
	var text := ""
	for i in tokens.size():
		if i > 0 and tokens[i] != "\n" and tokens[i - 1] != "\n":
			text += " "
		text += tokens[i]
	return text


func _page(line: Dictionary, src: int, tokens: Array) -> Dictionary:
	while not tokens.is_empty() and tokens[tokens.size() - 1] == "\n":
		tokens.pop_back()
	var d := line.duplicate()
	d["text"] = _join(tokens)
	d["_src"] = src
	return d


func _rows(text: String) -> int:
	var lay := _layout_text(_smart_quotes(text))
	return 0 if lay.is_empty() else int(lay[lay.size() - 1][2]) / int(FONT.data["lineAdvance"]) + 1


## Lays the line out word by word, wrapping at TEXT_WRAP px. A "\n" starts a new row (it stays in the
## layout as one undrawn character, so typing pauses on it for one letter's time, like a space).
## Returns [char, x, y] per character.
func _layout_text(text: String) -> Array:
	var out := []
	var x := 0
	var y := 0
	var advance := int(FONT.data["lineAdvance"])
	var space := int(_glyph(" ")[2]) + 1
	var rows := text.replace("\r\n", "\n").split("\n")
	for r in rows.size():
		if r > 0:
			out.append(["\n", x, y])
			x = 0
			y += advance
		for word in rows[r].split(" "):
			var w := 0
			for c in word:
				w += int(_glyph(c)[2]) + 1
			if x > 0 and x + space + w - 1 > TEXT_WRAP:  # the space before the word counts too
				x = 0
				y += advance
			elif x > 0:
				out.append([" ", x, y])
				x += space
			for c in word:
				out.append([c, x, y])
				x += int(_glyph(c)[2]) + 1
	return out


# --- Drawing (320x240 space; the Ui node is scaled 2x) ------------------------------------------

func _draw_ui() -> void:
	if not active:
		return
	_ui.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(DIM_COLOR, DIM_ALPHA * _dim_step / DIM_STEPS))
	if _speaker != "" and PORTRAITS.has(_speaker):
		_draw_portrait(PORTRAITS[_speaker], _voice == "inky" and _state != State.CLOSING)
	if _state == State.CLOSING:
		return
	_draw_box(BOX_RECT)
	if _tail:
		_ui.draw_texture(TAIL, Vector2(TAIL_POS))
	for i in mini(_shown, _layout.size()):
		var ch: Array = _layout[i]
		if ch[0] == " " or ch[0] == "\n":
			continue
		var g := _glyph(ch[0])
		_ui.draw_texture_rect_region(FONT_TEX, Rect2(TEXT_POS.x + ch[1], TEXT_POS.y + ch[2] - 2, g[2], 10),
				Rect2(g[0], g[1], g[2], 10), INK)
	if _state == State.WAITING and not _options.is_empty():
		_draw_prompt()
	elif _state == State.WAITING and _auto_t < 0.0:
		_ui.draw_texture(ARROWS[int(_arrow_t / ARROW_FRAME_TIME) % 2], Vector2(ARROW_POS))


## The options of a prompt: a small box sitting on the talk box's top-right corner, one option per row,
## a blinking mark before the selected one.
func _draw_prompt() -> void:
	var advance := int(FONT.data["lineAdvance"])
	var h := 12 + advance * _options.size()
	var r := Rect2i(BOX_RECT.end.x - PROMPT_W - 4, BOX_RECT.position.y - h + 6, PROMPT_W, h)
	_draw_box(r)
	for i in _options.size():
		var pos := Vector2(r.position.x + 15, r.position.y + 7 + i * advance)
		PixelText.draw(_ui, pos, str(_options[i]), INK)
		if i == _option and int(_arrow_t / ARROW_FRAME_TIME) % 4 != 3:
			for k in 3:  # a small right-pointing triangle
				_ui.draw_rect(Rect2(pos.x - 7 + k, pos.y + 1 + k, 1, 5 - 2 * k), INK)


func _draw_portrait(p: Dictionary, listening := false) -> void:
	var tex: Texture2D = p["texture"]
	var zoom := int(p.get("scale", 1))
	var region := Rect2(Vector2.ZERO, tex.get_size())
	if p.has("frame"):
		var f: Vector2i = p["frame"]
		region = Rect2(_breath_frame % int(p["frames"]) * f.x, 0, f.x, f.y)
	var size := region.size * zoom
	var y := SCREEN.y - size.y + int(p.get("bottom_pad", 0)) * zoom
	if listening:
		y += LISTEN_DROP
	var tint := Color(LISTEN_DIM, LISTEN_DIM, LISTEN_DIM) if listening else Color.WHITE
	_ui.draw_texture_rect_region(tex, Rect2(Vector2(_portrait_x, y), size), region, tint)


func _draw_box(r: Rect2i) -> void:
	var m := BOX_MARGIN
	var src: Vector2 = BOX.get_size()
	var xs := [0, m, src.x - m, src.x]
	var ys := [0, m, src.y - m, src.y]
	var dx := [r.position.x, r.position.x + m, r.end.x - m, r.end.x]
	var dy := [r.position.y, r.position.y + m, r.end.y - m, r.end.y]
	for j in 3:
		for i in 3:
			_ui.draw_texture_rect_region(BOX, Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j]),
					Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]))
