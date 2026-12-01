extends Node2D
## Plain tile test room (same as the Roblox one): teal checker floor and a wall strip.

const TILE := 16
const WALL_H := 8
const FLOOR_A := Color8(26, 58, 64)
const FLOOR_B := Color8(31, 68, 74)
const WALL := Color8(14, 22, 30)
const WALL_EDGE := Color8(52, 92, 98)


func _draw() -> void:
	var size := Vector2i(320, 240)
	for y in range(0, size.y, TILE):
		for x in range(0, size.x, TILE):
			var c := FLOOR_A if ((x / TILE + y / TILE) % 2 == 0) else FLOOR_B
			draw_rect(Rect2(x, y, TILE, TILE), c)
	draw_rect(Rect2(0, 0, size.x, WALL_H), WALL)
	draw_rect(Rect2(0, WALL_H, size.x, 1), WALL_EDGE)
