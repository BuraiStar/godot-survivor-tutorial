extends BaseCharacter
class_name Ranger
## Dexterity-based archer: long attack range, medium health.


func _init() -> void:
	character_name = "Ranger"
	attack_type = AttackType.RANGED
	max_health = 90.0
	max_energy_shield = 0.0
	damage = 12.0
	max_mana = 60.0
	strength = 10
	intelligence = 8
	dexterity = 20
	attack_range = 250.0
