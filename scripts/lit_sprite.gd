class_name LitSprite
extends Sprite2D
## A character sprite drawn at 3x in a room's lamp light (shaders/character_light.gdshader):
## warm tint, a 1-pixel rim on the side facing the nearest lamp, optional top rim.
## `rim_toward` is the screen-side sign of the nearest lamp (-1 left, 1 right, 0 no rim).

const SHADER := preload("res://shaders/character_light.gdshader")

var rim_toward := 0.0:
	set(v):
		rim_toward = v
		_update()


func _init() -> void:
	centered = false
	scale = Vector2(Room.S, Room.S)
	material = ShaderMaterial.new()
	material.shader = SHADER


func set_light(tint: Color, brightness: float, rim_top: bool) -> void:
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("brightness", brightness)
	material.set_shader_parameter("rim_top", rim_top)


func show_frame(tex: Texture2D, rect := Rect2()) -> void:
	texture = tex
	region_enabled = rect.has_area()
	if region_enabled:
		region_rect = rect
	_update()


func _update() -> void:
	if texture == null:
		return
	var size := texture.get_size()
	var r := region_rect if region_enabled else Rect2(Vector2.ZERO, size)
	material.set_shader_parameter("region", Vector4(r.position.x / size.x, r.position.y / size.y,
			r.size.x / size.x, r.size.y / size.y))
	# flip_h mirrors the picture but not the texture, so the rim side flips in texture space.
	material.set_shader_parameter("rim_side", rim_toward * (-1.0 if flip_h else 1.0))


## Combat flash (shaders/character_light.gdshader): 0 none, 1 white-out, 2 inked, 3 eyes only.
func set_flash(mode: int, amount := 1.0) -> void:
	material.set_shader_parameter("flash_mode", mode)
	material.set_shader_parameter("flash_amount", amount)
