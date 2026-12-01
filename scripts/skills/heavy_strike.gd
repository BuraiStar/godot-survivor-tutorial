extends Weapon
class_name HeavyStrike
## Skill gem: a slow, hard melee hit.


func _init() -> void:
	weapon_name = "Heavy Strike"
	attack_type = AttackType.MELEE
	min_damage = 16.0
	max_damage = 26.0
	attack_range = 50.0
	attacks_per_second = 0.7
	mana_cost = 3.0
