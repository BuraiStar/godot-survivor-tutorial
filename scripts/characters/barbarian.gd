extends BaseCharacter
class_name Barbarian
## Strength-based melee fighter: high health and damage, short range.


func _init() -> void:
	character_name = "Barbarian"
	max_health = 150.0
	max_energy_shield = 0.0
	max_mana = 30.0
	move_speed = 90.0
	strength = 20
	intelligence = 6
	strength_per_level = 3
	dexterity = 10


func create_starting_item() -> Item:
	return ItemCatalog.create("Poorly Made Axe")
