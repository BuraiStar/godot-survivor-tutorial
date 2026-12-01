extends BaseCharacter
class_name Barbarian
## Strength-based melee fighter: high health and damage, short range.


func _init() -> void:
	character_name = "Barbarian"
	attack_type = AttackType.MELEE
	max_health = 150.0
	max_energy_shield = 0.0
	damage = 18.0
	max_mana = 30.0
	strength = 20
	intelligence = 6
	dexterity = 10
	attack_range = 40.0
