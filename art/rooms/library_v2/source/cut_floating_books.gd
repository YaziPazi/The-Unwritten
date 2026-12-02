extends SceneTree
## Cuts the floating books out of the library and loft backgrounds so the game can make them bob.
## Run from the project folder:
##   godot --headless --script res://art/rooms/library_v2/source/cut_floating_books.gd [-- preview]
## Reads the untouched originals in source/*_with_books.png and writes:
##   - floating_books/<room>_book_<n>.png: each book (native px), with a 1 px margin of its own outline
##   - library_bg_native_410x230.png / loft_bg_native_284x160.png: the backgrounds with the books removed
##   - library_bg.png / loft_bg.png: the same, 3x nearest (the shipped layers)
##   - floating_books/floating_books.json: where each sprite sits (native top-left)
## With "preview", it only writes source/book_masks_<room>.png (mask overlay, 4x) for checking.
##
## A book is the bright or blue pixels inside its box (groups of MIN_BLOB or more), grown up to
## COVER_REACH px into the darker cover pixels joined to them, with holes filled, then grown by 1 px
## so its dark outline goes with it. The hole left in
## the background is filled from the nearest wall pixels, ring by ring (no blending, so the palette
## stays the same). The book sprite covers that patch; only its 1 px bob reveals a row of it.

const DIR := "res://art/rooms/library_v2/"
const ROOMS := {
	"library": {"src": "source/library_bg_native_with_books.png", "native": "library_bg_native_410x230.png",
			"shipped": "library_bg.png", "cover": 0.15,
			"boxes": [[147, 82, 168, 96], [175, 58, 196, 71], [223, 75, 237, 87], [317, 71, 332, 88],
					[324, 103, 337, 115], [297, 110, 320, 127], [250, 127, 270, 146], [174, 148, 190, 161]]},
	"loft": {"src": "source/loft_bg_native_with_books.png", "native": "loft_bg_native_284x160.png",
			"shipped": "loft_bg.png", "cover": 0.09,
			"boxes": [[204, 40, 221, 54], [144, 66, 161, 78], [210, 69, 226, 82], [173, 99, 191, 113]]},
}
const BRIGHT := 0.36  # luminance above which a pixel is book (pages, gilt, glow core)
const BLUE := 0.12  # how much bluer than red a pixel must be to count (the gem-blue books)
# Each room's "cover": luminance of the darker cover and edge pixels joined to a book (its wall is darker).
const COVER_REACH := 3  # how far (px) the cover may reach from the bright parts
const MIN_BLOB := 6  # smaller bright groups are sparks or candle glints, not books


func _initialize() -> void:
	var preview := "preview" in OS.get_cmdline_user_args()
	var placements := {}
	for room in ROOMS:
		var cfg: Dictionary = ROOMS[room]
		var img := Image.load_from_file(ProjectSettings.globalize_path(DIR + cfg["src"]))
		img.convert(Image.FORMAT_RGBA8)
		var out := img.duplicate()
		var overlay := img.duplicate()
		var list := []
		for i in cfg["boxes"].size():
			var b: Array = cfg["boxes"][i]
			var box := Rect2i(b[0], b[1], b[2] - b[0] + 1, b[3] - b[1] + 1)
			var mask := _mask(img, box, cfg["cover"])
			var used := _bounds(mask, box)
			for p in mask:
				overlay.set_pixelv(p, img.get_pixelv(p).lerp(Color(1, 0, 1), 0.6))
			if preview:
				continue
			var sprite := Image.create(used.size.x, used.size.y, false, Image.FORMAT_RGBA8)
			for p in mask:
				sprite.set_pixelv(p - used.position, img.get_pixelv(p))
			var name := "%s_book_%d.png" % [room, i]
			sprite.save_png(ProjectSettings.globalize_path(DIR + "floating_books/" + name))
			list.append({"file": name, "native_pos": [used.position.x, used.position.y], "size": [used.size.x, used.size.y]})
			_fill(out, mask)
		if preview:
			overlay.resize(overlay.get_width() * 4, overlay.get_height() * 4, Image.INTERPOLATE_NEAREST)
			overlay.save_png(ProjectSettings.globalize_path(DIR + "source/book_masks_%s.png" % room))
			continue
		out.save_png(ProjectSettings.globalize_path(DIR + cfg["native"]))
		var big := out.duplicate()
		big.resize(out.get_width() * 3, out.get_height() * 3, Image.INTERPOLATE_NEAREST)
		big.save_png(ProjectSettings.globalize_path(DIR + cfg["shipped"]))
		placements[room] = list
	if not preview:
		var f := FileAccess.open(ProjectSettings.globalize_path(DIR + "floating_books/floating_books.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"note": "native top-left of each cut-out book; draw at 3x above the room background. Made by source/cut_floating_books.gd.", "rooms": placements}, "\t"))
	print("done", " (preview)" if preview else "")
	quit()


func _is_book(c: Color) -> bool:
	return c.get_luminance() > BRIGHT or (c.b - c.r > BLUE and c.get_luminance() > 0.15)


func _mask(img: Image, box: Rect2i, cover: float) -> Dictionary:
	var core := {}
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if _is_book(img.get_pixel(x, y)):
				core[Vector2i(x, y)] = true
	core = _blobs(core)
	for _step in COVER_REACH:
		var add := {}
		for p in core:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var q: Vector2i = p + Vector2i(dx, dy)
					if box.has_point(q) and not core.has(q) and img.get_pixelv(q).get_luminance() > cover:
						add[q] = true
		core.merge(add)
	# Fill holes: box pixels not reachable from the box edge without crossing the core.
	var outside := {}
	var stack: Array[Vector2i] = []
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if x == box.position.x or y == box.position.y or x == box.end.x - 1 or y == box.end.y - 1:
				stack.append(Vector2i(x, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if outside.has(p) or core.has(p) or not box.has_point(p):
			continue
		outside[p] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			stack.append(p + d)
	var filled := {}
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if not outside.has(Vector2i(x, y)):
				filled[Vector2i(x, y)] = true
	# Grow by 1 px (8 neighbours) to take the dark outline and cover edge.
	var grown := filled.duplicate()
	for p in filled:
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var q: Vector2i = p + Vector2i(dx, dy)
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
					grown[q] = true
	return grown


## Keeps the 8-connected groups of MIN_BLOB or more pixels (drops stray sparks in the box).
func _blobs(core: Dictionary) -> Dictionary:
	var seen := {}
	var best := {}
	for start in core:
		if seen.has(start):
			continue
		var blob := {}
		var stack: Array = [start]
		while not stack.is_empty():
			var p: Vector2i = stack.pop_back()
			if seen.has(p) or not core.has(p):
				continue
			seen[p] = true
			blob[p] = true
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					stack.append(p + Vector2i(dx, dy))
		if blob.size() >= MIN_BLOB:
			best.merge(blob)
	return best


func _bounds(mask: Dictionary, fallback: Rect2i) -> Rect2i:
	if mask.is_empty():
		return fallback
	var r := Rect2i(mask.keys()[0], Vector2i.ONE)
	for p in mask:
		r = r.expand(p).expand(p + Vector2i.ONE)
	return r


## Fills the masked pixels from their nearest unmasked neighbours, one ring at a time.
func _fill(img: Image, mask: Dictionary) -> void:
	var todo := mask.duplicate()
	while not todo.is_empty():
		var ring := {}
		for p in todo:
			for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN,
					Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				var q: Vector2i = p + d
				if not todo.has(q) and q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
					ring[p] = img.get_pixelv(q)
					break
		if ring.is_empty():
			break
		for p in ring:
			img.set_pixelv(p, ring[p])
			todo.erase(p)
