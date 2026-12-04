class_name LootTable
## What enemies drop when they die (besides gold): gear for your class
## (tier and rarity from the floor, like the shop), skill and support gems,
## and currency orbs. Dropped on the floor; walk over it to pick it up.

## Chance to drop an item, per enemy type.
const DROP_CHANCE := {
	Enemy.EnemyType.NORMAL: 0.03,
	Enemy.EnemyType.MAGIC: 0.08,
	Enemy.EnemyType.RARE: 0.35,
	Enemy.EnemyType.UNIQUE: 0.6,
	Enemy.EnemyType.BOSS: 1.0,
}
## How many items a drop gives.
const DROP_COUNT := {
	Enemy.EnemyType.NORMAL: 1, Enemy.EnemyType.MAGIC: 1, Enemy.EnemyType.RARE: 1,
	Enemy.EnemyType.UNIQUE: 2, Enemy.EnemyType.BOSS: 3,
}
## [kind, weight] of what a drop is.
const KINDS := [["gear", 55], ["orb", 25], ["skill", 12], ["support", 8]]
## [orb, weight]: the stronger the orb, the rarer.
const ORB_WEIGHTS := [
	[Currency.Kind.TRANSMUTATION, 50], [Currency.Kind.ALCHEMY, 22],
	[Currency.Kind.SCOURING, 16], [Currency.Kind.CHAOS, 12],
]


## The items an enemy of this type drops (often none).
static func roll(enemy_type: Enemy.EnemyType, player: BaseCharacter, floor_number: int) -> Array[Item]:
	var items: Array[Item] = []
	if player == null or randf() >= DROP_CHANCE[enemy_type]:
		return items
	for i in DROP_COUNT[enemy_type]:
		items.append(random_item(player, floor_number))
	return items


## Chests: [kind, weight] (more gear), and how many items they hold.
const CHEST_KINDS := [["gear", 60], ["orb", 25], ["skill", 8], ["support", 7]]
const CHEST_ITEMS := Vector2i(2, 4)
## Rare / unique enemies sometimes drop a chest instead of their items and gold.
const CHEST_DROP_CHANCE := {Enemy.EnemyType.RARE: 0.08, Enemy.EnemyType.UNIQUE: 0.15}


## How much better a chest's gear rarity is than normal: 2x on floor 1 up
## to 5x on floor 10, sometimes up to 50% more on top.
static func chest_rarity_boost(floor_number: int) -> float:
	var base := clampf(2.0 + (floor_number - 1) / 3.0, 2.0, 5.0)
	return base * (randf_range(1.0, 1.5) if randf() < 0.3 else 1.0)


## What a chest holds (gold is added separately, see Chest).
static func roll_chest(player: BaseCharacter, floor_number: int) -> Array[Item]:
	var boost := chest_rarity_boost(floor_number)
	var items: Array[Item] = []
	for i in randi_range(CHEST_ITEMS.x, CHEST_ITEMS.y):
		items.append(random_item(player, floor_number, boost, CHEST_KINDS))
	return items


static func random_item(player: BaseCharacter, floor_number: int, rarity_boost: float = 1.0, kinds: Array = KINDS) -> Item:
	match _pick(kinds):
		"orb":
			return Currency.create(_pick(ORB_WEIGHTS))
		"skill":
			var skills := GemCatalog.skills_for_class(player.character_name)
			return skills.pick_random()
		"support":
			return GemCatalog.all_supports().pick_random()
	return ShopStock.random_gear(player, floor_number, rarity_boost)


static func _pick(weighted: Array) -> Variant:
	var total := 0
	for entry in weighted:
		total += entry[1]
	var roll_value := randi_range(1, total)
	for entry in weighted:
		roll_value -= entry[1]
		if roll_value <= 0:
			return entry[0]
	return weighted[0][0]
