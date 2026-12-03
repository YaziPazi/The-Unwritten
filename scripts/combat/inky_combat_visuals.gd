class_name InkyCombatVisuals
extends Node2D
## Inky's combat look (design v2, section 7), from the animator's sheets in art/combat/inky/:
## - combat poses (guard, thrusts, riposte, bash, throw, catch, hurt, guard break, raise) are frames of
##   inky_combat_sheet.png, chosen through its pose_map from the item's visual_pose() key;
## - everywhere else his normal HKM frames play and the item hangs from the per-frame hand point in
##   inky_hkm_hand_points.json.
## The item sprite sits with its grip pixel (art/combat/items/items.json) on the hand point (the top-left
## pixel of the 2x2 hand), behind or in front of the body, with the 2x2 nub over the grip when the pose
## says so. His head pixels are never changed. Also: the white-out and eyes-only flashes (shader uniforms
## on his sprite), the opening shine (V7) and the Hardcover ready tick (V13).
## A child of Inky; sync() runs at the end of InkyHkm._sync().

const ITEMS_DATA: JSON = preload("res://art/combat/items/items.json")
const SHEET: Texture2D = preload("res://art/combat/inky/inky_combat_sheet.png")
const SHEET_DATA: JSON = preload("res://art/combat/inky/inky_combat_sheet.json")
const HANDS: JSON = preload("res://art/combat/inky/inky_hkm_hand_points.json")
const DIR := "res://art/combat/items/"
const GLINT := Color8(0xb6, 0xdc, 0xf6)

var inky: InkyHkm
var comp: CombatComponent
var reduce_flashes := false
## Set by the starter scene / pick-up beats: "raise" frame 0 or 1 (-1 = off).
var raise_frame := -1
## Overrides the item shown in the raise pose (the mission book): a Texture2D, or null.
var raise_item: Texture2D = null

var _tex := {}
var _grip := {}
var _item_sprite: LitSprite
var _nub: LitSprite
var _glint: Sprite2D
var _anims := {}
var _pose_map := {}
var _hand := {}
var _low := {}
var _carry := {}
var _t := 0
var _item_px: Array = []
var _item_name := ""
var _hand_cell := Vector2(15, 21)


func _ready() -> void:
	var items: Dictionary = ITEMS_DATA.data["items"]
	for n in items:
		if ResourceLoader.exists(DIR + n + ".png"):
			_tex[n] = load(DIR + n + ".png")
			_grip[n] = Vector2(items[n]["grip"][0], items[n]["grip"][1])
	_anims = SHEET_DATA.data["anims"]
	_pose_map = SHEET_DATA.data["pose_map"]
	_hand = HANDS.data["hand"]
	_low = HANDS.data["low"]
	_carry = HANDS.data["carry"]
	_item_sprite = LitSprite.new()
	_item_sprite.scale = Vector2.ONE  # this node is already at 3x
	add_child(_item_sprite)
	_nub = LitSprite.new()
	_nub.scale = Vector2.ONE
	_nub.texture = _tex["nub"]
	add_child(_nub)
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, GLINT)
	_glint = Sprite2D.new()
	_glint.texture = ImageTexture.create_from_image(img)
	_glint.centered = false
	_glint.z_index = 3
	add_child(_glint)
	scale = Vector2(Room.S, Room.S)


## Cell px (facing right) -> this node's local px, mirrored with Inky (the cell mirrors as a whole).
func _cell_to_local(c: Vector2, w: float, flip: bool) -> Vector2:
	var x := c.x
	if flip:
		x = 24.0 - c.x - w
	return Vector2(x - InkyHkm.ANCHOR.x, c.y - InkyHkm.ANCHOR.y)


## [anim, frame] in the combat sheet for the current state, or [] for his normal HKM frames.
func _combat_frame(item_id: String, key: String) -> Array:
	if raise_frame >= 0:
		return ["raise", raise_frame]
	var c := comp
	if c.state == CombatComponent.State.BLOCK and inky.crouching:
		return ["nib_crouch_guard" if item_id == "nib" else "cover_crouch_guard", 0]
	var m: Dictionary = _pose_map.get(item_id, {})
	if not m.has(key) or not (m[key] is Array):
		return []
	var af: Array = (m[key] as Array).duplicate()
	if item_id == "nib" and c.move_id == "j2" and af[0] == "nib_j1":
		af[0] = "nib_j2"
	match String(af[0]):
		"hurt":
			af[1] = 0 if c.state_f <= 10 else 1
		"guard_break":
			af[1] = (c.state_f / 12) % 2
		"cover_catch":
			af[1] = 0 if comp.item.catch_f > 3 else 1
		"cover_throw":
			var st := int(comp.item.cfg["moves"]["throw"]["startup"])
			af[1] = 0 if c.state_f <= st else (1 if c.state_f <= st + 5 else 2)
	return af


func sync() -> void:
	if comp == null or comp.item == null:
		visible = false
		return
	visible = true
	_t += 1
	var flip := inky.facing == "left"
	var item_id: String = comp.item.id
	var key: String = comp.item.visual_pose()
	var sprite: LitSprite = inky._sprite
	var af := _combat_frame(item_id, key)
	var hand := Vector2(15, 21)
	var spec := {"sprite": "", "behind": false, "nub": false}
	var off := Vector2.ZERO
	if not af.is_empty():
		var a: Dictionary = _anims[af[0]]
		var f := mini(int(af[1]), int(a["frames"]) - 1)
		sprite.flip_h = flip
		sprite.show_frame(SHEET, Rect2(f * 24, int(a["row"]) * 32, 24, 32))
		hand = Vector2(a["hand"][f][0], a["hand"][f][1])
		spec = a["item"][f]
	else:
		var anim: String = inky._anim
		var pts: Array = _hand.get(anim, _hand["idle"])
		var fi := mini(inky._frame, pts.size() - 1)
		hand = Vector2(pts[fi][0], pts[fi][1])
		var lows: Array = _low.get(anim, [false])
		var low: bool = lows[mini(fi, lows.size() - 1)]
		spec = {"sprite": "" if key == "empty" else ("carry_low" if low else "carry"), "behind": false, "nub": false}
	# carry / held names resolve through the per-item carry table
	var item_name := String(spec["sprite"])
	var behind: bool = spec["behind"]
	var nub: bool = spec["nub"]
	if item_name in ["carry", "carry_low", "held", "held_up"]:
		var shield_out: bool = comp.item is ItemHardcover and comp.item.shield != ItemHardcover.Shield.HAND
		if shield_out:
			item_name = ""
			nub = false
		else:
			var ce: Dictionary = _carry.get(item_id, {}).get(item_name, {"sprite": "", "behind": false, "nub": false, "offset": [0, 0]})
			item_name = ce["sprite"]
			behind = ce["behind"]
			nub = ce["nub"]
			off = Vector2(ce["offset"][0], ce["offset"][1])
	_hand_cell = hand

	# eyes-only frames of the i-frame flicker hide the item too
	var eyes_only := comp.iframes > 0 and comp.state != CombatComponent.State.HITSTUN \
			and (comp.iframes / int(comp.T["flicker_f"])) % 2 == 1
	if comp.white_out > 0:
		sprite.set_flash(1, 0.5 if reduce_flashes else 1.0)
	elif eyes_only:
		sprite.set_flash(3, 1.0)
	else:
		sprite.set_flash(0)

	var tex: Texture2D = _tex.get(item_name)
	var grip: Vector2 = _grip.get(item_name, Vector2.ZERO)
	if raise_frame >= 0 and raise_item != null:
		tex = raise_item
		grip = Vector2(floorf(tex.get_width() / 2.0), tex.get_height() - 1)
		item_name = "_raise"
	_item_sprite.visible = tex != null and not eyes_only
	if tex != null:
		var topleft := hand + off - grip
		_item_sprite.texture = tex
		_item_sprite.flip_h = flip
		_item_sprite.position = _cell_to_local(topleft, tex.get_width(), flip)
		_item_sprite.z_index = -1 if behind else 1
		_item_sprite.set_light(Room.CHARACTER_TINT, 1.0, false)
		if item_name != _item_name:
			_item_name = item_name
			_item_px = _opaque_px(tex)
	_nub.flip_h = flip
	_nub.position = _cell_to_local(hand, 2, flip)
	_nub.z_index = 2
	_nub.visible = nub and not eyes_only
	_nub.set_light(Room.CHARACTER_TINT, 1.0, false)

	# V7 opening shine: a 1 px glint sweeps along the item every 8 f; the last 8 f it blinks 2 on, 2 off.
	_glint.visible = false
	_item_sprite.set_flash(0)
	if comp.opening_left > 0 and _item_sprite.visible and not _item_px.is_empty():
		var blink := int(comp.T["opening_blink_f"])
		if comp.opening_left <= blink:
			if (comp.opening_left / 2) % 2 == 0:
				_item_sprite.set_flash(1, 0.5 if reduce_flashes else 1.0)
		else:
			var i := int(float(_t % 8) / 8.0 * _item_px.size())
			var px: Vector2 = _item_px[clampi(i, 0, _item_px.size() - 1)]
			_glint.position = _cell_to_local(hand + off - grip + px, 1, flip)
			_glint.visible = true
	# V13 ready tick at the hand when the Hardcover's cooldown ends
	if comp.item is ItemHardcover and comp.item.ready_flash and comp.room:
		var world: Vector2 = inky.feet + _cell_to_local(hand, 1, flip)
		comp.room.fx.spawn("ready_tick", world, 1)
		comp.room.fx.spawn("catch", world, 1)


func _opaque_px(t: Texture2D) -> Array:
	var img := t.get_image()
	var out: Array = []
	if img.get_width() >= img.get_height():
		for x in img.get_width():
			for y in img.get_height():
				if img.get_pixel(x, y).a > 0.5:
					out.append(Vector2(x, y))
					break
	else:  # an upright item (the guard pose): the glint runs bottom to top
		for y in range(img.get_height() - 1, -1, -1):
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					out.append(Vector2(x, y))
					break
	return out


## Where his hand is (native world px), for VFX placement.
func hand_world() -> Vector2:
	return inky.feet + _cell_to_local(_hand_cell, 1, inky.facing == "left")
