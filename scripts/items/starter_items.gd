class_name StarterItems
## Test items given to the player at the start until we have loot drops.


static func create_test_items() -> Array[Item]:
	var items: Array[Item] = []
	const T := SkillTags.Tag

	# Skill gems
	items.append(SkillGem.create("Magic Bolt", MagicBolt, "Fires a slow magic bolt."))
	items.append(SkillGem.create("Fireball", Fireball, "Hurls a ball of fire."))
	items.append(SkillGem.create("Power Shot", PowerShot, "Fires a powerful arrow."))
	items.append(SkillGem.create("Split Shot", SplitShot, "Fires 3 arrows in a fan."))
	items.append(SkillGem.create("Heavy Strike", HeavyStrike, "A slow, heavy melee hit."))
	items.append(SkillGem.create("Cleave", Cleave, "Hits the target and enemies around it."))
	items.append(SkillGem.create("Burning Aura", BurningAura, "Burns enemies around you."))

	# Support gems: name, supported tags (empty = any skill), then effects.
	items.append(_support("Multiple Projectiles", [T.PROJECTILE], {"added_projectiles": 2, "damage_multiplier": 0.75, "mana_cost_multiplier": 1.3}))
	items.append(_support("Brutality", [], {"damage_multiplier": 1.3, "mana_cost_multiplier": 1.2}))
	items.append(_support("Faster Attacks", [T.ATTACK], {"attack_speed_multiplier": 1.25, "mana_cost_multiplier": 1.1}))
	items.append(_support("Faster Casting", [T.SPELL], {"attack_speed_multiplier": 1.25, "mana_cost_multiplier": 1.1}))
	items.append(_support("Enlarge", [T.AREA, T.PROJECTILE], {"attack_size_multiplier": 1.5}))
	items.append(_support("Heavy Blows", [T.MELEE], {"damage_multiplier": 1.4, "attack_speed_multiplier": 0.9}))
	items.append(_support("Searing Heat", [T.FIRE], {"damage_multiplier": 1.35}))
	items.append(_support("Wide Aura", [T.AURA], {"attack_size_multiplier": 1.4}))

	# Every weapon and armour piece (see ItemCatalog)
	items.append_array(ItemCatalog.all_items())
	return items


## Makes a support gem. effects: SupportGem property -> value.
static func _support(name: String, supported_tags: Array, effects: Dictionary) -> SupportGem:
	var gem := SupportGem.new()
	gem.item_name = name
	gem.supported_tags.assign(supported_tags)
	for property in effects:
		gem.set(property, effects[property])
	return gem
