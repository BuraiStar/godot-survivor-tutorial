extends BaseCharacter
class_name Witch
## Intelligence-based caster: high mana, casts spells from a distance.


func _init() -> void:
	character_name = "Witch"
	max_health = 70.0
	max_energy_shield = 40.0
	max_mana = 120.0
	strength = 6
	intelligence = 20
	intelligence_per_level = 3
	dexterity = 10
	mana_regen = 5.0


func create_starting_item() -> Item:
	return ItemCatalog.create("Tree Branch")
