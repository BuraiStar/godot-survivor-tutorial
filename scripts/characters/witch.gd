extends BaseCharacter
class_name Witch
## Intelligence-based caster: high mana, casts spells from a distance.


func _init() -> void:
	character_name = "Witch"
	attack_type = AttackType.SPELL
	max_health = 70.0
	max_energy_shield = 40.0
	damage = 14.0
	max_mana = 120.0
	strength = 6
	intelligence = 20
	dexterity = 10
	attack_range = 200.0
