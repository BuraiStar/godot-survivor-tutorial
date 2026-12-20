extends TileMapLayer
class_name StageFloor
## Paints a room's floor from a PixelLab corner (Wang) tileset in
## assets/environment/stage/tilesets/<name>/: each tile knows which terrain
## sits on its four corners (tileset.json), so the floor is painted on the
## corners of the squares ("vertices") and every square gets the tile whose
## corners match. Borders join up by themselves, straight or diagonal.
##
## Terrain per vertex: 0 = the set's lower terrain, 1 = upper, 2 = a wall /
## cliff face (only in sets that have one: a lower corner below an upper one).

const ROOT := "res://assets/environment/stage/tilesets/"

## Corner key (top-left, top-right, bottom-left, bottom-right) -> Array of
## [source id, context above (2 values), context below (2 values)].
var _by_key := {}
var _has_faces := false
var _tile_size := 32


## Loads the tileset and paints `vertices` ((w + 1) x (h + 1) values, row by
## row) onto w x h squares, the first one with its top-left at `origin`.
func paint(set_name: String, vertices: PackedByteArray, w: int, h: int, origin: Vector2) -> void:
	_load(set_name)
	position = origin
	var v := vertices
	if _has_faces:
		v = v.duplicate()
		for y in range(1, h + 1):
			for x in w + 1:
				if v[y * (w + 1) + x] == 0 and vertices[(y - 1) * (w + 1) + x] == 1:
					v[y * (w + 1) + x] = 2
	for y in h:
		for x in w:
			var key := _key(v, w, x, y)
			var options: Array = _by_key.get(key, [])
			if options.is_empty():
				options = _fallback(key)
			if options.is_empty():
				continue
			set_cell(Vector2i(x, y), _pick(options, v, w, h, x, y), Vector2i.ZERO)


func _load(set_name: String) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + set_name + "/tileset.json"))
	_tile_size = int(meta["tile_size"]["width"])
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(_tile_size, _tile_size)
	for entry: Dictionary in meta["tiles"]:
		var source := TileSetAtlasSource.new()
		source.texture = load(ROOT + set_name + "/" + str(entry["file"]))
		source.texture_region_size = Vector2i(_tile_size, _tile_size)
		source.create_tile(Vector2i.ZERO)
		var id := tiles.add_source(source)
		var p: Dictionary = entry["pattern_4x4"]
		var key := Vector4i(int(p["row_1"][1]), int(p["row_1"][2]), int(p["row_2"][1]), int(p["row_2"][2]))
		if 2 in [key.x, key.y, key.z, key.w]:
			_has_faces = true
		if not _by_key.has(key):
			_by_key[key] = []
		_by_key[key].append([id, Vector2i(int(p["row_0"][1]), int(p["row_0"][2])), Vector2i(int(p["row_3"][1]), int(p["row_3"][2]))])
	tile_set = tiles


func _key(v: PackedByteArray, w: int, x: int, y: int) -> Vector4i:
	var row := w + 1
	return Vector4i(v[y * row + x], v[y * row + x + 1], v[(y + 1) * row + x], v[(y + 1) * row + x + 1])


## A diagonal wall face has no tile (faces only drop straight down): step
## it, reading face corners as floor or wall top, whichever exists.
func _fallback(key: Vector4i) -> Array:
	var corners := [key.x, key.y, key.z, key.w]
	var spots: Array[int] = []
	for i in 4:
		if corners[i] == 2:
			spots.append(i)
	for mask in 1 << spots.size():
		var alt: Array = corners.duplicate()
		for k in spots.size():
			alt[spots[k]] = (mask >> k) & 1
		var alt_key := Vector4i(alt[0], alt[1], alt[2], alt[3])
		if _by_key.has(alt_key):
			return _by_key[alt_key]
	return []


## Several tiles can share corners (wall sets): take the one whose
## rows above / below (255 = any) match the map best; ties vary by square.
func _pick(options: Array, v: PackedByteArray, w: int, h: int, x: int, y: int) -> int:
	var best := 99
	var pool: Array[int] = []
	for option: Array in options:
		var score := 0
		for i in 2:
			var above: int = option[1][i]
			var below: int = option[2][i]
			if above != 255 and above != _at(v, w, h, x + i, y - 1):
				score += 1
			if below != 255 and below != _at(v, w, h, x + i, y + 2):
				score += 1
		if score < best:
			best = score
			pool.clear()
		if score == best:
			pool.append(option[0])
	return pool[(x * 7 + y * 3) % pool.size()]


func _at(v: PackedByteArray, w: int, h: int, x: int, y: int) -> int:
	if y < 0 or y > h or x < 0 or x > w:
		return 255
	return v[y * (w + 1) + x]
