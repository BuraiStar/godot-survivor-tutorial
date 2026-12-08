extends Node
## Autoload "RunState": everything about the current run: the hero, the
## floor map and where you are on it. The player node lives here between
## rooms, so level, items, gems and health carry over.

## Hero classes, in the order shown on the hero select screen.
## Ranger and Barbarian are switched off for now (only the Witch has her
## animated sprite sheet). Add them back here to make them playable again.
var heroes: Array[Script] = [Witch]
## Placeholder portraits share one sprite, tinted per hero.
const HERO_TINTS: Array[Color] = [Color(0.85, 0.6, 1.0), Color(0.6, 1.0, 0.6), Color(1.0, 0.6, 0.5)]

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const HERO_SELECT_SCENE := "res://scenes/hero_select.tscn"
const MAP_SCENE := "res://scenes/map.tscn"
const GAME_SCENE := "res://scenes/game.tscn"

var player: BaseCharacter
## Array of layers, each an Array of MapNode (see MapGenerator).
var map: Array = []
## The room you are in, or last cleared.
var current_node: MapNode
## Picked on the hero select screen; kept for the next run.
var difficulty: Difficulty.Level = Difficulty.Level.NORMAL
## Code entered on the hero select screen ("" = none). See MapGenerator.CODES.
var map_code := ""
## A room chosen through a portal that the map screen should open as soon as
## it appears (events and shops happen there). null = none.
var pending_room: MapNode
## The run's seed (from the code, or random). Everything random is drawn
## from it (see reseed), so the same seed gives the same map, bosses, shops,
## events and room layouts. Shown on the map and pause screens to share.
var seed_text := ""
var run_seed := 0


func is_running() -> bool:
	return player != null


func start_run(hero_index: int, difficulty_: Difficulty.Level = difficulty) -> void:
	end_run()
	difficulty = difficulty_
	seed_text = MapGenerator.seed_from_code(map_code)
	if seed_text == "":
		seed_text = random_seed_text()
	run_seed = hash(seed_text.to_lower())
	reseed(["start"])
	player = PlayerFactory.create(heroes[hero_index])
	Ascension.apply(player)
	player.infinite_mana = MapGenerator.cheats_from_code(map_code).has("mana")
	player.infinite_life = MapGenerator.cheats_from_code(map_code).has("life")
	# Test items until there is loot.
	for item in StarterItems.create_test_items(player.character_name):
		player.inventory.add_item(item)
	reseed(["map"])
	map = MapGenerator.generate(map_code)
	current_node = map[0][0]
	current_node.visited = true


func end_run() -> void:
	pending_room = null
	if is_instance_valid(player):
		if player.get_parent() != null:
			player.get_parent().remove_child(player)
		player.free()
	player = null
	map = []
	current_node = null


## Seeds Godot's random numbers from the run seed plus what's being made,
## e.g. reseed(["shop", layer, index]): that shop is always stocked the same
## for this seed, whatever happened before it.
func reseed(parts: Array) -> void:
	seed(hash([run_seed] + parts))


## Seeds a room's own randomness (layout, chests, events, spawns).
func reseed_room(room: MapNode, what: String) -> void:
	reseed([what, room.layer, room.index])


## e.g. "K7Q2MX": a fresh seed when the code doesn't give one.
static func random_seed_text() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var letters := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var text := ""
	for i in 6:
		text += letters[rng.randi_range(0, letters.length() - 1)]
	return text


## Rooms you can enter next: the ones linked from the current room.
func is_available(node: MapNode) -> bool:
	return current_node != null and node.layer == current_node.layer + 1 \
		and current_node.next.has(node.index)


func enter_node(node: MapNode) -> void:
	current_node = node
	node.visited = true


## 1 at the start room, 10 at the boss.
func get_floor() -> int:
	return current_node.layer + 1 if current_node != null else 1

