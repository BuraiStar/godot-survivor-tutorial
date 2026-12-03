class_name ItemCatalog
## Every weapon and armour piece in the game, by tier. Higher tiers need a
## higher level and more Str (red: axes, maces, heavy armour), Dex (green:
## bows, light armour) or Int (blue: wands, staves, robes).
##
## Use ItemCatalog.create("Iron Helm") to make one, or all_items() for all.

const W := Item.WeaponType
const T := SkillTags.Tag

## What every weapon of a type has in common: the script that runs it and
## its default stats. Each weapon below only lists what's different.
const WEAPON_BASES := {
	W.BOW: {
		"script": "res://scripts/weapons/projectile_weapon.gd",
		"stats": {"attack_type": Weapon.AttackType.RANGED, "tags": [T.ATTACK, T.PROJECTILE, T.BOW, T.PHYSICAL],
			"attack_range": 250.0, "projectile_speed": 400.0, "projectile_color": Color(0.8, 0.65, 0.4)},
	},
	W.STAFF: {
		"script": "res://scripts/weapons/projectile_weapon.gd",
		"stats": {"attack_type": Weapon.AttackType.SPELL, "tags": [T.SPELL, T.PROJECTILE],
			"attack_range": 200.0, "attack_size": 1.5, "mana_cost": 4.0, "projectile_speed": 250.0,
			"projectile_color": Color(0.6, 0.4, 1.0)},
	},
	W.WAND: {
		"script": "res://scripts/weapons/projectile_weapon.gd",
		"stats": {"attack_type": Weapon.AttackType.SPELL, "tags": [T.SPELL, T.PROJECTILE],
			"attack_range": 190.0, "attack_size": 1.2, "mana_cost": 3.0, "projectile_speed": 300.0,
			"projectile_color": Color(0.4, 0.9, 0.9)},
	},
	W.AXE: {
		"script": "res://scripts/weapons/weapon.gd",
		"stats": {"attack_type": Weapon.AttackType.MELEE, "tags": [T.ATTACK, T.MELEE, T.STRIKE, T.PHYSICAL], "attack_range": 45.0},
	},
	W.SWORD: {
		"script": "res://scripts/weapons/weapon.gd",
		"stats": {"attack_type": Weapon.AttackType.MELEE, "tags": [T.ATTACK, T.MELEE, T.STRIKE, T.PHYSICAL], "attack_range": 45.0},
	},
	W.MACE: {
		"script": "res://scripts/weapons/weapon.gd",
		"stats": {"attack_type": Weapon.AttackType.MELEE, "tags": [T.ATTACK, T.MELEE, T.STRIKE, T.PHYSICAL], "attack_range": 40.0},
	},
}

## [name, type, level, str, dex, int, min dmg, max dmg, attacks/sec]
const WEAPONS := [
	# Bows (Dex)
	["Rotten Bow", W.BOW, 0, 0, 0, 0, 4, 8, 1.2],
	["Hunting Bow", W.BOW, 3, 0, 14, 0, 6, 11, 1.25],
	["Recurve Bow", W.BOW, 6, 0, 22, 0, 9, 16, 1.3],
	["Ironwood Longbow", W.BOW, 10, 0, 30, 0, 13, 24, 1.3],
	# Staves (Int)
	["Tree Branch", W.STAFF, 0, 0, 0, 0, 6, 12, 1.0],
	["Gnarled Staff", W.STAFF, 3, 0, 0, 14, 9, 16, 1.0],
	["Runed Staff", W.STAFF, 6, 0, 0, 22, 12, 21, 1.05],
	["Archmage Staff", W.STAFF, 10, 0, 0, 30, 17, 30, 1.05],
	# Wands (Int)
	["Bone Wand", W.WAND, 2, 0, 0, 12, 5, 9, 1.4],
	["Crystal Wand", W.WAND, 6, 0, 0, 22, 8, 14, 1.5],
	# Axes (Str)
	["Poorly Made Axe", W.AXE, 0, 0, 0, 0, 10, 18, 0.9],
	["Woodsplitter", W.AXE, 3, 14, 0, 0, 14, 24, 0.9],
	["Battle Axe", W.AXE, 6, 22, 0, 0, 19, 32, 0.95],
	["Executioner Axe", W.AXE, 10, 30, 0, 0, 26, 44, 0.95],
	# Swords (Str + Dex)
	["Rusted Sword", W.SWORD, 2, 10, 10, 0, 8, 14, 1.2],
	["Broadsword", W.SWORD, 6, 18, 14, 0, 12, 20, 1.25],
	# Maces (Str)
	["Club", W.MACE, 2, 14, 0, 0, 11, 19, 0.85],
	["Spiked Mace", W.MACE, 7, 24, 0, 0, 18, 30, 0.9],
]

## [name, item type, level, str, dex, int, defence, evasion, spell block]
const ARMOUR := [
	# Helmets
	["Leather Cap", Item.ItemType.HELMET, 0, 0, 0, 0, 3, 5, 0],
	["Iron Helm", Item.ItemType.HELMET, 3, 20, 0, 0, 10, 0, 0],
	["Shadow Hood", Item.ItemType.HELMET, 3, 0, 20, 0, 0, 12, 0],
	["Silver Circlet", Item.ItemType.HELMET, 3, 0, 0, 20, 2, 2, 4],
	["Great Helm", Item.ItemType.HELMET, 7, 30, 0, 0, 20, 0, 0],
	# Body armour
	["Tattered Robe", Item.ItemType.BODY_ARMOUR, 0, 0, 0, 0, 2, 2, 0],
	["Chainmail", Item.ItemType.BODY_ARMOUR, 3, 20, 0, 0, 15, 0, 0],
	["Leather Vest", Item.ItemType.BODY_ARMOUR, 3, 0, 20, 0, 0, 15, 0],
	["Silk Robe", Item.ItemType.BODY_ARMOUR, 3, 0, 0, 20, 3, 3, 5],
	["Plate Armour", Item.ItemType.BODY_ARMOUR, 7, 30, 0, 0, 30, 0, 0],
	# Gloves
	["Worn Gloves", Item.ItemType.GLOVES, 0, 0, 0, 0, 1, 2, 0],
	["Iron Gauntlets", Item.ItemType.GLOVES, 3, 16, 0, 0, 6, 0, 0],
	# Boots
	["Old Boots", Item.ItemType.BOOTS, 0, 0, 0, 0, 1, 3, 0],
	["Leather Boots", Item.ItemType.BOOTS, 3, 0, 16, 0, 0, 6, 0],
	# Belts
	["Rope Belt", Item.ItemType.BELT, 0, 0, 0, 0, 2, 0, 0],
	["Heavy Belt", Item.ItemType.BELT, 4, 18, 0, 0, 6, 0, 0],
	# Rings
	["Iron Ring", Item.ItemType.RING, 0, 0, 0, 0, 0, 0, 3],
	["Copper Ring", Item.ItemType.RING, 0, 0, 0, 0, 1, 1, 0],
	["Gold Ring", Item.ItemType.RING, 5, 0, 0, 0, 2, 2, 2],
	# Shields
	["Wooden Buckler", Item.ItemType.SHIELD, 0, 0, 0, 0, 6, 2, 2],
	["Tower Shield", Item.ItemType.SHIELD, 5, 24, 0, 0, 16, 0, 2],
]


## A new copy of the named item, or null if there's no such item.
static func create(item_name: String) -> Item:
	for row in WEAPONS:
		if row[0] == item_name:
			return _make_weapon(row)
	for row in ARMOUR:
		if row[0] == item_name:
			return _make_armour(row)
	push_error("ItemCatalog: no item called '%s'" % item_name)
	return null


static func all_items() -> Array[Item]:
	var items: Array[Item] = []
	for row in WEAPONS:
		items.append(_make_weapon(row))
	for row in ARMOUR:
		items.append(_make_armour(row))
	return items


static func _make_weapon(row: Array) -> Item:
	var item := _make_base(row, Item.ItemType.WEAPON)
	var base: Dictionary = WEAPON_BASES[row[1]]
	item.weapon_type = row[1]
	item.weapon_script = load(base["script"])
	item.weapon_stats = base["stats"].duplicate(true)
	item.weapon_stats["min_damage"] = float(row[6])
	item.weapon_stats["max_damage"] = float(row[7])
	item.weapon_stats["attacks_per_second"] = row[8]
	return item


static func _make_armour(row: Array) -> Item:
	var item := _make_base(row, row[1])
	item.defence = row[6]
	item.evasion = row[7]
	item.spell_block = row[8]
	return item


static func _make_base(row: Array, type: Item.ItemType) -> Item:
	var item := Item.new()
	item.item_name = row[0]
	item.item_type = type
	item.required_level = row[2]
	item.required_strength = row[3]
	item.required_dexterity = row[4]
	item.required_intelligence = row[5]
	return item
