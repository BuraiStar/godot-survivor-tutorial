class_name ShopStock
## What a shop sells. Made once per shop room (kept on the MapNode).
##   Gear: weapons/armour that suit your class. Deeper floors = higher tiers
##         and more magic / rare items (floor 2 is almost all tier 1, normal).
##   Skill gems for your class, support gems, currency orbs, and one-time
##   character upgrades.
## Each offer is a Dictionary: {"item": Item or null, "upgrade": id or "",
## "price": int, "sold": bool, "unlimited": bool (orbs: buy as many as you like),
## "relic": Relic id or ""}.

const GEAR_COUNT := 8
const SKILL_COUNT := 3
const SUPPORT_COUNT := 2
const UPGRADE_COUNT := 3
const RELIC_COUNT := 2
## Shop prices go up 10% per floor.
const PRICE_PER_FLOOR := 0.1

## id -> [text, base price]. Applied by apply_upgrade().
const UPGRADES := {
	"life": ["+20 maximum life", 60],
	"mana": ["+15 maximum mana", 50],
	"energy_shield": ["+15 energy shield", 60],
	"damage": ["+10% damage", 90],
	"speed": ["+8% attack and cast speed", 90],
	"move": ["+6% movement speed", 60],
	"crit": ["+4% critical strike chance", 80],
	"attributes": ["+3 attribute points", 70],
}

const ORBS := [Currency.Kind.TRANSMUTATION, Currency.Kind.ALCHEMY, Currency.Kind.CHAOS, Currency.Kind.SCOURING]


static func generate(player: BaseCharacter, floor_number: int) -> Array:
	var offers := []
	for i in GEAR_COUNT:
		offers.append(_offer(random_gear(player, floor_number), floor_number))

	var skills := GemCatalog.skills_for_class(player.character_name)
	skills.shuffle()
	for gem in skills.slice(0, SKILL_COUNT):
		offers.append(_offer(gem, floor_number))
	var families := []
	for attempt in SUPPORT_COUNT * 10:  # different supports, random tiers
		if families.size() >= SUPPORT_COUNT:
			break
		var gem := GemCatalog.random_support()
		if not families.has(gem.get_family()):
			families.append(gem.get_family())
			offers.append(_offer(gem, floor_number))

	for kind in ORBS:
		var offer := _offer(Currency.create(kind), floor_number)
		offer["unlimited"] = true
		offers.append(offer)

	var upgrade_ids := UPGRADES.keys()
	upgrade_ids.shuffle()
	for id in upgrade_ids.slice(0, UPGRADE_COUNT):
		offers.append({"item": null, "upgrade": id, "sold": false, "unlimited": false,
			"price": _scale_price(UPGRADES[id][1], floor_number)})

	# Relics you don't have yet.
	var relic_ids := Relic.ALL.keys().filter(func(id): return not player.has_relic(id))
	relic_ids.sort()  # same order for the same seed
	relic_ids.shuffle()
	for id in relic_ids.slice(0, RELIC_COUNT):
		offers.append({"item": null, "upgrade": "", "relic": id, "sold": false, "unlimited": false,
			"price": _scale_price(Relic.get_base_price(id), floor_number)})
	return offers


static func _offer(item: Item, floor_number: int) -> Dictionary:
	return {"item": item, "upgrade": "", "sold": false, "unlimited": false,
		"price": _scale_price(item.get_value(), floor_number)}


static func _scale_price(price: int, floor_number: int) -> int:
	return roundi(price * (1.0 + PRICE_PER_FLOOR * (floor_number - 1)))


# --- Gear ----------------------------------------------------------------------

## A random weapon or armour piece for the player's class, with tier and
## rarity depending on the floor. rarity_boost multiplies the magic and rare
## chances (chests use 2-5x).
static func random_gear(player: BaseCharacter, floor_number: int, rarity_boost: float = 1.0) -> Item:
	var candidates := ItemCatalog.all_items().filter(func(item): return suits_class(item, player))
	var weights := candidates.map(func(item): return tier_weight(get_tier(item), floor_number))
	var item: Item = candidates[_weighted_index(weights)]
	item.item_level = floor_number
	var rare := minf(rare_chance(floor_number) * rarity_boost, 0.85)
	var magic := minf(magic_chance(floor_number) * rarity_boost, 1.0 - rare)
	var roll := randf()
	if roll < rare:
		Affixes.make_rare(item)
	elif roll < rare + magic:
		Affixes.make_magic(item)
	return item


## 0 = starter gear, up to 3 = best (from the item's level requirement).
static func get_tier(item: Item) -> int:
	if item.required_level <= 0:
		return 0
	if item.required_level <= 4:
		return 1
	if item.required_level <= 8:
		return 2
	return 3


## How likely a tier is on this floor: peaks at the floor's "expected" tier,
## which climbs from 0 (floors 1-2) to about 3 (floor 10).
static func tier_weight(tier: int, floor_number: int) -> float:
	var expected := maxf(floor_number - 2, 0) / 2.5
	return exp(-pow(tier - expected, 2.0) / 0.8)


static func magic_chance(floor_number: int) -> float:
	return 0.1 + 0.05 * floor_number


static func rare_chance(floor_number: int) -> float:
	return 0.02 * floor_number


## Weapon types each main attribute's classes use.
const CLASS_WEAPONS := {
	"strength": [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE],
	"dexterity": [Item.WeaponType.BOW, Item.WeaponType.SWORD],
	"intelligence": [Item.WeaponType.WAND, Item.WeaponType.STAFF],
}


## Weapons: one of the class's weapon types (Barbarian: axes, swords, maces...).
## Armour: needs no attributes, or only the class's main attribute
## (Barbarian: Str, Ranger: Dex, Witch: Int).
static func suits_class(item: Item, player: BaseCharacter) -> bool:
	if item.item_type == Item.ItemType.WEAPON:
		return CLASS_WEAPONS[main_attribute(player)].has(item.weapon_type)
	var needs := {
		"strength": item.required_strength > 0,
		"dexterity": item.required_dexterity > 0,
		"intelligence": item.required_intelligence > 0,
	}
	var main := main_attribute(player)
	for attribute in needs:
		if needs[attribute] and attribute != main:
			return false
	return true


## The attribute the class gains most per level.
static func main_attribute(player: BaseCharacter) -> String:
	var per_level := {
		"strength": player.strength_per_level,
		"dexterity": player.dexterity_per_level,
		"intelligence": player.intelligence_per_level,
	}
	var best := "strength"
	for attribute in per_level:
		if per_level[attribute] > per_level[best]:
			best = attribute
	return best


static func _weighted_index(weights: Array) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	var roll := randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return weights.size() - 1


# --- Upgrades ------------------------------------------------------------------

static func apply_upgrade(player: BaseCharacter, id: String) -> void:
	match id:
		"life":
			player.max_health += 20
			player.heal(20)
		"mana":
			player.max_mana += 15
			player.restore_mana(15)
		"energy_shield":
			player.max_energy_shield += 15
			player.energy_shield += 15
		"damage":
			player.damage_multiplier += 0.1
		"speed":
			player.attack_speed_multiplier += 0.08
		"move":
			player.move_speed_bonus += 0.06
		"crit":
			player.crit_chance_bonus += 0.04
		"attributes":
			player.attribute_points += 3
	player.gear_changed.emit()
