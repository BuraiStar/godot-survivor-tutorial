extends Weapon
class_name PoorlyMadeAxe
## Barbarian starting weapon. Slow, short-range, hard-hitting melee swings.


func _init() -> void:
	weapon_name = "Poorly Made Axe"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.STRIKE, SkillTags.Tag.PHYSICAL]
	attack_type = AttackType.MELEE
	min_damage = 10.0
	max_damage = 18.0
	attack_range = 45.0
	attacks_per_second = 0.9
