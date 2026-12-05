class_name Ascension
## The Ascension trees: permanent upgrades bought with ascension coins, which
## you earn at the end of every run (dying counts). Every class has its own
## tree and its own coins (a Witch run pays into the Witch tree). Saved to
## user://ascension.cfg, applied to the hero at the start of each run.
##
## coins / owned always show the selected class (see select()).
##
## Shape: the root (+max life) splits into a Defence and an Attack trunk
## (depths 1-4). Each trunk forks in two at depth 5, giving four branches that
## run out to depth 30:
##   Fortress (life, armour, Str)     Arcane Ward (energy shield, mana, Int)
##   Might (damage, crit)             Swiftness (attack and move speed, Dex)
## Every 5th node is a bigger "notable"; the last node of a branch is a
## "keystone". A few side nodes only work for one class:
##   Witch: spell damage (off Arcane Ward), Ranger: projectile damage (off
##   Swiftness), Barbarian: melee damage (off Fortress).

const SAVE_PATH := "user://ascension.cfg"
const MAX_DEPTH := 30
const TRUNK_DEPTH := 4
const CLASS_NODE_DEPTHS := [8, 16, 24]

enum Size { SMALL, NOTABLE, KEYSTONE }

## Where the coins and owned nodes are saved (tests point it elsewhere).
static var save_path := SAVE_PATH
const HEROES := ["Witch", "Ranger", "Barbarian"]

## The class whose tree coins / owned / get_nodes() are about.
static var hero := "Witch"
static var coins := 0
static var owned := {}  # node id -> true
static var _loaded := false
static var _data := {}   # class -> {"coins": int, "owned": {id: true}}
static var _trees := {}  # class -> its nodes

## Stat id -> how it reads in the tree ("%s" gets the number).
const STAT_TEXT := {
	"life": "+%s maximum life",
	"defence": "+%s armour",
	"evasion": "+%s evasion",
	"energy_shield": "+%s energy shield",
	"mana": "+%s maximum mana",
	"mana_regen": "+%s mana per second",
	"damage": "+%s%% damage",
	"attack_speed": "+%s%% attack and cast speed",
	"crit": "+%s%% critical strike chance",
	"move_speed": "+%s%% movement speed",
	"gold_find": "+%s%% gold found",
	"strength": "+%s strength",
	"dexterity": "+%s dexterity",
	"intelligence": "+%s intelligence",
	"spell": "+%s%% spell damage",
	"projectile": "+%s%% projectile damage",
	"melee": "+%s%% melee damage",
}

## Branch id -> [name, column, colour, small node stats (cycled),
##               notable stats, keystone name, keystone stats]
const BRANCHES := {
	"defence": ["Defence", -2, Color(0.55, 0.75, 1.0),
		[{"life": 5}, {"defence": 3}], {}, "", {}],
	"attack": ["Attack", 2, Color(1.0, 0.55, 0.45),
		[{"damage": 2}, {"attack_speed": 2}], {}, "", {}],
	"fortress": ["Fortress", -3, Color(0.85, 0.65, 0.4),
		[{"life": 6}, {"defence": 4}, {"strength": 2}], {"life": 20, "defence": 10},
		"Unbreakable", {"life": 80, "defence": 40}],
	"arcane": ["Arcane Ward", -1, Color(0.6, 0.5, 1.0),
		[{"energy_shield": 4}, {"mana": 5}, {"intelligence": 2}], {"energy_shield": 15, "mana_regen": 0.5},
		"Eternal Ward", {"energy_shield": 60, "mana": 40}],
	"might": ["Might", 1, Color(1.0, 0.35, 0.3),
		[{"damage": 2}, {"crit": 0.5}], {"damage": 6, "crit": 1},
		"Overwhelming Force", {"damage": 20, "crit": 3}],
	"swift": ["Swiftness", 3, Color(0.5, 1.0, 0.55),
		[{"attack_speed": 2}, {"move_speed": 1}, {"dexterity": 2}], {"attack_speed": 5, "gold_find": 10},
		"Wind Walker", {"attack_speed": 12, "move_speed": 10}],
}

## Class nodes: class -> [branch they hang off, column, stat, name, colour]
const CLASS_NODES := {
	"Witch": ["arcane", 0, "spell", "Witchcraft", Color(0.85, 0.6, 1.0)],
	"Ranger": ["swift", 4, "projectile", "Marksman", Color(0.6, 1.0, 0.6)],
	"Barbarian": ["fortress", -4, "melee", "Brute Force", Color(1.0, 0.6, 0.5)],
}
const CLASS_NODE_VALUES := [8, 12, 20]


# --- The tree -------------------------------------------------------------------

## id -> {"id", "parent" (id or ""), "depth", "column", "name", "stats",
##        "size" (Size), "class" ("" = everyone), "colour"}
static func get_nodes() -> Dictionary:
	if not _trees.has(hero):
		_nodes = {}
		_build(hero)
		_trees[hero] = _nodes
	return _trees[hero]


static var _nodes := {}  # the tree being built


## Switches coins / owned / the tree to another class's.
static func select(hero_name: String) -> void:
	load_from_disk()
	if not HEROES.has(hero_name):
		hero_name = HEROES[0]
	_data[hero] = {"coins": coins, "owned": owned}
	hero = hero_name
	var entry: Dictionary = _data.get(hero, {"coins": 0, "owned": {}})
	coins = entry["coins"]
	owned = entry["owned"]


## Only this class's own side nodes are in its tree.
static func _build(class_name_: String) -> void:
	_add("root", "", 0, 0, "Exile's Resolve", {"life": 10}, Size.NOTABLE, "", Color(1.0, 0.85, 0.45))
	for trunk in ["defence", "attack"]:
		var parent := "root"
		for depth in range(1, TRUNK_DEPTH + 1):
			parent = _add_branch_node(trunk, depth, parent)
	var forks := {"fortress": "defence", "arcane": "defence", "might": "attack", "swift": "attack"}
	for branch in forks:
		var parent: String = "%s_%d" % [forks[branch], TRUNK_DEPTH]
		for depth in range(TRUNK_DEPTH + 1, MAX_DEPTH + 1):
			parent = _add_branch_node(branch, depth, parent)
	for class_id in [class_name_]:
		if not CLASS_NODES.has(class_id):
			continue
		var info: Array = CLASS_NODES[class_id]
		for i in CLASS_NODE_DEPTHS.size():
			var depth: int = CLASS_NODE_DEPTHS[i]
			_add("%s_%d" % [class_id.to_lower(), i + 1], "%s_%d" % [info[0], depth], depth, info[1],
				"%s %s" % [info[3], ["I", "II", "III"][i]], {info[2]: CLASS_NODE_VALUES[i]},
				Size.NOTABLE if i == 2 else Size.SMALL, class_id, info[4])


static func _add_branch_node(branch: String, depth: int, parent: String) -> String:
	var info: Array = BRANCHES[branch]
	var id := "%s_%d" % [branch, depth]
	var size := Size.SMALL
	var stats: Dictionary
	var node_name: String = info[0]
	if depth == MAX_DEPTH and info[5] != "":
		size = Size.KEYSTONE
		stats = info[6]
		node_name = info[5]
	elif depth % 5 == 0 and not info[4].is_empty():
		size = Size.NOTABLE
		stats = info[4]
		node_name = "%s Mastery" % info[0]
	else:
		var smalls: Array = info[3]
		stats = smalls[depth % smalls.size()]
	_add(id, parent, depth, info[1], node_name, stats, size, "", info[2])
	return id


static func _add(id: String, parent: String, depth: int, column: int, node_name: String,
		stats: Dictionary, size: Size, class_id: String, colour: Color) -> String:
	_nodes[id] = {"id": id, "parent": parent, "depth": depth, "column": column, "name": node_name,
		"stats": stats, "size": size, "class": class_id, "colour": colour}
	return id


static func get_cost(id: String) -> int:
	var node: Dictionary = get_nodes()[id]
	var cost: int = 1 + int(node["depth"]) / 6
	if node["size"] == Size.NOTABLE:
		cost += 1
	elif node["size"] == Size.KEYSTONE:
		cost += 5
	return cost


static func describe(id: String) -> String:
	var node: Dictionary = get_nodes()[id]
	var lines: Array[String] = [node["name"]]
	for stat in node["stats"]:
		lines.append(STAT_TEXT[stat] % _number(node["stats"][stat]))
	if node["class"] != "":
		lines.append("(%s only)" % node["class"])
	return "\n".join(lines)


static func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else str(value)


# --- Buying -----------------------------------------------------------------------

static func is_owned(id: String) -> bool:
	load_from_disk()
	return owned.has(id)


## Can be bought: not owned yet, and its parent is (the root has none).
static func is_available(id: String) -> bool:
	var parent: String = get_nodes()[id]["parent"]
	return not is_owned(id) and (parent == "" or is_owned(parent))


static func can_buy(id: String) -> bool:
	return is_available(id) and coins >= get_cost(id)


static func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	coins -= get_cost(id)
	owned[id] = true
	save()
	return true


## Gives back every coin spent and clears the tree.
static func refund_all() -> void:
	load_from_disk()
	for id in owned:
		coins += get_cost(id)
	owned.clear()
	save()


## Adds coins to a class (the selected one if empty).
static func add_coins(amount: int, hero_name: String = "") -> void:
	load_from_disk()
	if hero_name != "":
		select(hero_name)
	coins += amount
	save()


## Coins for a finished run: 2 per floor reached, 1 per 2 levels, +20 for a win.
static func coins_for_run(floor_number: int, level: int, victory: bool) -> int:
	return floor_number * 2 + level / 2 + (20 if victory else 0)


# --- Applying -----------------------------------------------------------------------

## Adds up the stats of every owned node that works for this hero.
static func get_totals(character_name: String) -> Dictionary:
	select(character_name)
	var totals := {}
	var nodes := get_nodes()
	for id in owned:
		if not nodes.has(id):
			continue
		var node: Dictionary = nodes[id]
		if node["class"] != "" and node["class"] != character_name:
			continue
		for stat in node["stats"]:
			totals[stat] = totals.get(stat, 0.0) + node["stats"][stat]
	return totals


## Gives a new hero the tree's bonuses (at the start of a run).
static func apply(player: BaseCharacter) -> void:
	var totals := get_totals(player.character_name)
	for stat in totals:
		var value: float = totals[stat]
		match stat:
			"life": player.max_health += value
			"defence": player.defence += value
			"evasion": player.evasion += value
			"energy_shield": player.max_energy_shield += value
			"mana": player.max_mana += value
			"mana_regen": player.mana_regen += value
			"damage": player.damage_multiplier += value / 100.0
			"attack_speed": player.attack_speed_multiplier += value / 100.0
			"crit": player.crit_chance_bonus += value / 100.0
			"move_speed": player.move_speed_bonus += value / 100.0
			"gold_find": player.gold_find += value / 100.0
			"strength", "dexterity", "intelligence": player.add_attribute(stat, int(value))
			"spell": _add_tag_bonus(player, SkillTags.Tag.SPELL, value)
			"projectile": _add_tag_bonus(player, SkillTags.Tag.PROJECTILE, value)
			"melee": _add_tag_bonus(player, SkillTags.Tag.MELEE, value)
	player.health = player.max_health
	player.mana = player.max_mana
	player.energy_shield = player.max_energy_shield
	player.gear_changed.emit()


static func _add_tag_bonus(player: BaseCharacter, tag: int, percent: float) -> void:
	player.tag_damage_bonus[tag] = player.tag_damage_bonus.get(tag, 0.0) + percent / 100.0


# --- Saving -------------------------------------------------------------------------

static func load_from_disk(force: bool = false) -> void:
	if _loaded and not force:
		return
	_loaded = true
	_data = {}
	var config := ConfigFile.new()
	if config.load(save_path) == OK:
		for hero_name in HEROES:
			var ids := {}
			for id in config.get_value(hero_name, "owned", []):
				ids[id] = true
			_data[hero_name] = {"coins": config.get_value(hero_name, "coins", 0), "owned": ids}
	var entry: Dictionary = _data.get(hero, {"coins": 0, "owned": {}})
	coins = entry["coins"]
	owned = entry["owned"]


static func save() -> void:
	_data[hero] = {"coins": coins, "owned": owned}
	var config := ConfigFile.new()
	for hero_name in _data:
		config.set_value(hero_name, "coins", _data[hero_name]["coins"])
		config.set_value(hero_name, "owned", _data[hero_name]["owned"].keys())
	config.save(save_path)
