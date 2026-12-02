extends Node
## Player settings (autoload "Settings", first in the autoload list so it applies before anything
## plays): volumes, display, text speed and key bindings. Stored in user://settings.cfg and applied
## at boot. The Settings screen (scripts/settings_menu.gd) only edits values through this node.

signal changed(section: String, key: String)

const PATH := "user://settings.cfg"
const BASE := Vector2i(640, 480)  # the game canvas; the window is a whole multiple of it

## Audio buses (default_bus_layout.tres). Every player sets its bus: menu music -> Music, menu
## select and other effects -> SFX, talk blips -> Voice.
const BUSES := {"master": "Master", "music": "Music", "sfx": "SFX", "voice": "Voice"}

const TEXT_SPEEDS := ["slow", "normal", "fast", "instant"]
## Letters per second for the talk box; 0 = the whole line at once.
const CHARS_PER_SECOND := {"slow": 20.0, "normal": 40.0, "fast": 80.0, "instant": 0.0}

## Actions shown on the Controls page, in order, with their labels.
const REBINDABLE := [
	["move_up", "Up"], ["move_down", "Down / Crouch"], ["move_left", "Left"], ["move_right", "Right"],
	["jump", "Jump"], ["interact", "Talk"], ["pause", "Pause"], ["menu_accept", "Confirm"], ["menu_back", "Back"],
]
## Two actions conflict (cannot share a key) when they are used in the same place. Space and Z are
## both Jump (rooms) and Confirm (menus) on purpose, so those two never conflict.
const GROUPS := {
	"rooms": ["move_up", "move_down", "move_left", "move_right", "jump", "interact", "pause"],
	"menus": ["move_up", "move_down", "move_left", "move_right", "menu_accept", "menu_back", "pause"],
}
const KEY_SLOTS := 2  # keyboard keys per action shown and rebindable

const DEFAULTS := {
	"audio": {"master": 1.0, "music": 1.0, "sfx": 1.0, "voice": 1.0},
	"display": {"fullscreen": false, "scale": 2, "vsync": true},
	"text": {"speed": "normal"},
}

var values := {}
## Keyboard physical keycodes per action as the project defines them (captured before any saved
## binding is applied), for Reset to defaults.
var default_keys := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in REBINDABLE:
		default_keys[a[0]] = _keys_of(a[0])
	load_settings()
	# The window may only be resized once the main loop runs.
	apply_display.call_deferred()


# --- values ----------------------------------------------------------------------------------------

func get_value(section: String, key: String):
	return values[section][key]


func set_value(section: String, key: String, v) -> void:
	values[section][key] = v
	match section:
		"audio":
			apply_audio()
		"display":
			apply_display()
	save_settings()
	changed.emit(section, key)


func reset_values() -> void:
	values = DEFAULTS.duplicate(true)


# --- file ------------------------------------------------------------------------------------------

func load_settings() -> void:
	reset_values()
	var cfg := ConfigFile.new()
	var ok := cfg.load(PATH) == OK
	if ok:
		for section in DEFAULTS:
			for key in DEFAULTS[section]:
				var d = DEFAULTS[section][key]
				var v = cfg.get_value(section, key, d)
				if typeof(v) == typeof(d) or (d is float and v is int):
					values[section][key] = v
		values["audio"] = _clamped_audio(values["audio"])
		if not values["text"]["speed"] in TEXT_SPEEDS:
			values["text"]["speed"] = "normal"
	_apply_keys(cfg if ok else null)
	apply_audio()


func save_settings() -> bool:
	var cfg := ConfigFile.new()
	for section in values:
		for key in values[section]:
			cfg.set_value(section, key, values[section][key])
	for a in REBINDABLE:
		cfg.set_value("keys", a[0], _keys_of(a[0]))
	return cfg.save(PATH) == OK


func _clamped_audio(a: Dictionary) -> Dictionary:
	for k in a:
		a[k] = clampf(float(a[k]), 0.0, 1.0)
	return a


# --- audio -----------------------------------------------------------------------------------------

func apply_audio() -> void:
	for key in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[key])
		if bus < 0:
			continue
		var v: float = values["audio"][key]
		AudioServer.set_bus_mute(bus, v <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001)))


# --- display ---------------------------------------------------------------------------------------

## The largest whole multiple of 640x480 that fits the screen's usable area (at least 1).
func max_scale() -> int:
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	if usable.size.x <= 0 or usable.size.y <= 0:
		return 3
	# leave room for the title bar and borders
	return maxi(1, mini(usable.size.x / BASE.x, (usable.size.y - 40) / BASE.y))


func apply_display() -> void:
	var d: Dictionary = values["display"]
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if d["vsync"] else DisplayServer.VSYNC_DISABLED)
	if DisplayServer.get_name() == "headless":
		return
	if d["fullscreen"]:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var s := clampi(int(d["scale"]), 1, max_scale())
	var size := BASE * s
	if DisplayServer.window_get_size() != size:
		DisplayServer.window_set_size(size)
		var screen := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen)
		DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)


# --- text ------------------------------------------------------------------------------------------

func text_chars_per_second() -> float:
	return CHARS_PER_SECOND[values["text"]["speed"]]


# --- keys ------------------------------------------------------------------------------------------

## Physical keycodes of the action's keyboard events, in InputMap order.
func _keys_of(action: String) -> Array:
	var out := []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			out.append(int(e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode))
	return out


func keys_of(action: String) -> Array:
	return _keys_of(action)


## Replaces the action's keyboard events with `keys` (gamepad and other events stay).
func _set_keys(action: String, keys: Array) -> void:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			InputMap.action_erase_event(action, e)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k) as Key
		InputMap.action_add_event(action, ev)


func _apply_keys(cfg: ConfigFile) -> void:
	for a in REBINDABLE:
		var keys: Array = default_keys[a[0]]
		if cfg != null and cfg.has_section_key("keys", a[0]):
			var saved = cfg.get_value("keys", a[0])
			if saved is Array and saved.all(func(k): return (k is int) and k > 0):
				keys = saved
		_set_keys(a[0], keys)


func conflicts(a: String, b: String) -> bool:
	if a == b:
		return false
	for g in GROUPS.values():
		if a in g and b in g:
			return true
	return false


## Binds `keycode` (physical) to key slot `slot` of `action`. Another action that conflicts and
## already uses that key gets this slot's old key instead (a swap), so no key is ever lost or doubled.
func rebind(action: String, slot: int, keycode: int) -> void:
	var keys := _keys_of(action)
	var old := int(keys[slot]) if slot < keys.size() else 0
	if keycode == old:
		return
	var j := keys.find(keycode)
	if j >= 0:  # already in this action's other slot: the two slots swap
		if old != 0:
			keys[j] = old
		else:
			keys.remove_at(j)
			slot = mini(slot, keys.size())
	for other in REBINDABLE:
		var o: String = other[0]
		if not conflicts(action, o):
			continue
		var ok := _keys_of(o)
		var i := ok.find(keycode)
		if i >= 0:
			if old != 0 and not old in ok and not _used_by_conflicting(o, old, action):
				ok[i] = old
			else:
				ok.remove_at(i)
			_set_keys(o, ok)
	if slot < keys.size():
		keys[slot] = keycode
	else:
		keys.append(keycode)
	_set_keys(action, keys)
	save_settings()
	changed.emit("keys", action)


## True when `keycode` is bound to an action that conflicts with `action` (ignoring `except`).
func _used_by_conflicting(action: String, keycode: int, except: String) -> bool:
	for other in REBINDABLE:
		if other[0] != except and conflicts(action, other[0]) and keycode in _keys_of(other[0]):
			return true
	return false


func reset_keys() -> void:
	for a in REBINDABLE:
		_set_keys(a[0], default_keys[a[0]])
	save_settings()
	changed.emit("keys", "")


## Short label for a physical keycode, as printed on the player's keyboard layout.
func key_label(keycode: int) -> String:
	var k := keycode as Key
	if DisplayServer.get_name() != "headless":
		var mapped := DisplayServer.keyboard_get_keycode_from_physical(k)
		if mapped != KEY_NONE:
			k = mapped
	var s := OS.get_keycode_string(k)
	const SHORT := {"Escape": "Esc", "Backspace": "Bksp", "BackSpace": "Bksp", "Enter": "Enter",
		"Kp Enter": "Num Ent", "Shift": "Shift", "Ctrl": "Ctrl", "Control": "Ctrl", "PageUp": "PgUp",
		"PageDown": "PgDn", "Delete": "Del", "Insert": "Ins", "CapsLock": "Caps", "Quoteleft": "`"}
	return SHORT.get(s, s)


## Label of the first gamepad button bound to the action ("" if none).
func pad_label(action: String) -> String:
	const NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_SHOULDER: "LB",
		JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-pad Up", JOY_BUTTON_DPAD_DOWN: "D-pad Down",
		JOY_BUTTON_DPAD_LEFT: "D-pad Left", JOY_BUTTON_DPAD_RIGHT: "D-pad Right"}
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			return NAMES.get(e.button_index, "Button %d" % e.button_index)
	return ""
