class_name InkyCombatVisuals
extends Node2D
## Placeholder combat poses for Inky (design v2, section 7): his existing HKM frames (chosen by the
## item's pose()), plus the held item hanging from a per-frame hand anchor (inky_hkm.json "hand_anchor")
## with a 2x2 hand nub over the grip. His head and body pixels are never changed.
## Also: the white-out and eyes-only flashes (shader uniforms on his sprite), the opening shine (V7) and
## the Hardcover ready tick (V13). A child of Inky, so it moves and mirrors with him.

const ITEMS_DATA: JSON = preload("res://art/combat/items/items.json")
const DIR := "res://art/combat/items/"
const GLINT := Color8(0xb6, 0xdc, 0xf6)

# visual pose -> [item sprite ("" = none), dx, dy (hand offset from the frame's anchor), behind body]
const POSES := {
	"nib": {
		"carry": ["nib_carry", 0, 0, true],
		"nib_windup": ["nib_h", -5, 0, false],
		"nib_thrust": ["nib_thrust", 2, -1, false],
		"nib_follow": ["nib_h", 0, 1, false],
		"nib_guard": ["nib_guard", 1, -1, false],
		"riposte_windup": ["nib_h", -6, 0, false],
		"riposte_thrust": ["nib_thrust", 4, -1, false],
		"hurt": ["nib_carry", 0, 0, true],
		"guard_break": ["nib_carry", -1, 2, true],
	},
	"hardcover": {
		"carry": ["cover_side", 1, 0, false],
		"bash_windup": ["cover_side", -2, 0, false],
		"bash": ["cover_side", 4, 0, false],
		"cover_follow": ["cover_side", 1, 0, false],
		"cover_guard": ["cover_34", 2, -2, false],
		"throw_windup": ["cover_34", -7, -2, true],
		"throw_release": ["", 3, -1, false],
		"catch": ["cover_34", 2, 0, false],
		"empty": ["", 0, 0, false],
		"hurt": ["cover_side", 0, 0, false],
		"guard_break": ["cover_side", 0, 2, false],
	},
}

var inky: InkyHkm
var comp: CombatComponent
var reduce_flashes := false

var _tex := {}
var _grip := {}
var _item_sprite: LitSprite
var _nub: LitSprite
var _glint: Sprite2D
var _anchors := {}
var _t := 0
var _item_px: Array = []  # opaque pixels of the current item image (sprite px), left to right
var _item_name := ""


func _ready() -> void:
	var items: Dictionary = ITEMS_DATA.data["items"]
	for n in items:
		_tex[n] = load(DIR + n + ".png")
		_grip[n] = Vector2(items[n]["grip"][0], items[n]["grip"][1])
	var d: Dictionary = InkyHkm.DATA.data
	_anchors = d["hand_anchor"]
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
	add_child(_glint)
	scale = Vector2(Room.S, Room.S)


## Cell px (facing right) -> this node's local px, mirrored with Inky (the art is symmetric about 11.5).
func _cell_to_local(c: Vector2, w: float, flip: bool) -> Vector2:
	var x := c.x
	if flip:
		x = 24.0 - c.x - w
	return Vector2(x - InkyHkm.ANCHOR.x, c.y - InkyHkm.ANCHOR.y)


func sync() -> void:
	if comp == null or comp.item == null:
		visible = false
		return
	visible = true
	_t += 1
	var flip := inky.facing == "left"
	var pose_key: String = comp.item.visual_pose()
	var table: Dictionary = POSES.get(comp.item.id, {})
	var p: Array = table.get(pose_key, table.get("carry", ["", 0, 0, false]))
	var anim: String = inky._anim
	var fr: int = inky._frame
	var anchors: Array = _anchors.get(anim, _anchors["idle"])
	var a: Array = anchors[mini(fr, anchors.size() - 1)]
	var hand := Vector2(float(a[0]) + float(p[1]), float(a[1]) + float(p[2]))
	var item_name: String = p[0]

	# eyes-only frames of the i-frame flicker hide the item too
	var eyes_only := comp.iframes > 0 and comp.state != CombatComponent.State.HITSTUN \
			and (comp.iframes / int(comp.T["flicker_f"])) % 2 == 1
	var sprite: LitSprite = inky._sprite
	if comp.white_out > 0:
		sprite.set_flash(1, 0.5 if reduce_flashes else 1.0)
	elif eyes_only:
		sprite.set_flash(3, 1.0)
	else:
		sprite.set_flash(0)

	_item_sprite.visible = item_name != "" and not eyes_only
	if item_name != "":
		var t: Texture2D = _tex[item_name]
		var g: Vector2 = _grip[item_name]
		var topleft := hand - g
		_item_sprite.texture = t
		_item_sprite.flip_h = flip
		_item_sprite.position = _cell_to_local(topleft, t.get_width(), flip)
		_item_sprite.z_index = -1 if p[3] else 1
		_item_sprite.set_light(Room.CHARACTER_TINT, 1.0, false)
		if item_name != _item_name:
			_item_name = item_name
			_item_px = _opaque_px(t)
	var nub_tl: Vector2 = hand - _grip["nub"]
	_nub.flip_h = flip
	_nub.position = _cell_to_local(nub_tl, 4, flip)
	_nub.z_index = 2
	_nub.visible = not eyes_only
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
			var t: Texture2D = _tex[item_name]
			var cell_px: Vector2 = hand - _grip[item_name] + px
			_glint.position = _cell_to_local(cell_px, 1, flip)
			_glint.visible = true
	# V13 ready tick at the hand when the Hardcover's cooldown ends
	if comp.item is ItemHardcover and comp.item.ready_flash and comp.room:
		var world: Vector2 = inky.feet + (_cell_to_local(hand, 1, flip))
		comp.room.fx.spawn("ready_tick", world, 1)
		comp.room.fx.spawn("catch", world, 1)


func _opaque_px(t: Texture2D) -> Array:
	var img := t.get_image()
	var out: Array = []
	for x in img.get_width():
		for y in img.get_height():
			if img.get_pixel(x, y).a > 0.5:
				out.append(Vector2(x, y))
				break
	return out


## Where the item's tip is (native world px), for VFX placement.
func hand_world() -> Vector2:
	var anim: String = inky._anim
	var anchors: Array = _anchors.get(anim, _anchors["idle"])
	var a: Array = anchors[mini(inky._frame, anchors.size() - 1)]
	return inky.feet + _cell_to_local(Vector2(a[0], a[1]), 1, inky.facing == "left")
