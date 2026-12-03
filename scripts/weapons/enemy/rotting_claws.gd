extends Weapon
class_name RottingClaws
## Zombie melee attack.


func _init() -> void:
	weapon_name = "Rotting Claws"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.PHYSICAL]
	attack_type = AttackType.MELEE
	min_damage = 2.0
	max_damage = 4.0
	attack_range = 16.0
	attacks_per_second = 1.0
