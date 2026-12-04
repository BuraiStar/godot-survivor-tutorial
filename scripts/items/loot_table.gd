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


static func random_item(player: BaseCharacter, floor_number: int) -> Item:
	match _pick(KINDS):
		"orb":
			return Currency.create(_pick(ORB_WEIGHTS))
		"skill":
			var skills := GemCatalog.skills_for_class(player.character_name)
			return skills.pick_random()
		"support":
			return GemCatalog.all_supports().pick_random()
	return ShopStock.random_gear(player, floor_number)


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
