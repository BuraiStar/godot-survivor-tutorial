extends RefCounted
class_name MapNode
## One room on the floor map. Which enemies live here is decided when the
## map is made, so the map can show them before you go in.

enum RoomType { START, MONSTER, ELITE, EVENT, BOSS, SHOP }

## The room's shape (see Arena). Monster and elite rooms sometimes get a
## special one (MapGenerator.LAYOUT_CHANCE); the rest are open fields with rocks.
## Some bosses have their own room (REAPER_CIRCLE: a round hall with 4 pillars).
enum Layout { OPEN, VERTICAL, HORIZONTAL, CROSSES, REAPER_CIRCLE, DIAGONAL_DOWN, DIAGONAL_UP, DIAGONAL_X, GARDEN, GRAVEYARD }
const LAYOUT_NAMES := {
	Layout.OPEN: "Open Field",
	Layout.VERTICAL: "Long Hall (vertical)",
	Layout.HORIZONTAL: "Long Hall (horizontal)",
	Layout.CROSSES: "Crossroads",
	Layout.REAPER_CIRCLE: "The Reaping Circle",
	Layout.DIAGONAL_DOWN: "Slanted Pass (top left to bottom right)",
	Layout.DIAGONAL_UP: "Slanted Pass (top right to bottom left)",
	Layout.DIAGONAL_X: "Crossed Passes",
	Layout.GARDEN: "Moonlit Garden",
	Layout.GRAVEYARD: "Forgotten Graveyard",
}

## Seconds to survive in monster / elite rooms.
const MONSTER_TIME := 180.0
const ELITE_TIME := 210.0

## An optional event inside a fight room (see scripts/world/encounters).
enum EncounterType { NONE, BREACH, ABYSS, CHALLENGE }
const ENCOUNTER_NAMES := {
	EncounterType.NONE: "",
	EncounterType.BREACH: "Breach",
	EncounterType.ABYSS: "Abyss",
	EncounterType.CHALLENGE: "Challenge Statue",
}

var layer: int
## Position within its layer, left to right.
var index: int
var type: RoomType
## Indexes of the rooms in the next layer this room leads to.
var next: Array[int] = []
var visited := false
## Small random nudge so the map doesn't look like a perfect grid.
var offset := Vector2.ZERO

## e.g. "Zombie Horde". Empty for rooms without fights.
var roster_name := ""
## Enemies that spawn here: [enemy script, weight]. Higher weight = more often.
var spawn_table: Array = []
## Monster/elite rooms: spawns by the timed stage plan (StageWaves) -
## waves, elites and events - instead of from spawn_table.
var stage_waves := false
## Boss rooms only.
var boss_script: Script
var boss_name := ""
var layout: Layout = Layout.OPEN
var encounter: EncounterType = EncounterType.NONE
## Shop rooms: what's for sale (made the first time you enter, see ShopStock).
var shop_offers: Array = []


func get_layout_name() -> String:
	return LAYOUT_NAMES[layout]


func has_enemies() -> bool:
	return not spawn_table.is_empty() or boss_script != null


## 1 at the start room, 10 at the boss.
func get_floor() -> int:
	return layer + 1


## Enemy health multiplier from depth: +15% per floor after the first fights.
## The difficulty's own multiplier is applied on top by the spawner.
func get_floor_health_multiplier() -> float:
	return 1.0 + 0.15 * maxi(get_floor() - 2, 0)


## Chance for each enemy to be magic, including the difficulty's bonus.
func get_magic_chance(difficulty: Difficulty.Level) -> float:
	var base := 0.35 if type == RoomType.ELITE else 0.03 * get_floor()
	return base + Difficulty.get_stat(difficulty, "magic_chance")


## Chance for each enemy to be rare, including the difficulty's bonus.
func get_rare_chance(difficulty: Difficulty.Level) -> float:
	var base := 0.15 if type == RoomType.ELITE else 0.0
	return base + Difficulty.get_stat(difficulty, "rare_chance")


func get_objective_text() -> String:
	match type:
		RoomType.MONSTER:
			return "Survive %d:%02d" % [int(MONSTER_TIME) / 60, int(MONSTER_TIME) % 60]
		RoomType.ELITE:
			return "Survive %d:%02d" % [int(ELITE_TIME) / 60, int(ELITE_TIME) % 60]
		RoomType.BOSS:
			return "Defeat the %s" % boss_name
		RoomType.SHOP:
			return "Buy gear, gems, orbs and upgrades"
		RoomType.EVENT:
			return "Something unknown happens"
	return ""
