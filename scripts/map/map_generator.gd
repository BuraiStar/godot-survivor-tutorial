class_name MapGenerator
## Builds a random floor map: LAYER_COUNT layers of rooms, bottom (start) to
## top (boss). Every room links to at least one room in the next layer, every
## room can be reached, and links never cross.
##
## Rules:
##   - Layer 1: one START room.
##   - Layer 2: MONSTER rooms only.
##   - Layers 3-9: random rooms using ROOM_WEIGHTS.
##   - Layer 10: one BOSS room.

const LAYER_COUNT := 10
const MIN_ROOMS := 2
const MAX_ROOMS := 4
## [room type, weight] for the middle layers. Higher weight = more common.
const ROOM_WEIGHTS := [
	[MapNode.RoomType.MONSTER, 55],
	[MapNode.RoomType.EVENT, 25],
	[MapNode.RoomType.ELITE, 20],
]


## Returns an Array of layers; each layer is an Array of MapNode.
static func generate() -> Array:
	var layers: Array = []
	var last := LAYER_COUNT - 1
	for layer in LAYER_COUNT:
		var count := 1 if layer == 0 or layer == last else randi_range(MIN_ROOMS, MAX_ROOMS)
		var rooms: Array[MapNode] = []
		for i in count:
			var room := MapNode.new()
			room.layer = layer
			room.index = i
			room.type = _pick_type(layer)
			if count > 1:
				room.offset = Vector2(randf_range(-8, 8), randf_range(-3, 3))
			rooms.append(room)
		layers.append(rooms)

	for layer in last:
		_link(layers[layer], layers[layer + 1])
	return layers


static func _pick_type(layer: int) -> MapNode.RoomType:
	if layer == 0:
		return MapNode.RoomType.START
	if layer == LAYER_COUNT - 1:
		return MapNode.RoomType.BOSS
	if layer == 1:
		return MapNode.RoomType.MONSTER
	var total := 0
	for entry in ROOM_WEIGHTS:
		total += entry[1]
	var roll := randi_range(1, total)
	for entry in ROOM_WEIGHTS:
		roll -= entry[1]
		if roll <= 0:
			return entry[0]
	return MapNode.RoomType.MONSTER


## Links two layers left to right like a staircase: start with the leftmost
## pair, then step right in one or both layers until both reach the end.
## This touches every room and never crosses lines.
static func _link(from: Array[MapNode], to: Array[MapNode]) -> void:
	var i := 0
	var j := 0
	from[0].next.append(0)
	while i < from.size() - 1 or j < to.size() - 1:
		var step: int  # 0 = move in "from", 1 = move in "to", 2 = both
		if i == from.size() - 1:
			step = 1
		elif j == to.size() - 1:
			step = 0
		else:
			step = randi() % 3
		if step != 1:
			i += 1
		if step != 0:
			j += 1
		if not from[i].next.has(j):
			from[i].next.append(j)
