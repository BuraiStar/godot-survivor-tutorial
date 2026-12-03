extends AuraWeapon
class_name BurningAura
## Skill gem: burns every enemy near you a couple of times a second.


func _init() -> void:
	weapon_name = "Burning Aura"
	tags = [SkillTags.Tag.AURA, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	attack_type = AttackType.AOE
	min_damage = 2.0
	max_damage = 4.0
	attack_range = 50.0
	attacks_per_second = 2.0
	aura_color = Color(1.0, 0.45, 0.15)
