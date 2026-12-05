class_name Affixes
## Random modifiers on magic and rare items ("Adds 4 fire damage",
## "+12% attack speed", ...). Rolled by currency orbs and by the shop.
##
## Each affix: what it says, which items can roll it, its value range at item
## level 1 (higher item levels roll bigger numbers), and the name it gives a
## magic item (a prefix like "Flaming" or a suffix like "of Speed").

const WEAPON := "weapon"
const ARMOUR := "armour"   # helmets, body armour, gloves, boots, belts, shields
const JEWELLERY := "jewellery"  # rings

const ALL := {
	# Weapons
	"fire_damage": {"text": "Adds %d fire damage to hits", "on": [WEAPON], "range": [2, 5], "prefix": "Flaming"},
	"cold_damage": {"text": "Adds %d cold damage to hits", "on": [WEAPON], "range": [2, 5], "prefix": "Frozen"},
	"lightning_damage": {"text": "Adds %d lightning damage to hits", "on": [WEAPON], "range": [1, 7], "prefix": "Shocking"},
	# Each weapon kind gets the damage bonus that suits it ("weapon_types").
	"increased_damage": {"text": "+%d%% melee physical damage", "on": [WEAPON], "range": [15, 35], "prefix": "Heavy",
		"weapon_types": [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]},
	"projectile_damage": {"text": "+%d%% projectile damage", "on": [WEAPON], "range": [12, 30], "prefix": "Piercing",
		"weapon_types": [Item.WeaponType.BOW]},
	"spell_damage": {"text": "+%d%% spell damage", "on": [WEAPON], "range": [12, 30], "prefix": "Arcane",
		"weapon_types": [Item.WeaponType.WAND, Item.WeaponType.STAFF]},
	"crit_chance": {"text": "+%d%% critical strike chance", "on": [WEAPON, JEWELLERY], "range": [2, 6], "suffix": "of Precision"},
	"attack_speed": {"text": "+%d%% attack speed", "on": [WEAPON, JEWELLERY], "range": [5, 12], "suffix": "of Speed"},
	# Armour and rings
	"max_life": {"text": "+%d maximum life", "on": [ARMOUR, JEWELLERY], "range": [8, 20], "prefix": "Healthy"},
	"max_mana": {"text": "+%d maximum mana", "on": [ARMOUR, JEWELLERY], "range": [6, 15], "prefix": "Azure"},
	"max_energy_shield": {"text": "+%d energy shield", "on": [ARMOUR, JEWELLERY], "range": [5, 14], "prefix": "Shimmering"},
	"defence": {"text": "+%d defence", "on": [ARMOUR], "range": [4, 12], "prefix": "Reinforced"},
	"evasion": {"text": "+%d evasion", "on": [ARMOUR], "range": [4, 12], "prefix": "Agile"},
	"move_speed": {"text": "+%d%% movement speed", "on": [ARMOUR], "range": [4, 10], "suffix": "of the Wind"},
	"strength": {"text": "+%d strength", "on": [ARMOUR, JEWELLERY, WEAPON], "range": [4, 10], "suffix": "of the Bear"},
	"dexterity": {"text": "+%d dexterity", "on": [ARMOUR, JEWELLERY, WEAPON], "range": [4, 10], "suffix": "of the Fox"},
	"intelligence": {"text": "+%d intelligence", "on": [ARMOUR, JEWELLERY, WEAPON], "range": [4, 10], "suffix": "of the Owl"},
}

## Rare items get a random two-word name, e.g. "Doom Grip".
const RARE_FIRST := ["Doom", "Grim", "Storm", "Blood", "Dread", "Ghoul", "Rune", "Viper", "Ember", "Frost"]
const RARE_SECOND := ["Grip", "Bite", "Song", "Ward", "Fang", "Shell", "Veil", "Mark", "Coil", "Spire"]

## Affixes on a magic / rare item.
const MAGIC_COUNT := Vector2i(1, 2)
const RARE_COUNT := 4


## Which affix group an item uses, or "" if it can't have affixes (gems, orbs).
static func group_for(item: Item) -> String:
	match item.item_type:
		Item.ItemType.WEAPON:
			return WEAPON
		Item.ItemType.RING:
			return JEWELLERY
		Item.ItemType.SKILL_GEM, Item.ItemType.SUPPORT_GEM, Item.ItemType.CURRENCY:
			return ""
	return ARMOUR


static func can_have_affixes(item: Item) -> bool:
	return group_for(item) != ""


## count different random affixes for the item: [[id, value], ...].
static func roll(item: Item, count: int) -> Array:
	var group := group_for(item)
	var ids := ALL.keys().filter(func(id): return ALL[id]["on"].has(group) \
		and (not ALL[id].has("weapon_types") or ALL[id]["weapon_types"].has(item.weapon_type)))
	ids.shuffle()
	var result := []
	for i in mini(count, ids.size()):
		result.append([ids[i], roll_value(ids[i], item.item_level)])
	return result


## Higher item level = bigger numbers (+15% per level).
static func roll_value(id: String, item_level: int) -> int:
	var value_range: Array = ALL[id]["range"]
	var scale := 1.0 + 0.15 * maxi(item_level - 1, 0)
	return roundi(randi_range(value_range[0], value_range[1]) * scale)


static func describe(id: String, value: int) -> String:
	return ALL[id]["text"] % value


## Makes the item magic (1-2 affixes) with a name like "Flaming Axe of Speed".
static func make_magic(item: Item) -> void:
	item.rarity = Item.Rarity.MAGIC
	item.affixes = roll(item, randi_range(MAGIC_COUNT.x, MAGIC_COUNT.y))
	item.rare_name = ""


## Makes the item rare (4 affixes) with a random name.
static func make_rare(item: Item) -> void:
	item.rarity = Item.Rarity.RARE
	item.affixes = roll(item, RARE_COUNT)
	item.rare_name = "%s %s" % [RARE_FIRST.pick_random(), RARE_SECOND.pick_random()]


static func make_normal(item: Item) -> void:
	item.rarity = Item.Rarity.NORMAL
	item.affixes = []
	item.rare_name = ""


## "Flaming Rotten Bow of Speed": the first prefix and first suffix it has.
static func magic_name(item: Item) -> String:
	var prefix := ""
	var suffix := ""
	for affix in item.affixes:
		var info: Dictionary = ALL[affix[0]]
		if prefix == "" and info.has("prefix"):
			prefix = info["prefix"] + " "
		if suffix == "" and info.has("suffix"):
			suffix = " " + info["suffix"]
	return prefix + item.item_name + suffix
