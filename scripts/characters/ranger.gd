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


## Starts with Mirror Arrow holding Burning Arrow in skill slot 1.
func setup_starting_skills() -> void:
	var slot := skill_slots[0]
	slot.skill_gem = GemCatalog.create_by_name("Mirror Arrow")
	slot.support_gems[0] = GemCatalog.create_by_name("Burning Arrow")
	_refresh_skill(0)
