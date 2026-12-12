class_name Difficulty
## Run difficulty, picked on the hero select screen. Each level multiplies
## enemy stats; 1.0 = unchanged. Tweak the numbers in STATS to rebalance.

enum Level { NORMAL, HARD, HELL }

const STATS := {
	Level.NORMAL: {
		"health": 1.0,       # enemy max health
		"damage": 1.0,       # enemy damage
		"move_speed": 1.0,   # enemy move speed
		"exp": 1.0,          # experience enemies give
		"gold": 1.0,         # gold enemies drop
		"spawn_rate": 1.0,   # how often enemies spawn (higher = more enemies)
		"magic_chance": 0.0, # added to the room's magic chance
		"rare_chance": 0.0,  # added to the room's rare chance
	},
	Level.HARD: {
		"health": 1.3,
		"damage": 1.2,
		"move_speed": 1.1,
		"exp": 1.25,
		"gold": 1.3,
		"spawn_rate": 1.2,
		"magic_chance": 0.05,
		"rare_chance": 0.02,
	},
	Level.HELL: {
		"health": 2.0,
		"damage": 1.5,
		"move_speed": 1.2,
		"exp": 1.75,
		"gold": 1.75,
		"spawn_rate": 1.5,
		"magic_chance": 0.1,
		"rare_chance": 0.05,
	},
}

const NAMES := {Level.NORMAL: "Normal", Level.HARD: "Hard", Level.HELL: "Hell"}
const COLOURS := {
	Level.NORMAL: Color(0.75, 0.85, 0.75),
	Level.HARD: Color(1.0, 0.7, 0.3),
	Level.HELL: Color(1.0, 0.3, 0.25),
}


static func get_stat(level: Level, stat: String) -> float:
	return STATS[level][stat]


## e.g. "Enemy health x1.3, damage x1.2, speed x1.1 / Exp x1.25".
static func describe(level: Level) -> String:
	var s: Dictionary = STATS[level]
	if level == Level.NORMAL:
		return "Enemies have normal stats."
	return "Enemy health x%s, damage x%s\nspeed x%s, spawns x%s\nmore magic/rare, exp x%s, gold x%s" % [
		s["health"], s["damage"], s["move_speed"], s["spawn_rate"], s["exp"], s["gold"]]
