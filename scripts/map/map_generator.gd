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
## A code from the hero select screen (see CODES) makes every room on
## layers 2-9 the same type instead.

const LAYER_COUNT := 10
const MIN_ROOMS := 2
const MAX_ROOMS := 4
## [room type, weight] for the middle layers. Higher weight = more common.
const ROOM_WEIGHTS := [
	[MapNode.RoomType.MONSTER, 50],
	[MapNode.RoomType.EVENT, 20],
	[MapNode.RoomType.ELITE, 18],
	[MapNode.RoomType.SHOP, 12],
]

## Chance for a monster or elite room to get a special layout (map modifier).
const LAYOUT_CHANCE := 0.3
const SPECIAL_LAYOUTS := [MapNode.Layout.VERTICAL, MapNode.Layout.HORIZONTAL, MapNode.Layout.CROSSES,
	MapNode.Layout.DIAGONAL_DOWN, MapNode.Layout.DIAGONAL_UP, MapNode.Layout.DIAGONAL_X]

## Chance for a monster or elite room to hold an event (Breach, Abyss,
## Challenge Statue). Abyss only from ABYSS_MIN_FLOOR (it's tough).
const ENCOUNTER_CHANCE := 0.45
const ABYSS_MIN_FLOOR := 3

## Codes (typed on the hero select screen, any case) -> room type for layers 2-9.
const CODES := {
	"boss": MapNode.RoomType.BOSS,
	"elites": MapNode.RoomType.ELITE,
	"shops": MapNode.RoomType.SHOP,
	"events": MapNode.RoomType.EVENT,
}


## Cheat words (any case, combine with the rest, e.g. "boss mana") -> what
## they do (shown on the code screen). RunState applies them to the hero.
const CHEAT_CODES := {
	"mana": "Infinite mana",
	"life": "Infinite life (you can't die)",
}


## The cheat words in a code (lower case).
static func cheats_from_code(code: String) -> Array:
	var found := []
	for word in code.strip_edges().to_lower().split(" ", false):
		if CHEAT_CODES.has(word) and not found.has(word):
			found.append(word)
	return found


## The room type a code forces, or -1 if it has none. A code is words:
## room words (CODES) and anything else, which is the seed (see seed_from_code).
static func code_room_type(code: String) -> int:
	for word in code.strip_edges().to_lower().split(" ", false):
		if CODES.has(word):
			return CODES[word]
	return -1


## The seed part of a code: every word that isn't a room or cheat word ("" = none).
## e.g. "shops banana" -> "banana", "12345" -> "12345", "boss" -> "".
static func seed_from_code(code: String) -> String:
	var words := []
	for word in code.strip_edges().split(" ", false):
		if not CODES.has(word.to_lower()) and not CHEAT_CODES.has(word.to_lower()):
			words.append(word)
	return " ".join(words)


## Returns an Array of layers; each layer is an Array of MapNode.
static func generate(code: String = "") -> Array:
	var forced := code_room_type(code)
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
			if forced != -1 and layer > 0 and layer < last:
				room.type = forced
			if count > 1:
				room.offset = Vector2(randf_range(-8, 8), randf_range(-3, 3))
			_pick_enemies(room)
			if room.type in [MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE]:
				if randf() < LAYOUT_CHANCE:
					room.layout = SPECIAL_LAYOUTS.pick_random()
				if randf() < ENCOUNTER_CHANCE:
					var options := [MapNode.EncounterType.BREACH, MapNode.EncounterType.CHALLENGE]
					if room.get_floor() >= ABYSS_MIN_FLOOR:
						options.append(MapNode.EncounterType.ABYSS)
					room.encounter = options.pick_random()
			rooms.append(room)
		layers.append(rooms)

	for layer in last:
		_link(layers[layer], layers[layer + 1])
	return layers


## Enemy groups a fight room can have: [name, [[enemy script, weight], ...]].
## (A function, not a const, because class names aren't constants.)
static func get_rosters() -> Array:
	return [
		["Zombie Horde", [[Zombie, 9], [Skeleton, 1]]],
		["Skeleton Archers", [[Skeleton, 7], [Zombie, 3]]],
		["Restless Dead", [[Zombie, 6], [Skeleton, 4]]],
		# A timed stage: waves, elites and events (see StageWaves). The table
		# is what the waves bring over the room (shown on the map).
		["The Gloomwood", [[GloomBat, 5], [Zombie, 4], [Skeleton, 2], [MireLump, 2],
			[LanternWisp, 2], [ThornStalker, 2], [Ravager, 1]], true],
	]


## Possible floor bosses: [name, enemy script, court name, [[enemy, weight], ...],
## and optionally the boss's own room layout]. An empty court = a duel (no
## other enemies spawn; the boss brings its own).
static func get_bosses() -> Array:
	return [
		["Reaper", Reaper, "The Reaper alone", [], MapNode.Layout.REAPER_CIRCLE],
		["Zombie Lord", ZombieLord, "The Zombie Lord and the zombies he raises", [], MapNode.Layout.GRAVEYARD],
		["Bone King", Skeleton, "The Bone King's archers", [[Skeleton, 6], [Zombie, 4]]],
		["Rotting Matriarch", Zombie, "The Matriarch's brood", [[Zombie, 9], [Skeleton, 1]]],
	]


## Decides which enemies live in a room (none for start and event rooms).
static func _pick_enemies(room: MapNode) -> void:
	match room.type:
		MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE:
			var roster: Array = get_rosters().pick_random()
			room.roster_name = roster[0]
			room.spawn_table = roster[1]
			room.stage_waves = roster.size() > 2 and roster[2]
		MapNode.RoomType.BOSS:
			var boss: Array = get_bosses().pick_random()
			room.boss_name = boss[0]
			room.boss_script = boss[1]
			room.roster_name = boss[2]
			room.spawn_table = boss[3]
			if boss.size() > 4:
				room.layout = boss[4]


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
