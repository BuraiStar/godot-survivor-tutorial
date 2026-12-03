extends BaseCharacter
class_name Ranger
## Dexterity-based archer: long attack range, medium health.


func _init() -> void:
	character_name = "Ranger"
	max_health = 90.0
	max_energy_shield = 0.0
	max_mana = 60.0
	move_speed = 110.0
	strength = 10
	intelligence = 8
	dexterity_per_level = 3
	dexterity = 20


func create_starting_item() -> Item:
	return ItemCatalog.create("Rotten Bow")
