class_name StarterItems
## Test items given to the player at the start until we have loot drops.


static func create_test_items() -> Array[Item]:
	var items: Array[Item] = []

	items.append(SkillGem.create("Magic Bolt", MagicBolt, "Fires a slow magic bolt."))
	items.append(SkillGem.create("Power Shot", PowerShot, "Fires a powerful arrow."))
	items.append(SkillGem.create("Heavy Strike", HeavyStrike, "A slow, heavy melee hit."))

	var multiple_projectiles := SupportGem.new()
	multiple_projectiles.item_name = "Multiple Projectiles"
	multiple_projectiles.added_projectiles = 2
	multiple_projectiles.damage_multiplier = 0.75
	multiple_projectiles.mana_cost_multiplier = 1.3
	items.append(multiple_projectiles)

	var brutality := SupportGem.new()
	brutality.item_name = "Brutality"
	brutality.damage_multiplier = 1.3
	brutality.mana_cost_multiplier = 1.2
	items.append(brutality)

	var faster_attacks := SupportGem.new()
	faster_attacks.item_name = "Faster Attacks"
	faster_attacks.attack_speed_multiplier = 1.25
	faster_attacks.mana_cost_multiplier = 1.1
	items.append(faster_attacks)

	var enlarge := SupportGem.new()
	enlarge.item_name = "Enlarge"
	enlarge.attack_size_multiplier = 1.5
	items.append(enlarge)

	items.append(_armour("Leather Cap", Item.ItemType.HELMET, 3, 5, 0))
	items.append(_armour("Tattered Robe", Item.ItemType.BODY_ARMOUR, 2, 2, 0))
	items.append(_armour("Wooden Buckler", Item.ItemType.SHIELD, 6, 2, 2))
	items.append(_armour("Worn Gloves", Item.ItemType.GLOVES, 1, 2, 0))
	items.append(_armour("Old Boots", Item.ItemType.BOOTS, 1, 3, 0))
	items.append(_armour("Rope Belt", Item.ItemType.BELT, 2, 0, 0))
	items.append(_armour("Iron Ring", Item.ItemType.RING, 0, 0, 3))
	items.append(_armour("Copper Ring", Item.ItemType.RING, 1, 1, 0))
	return items


static func _armour(name: String, type: Item.ItemType, defence: float, evasion: float, spell_block: float) -> Item:
	var item := Item.new()
	item.item_name = name
	item.item_type = type
	item.defence = defence
	item.evasion = evasion
	item.spell_block = spell_block
	return item
