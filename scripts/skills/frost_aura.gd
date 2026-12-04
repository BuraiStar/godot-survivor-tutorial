extends AuraWeapon
class_name FrostAura
## Skill gem: a freezing aura. Light cold damage that chills (slows) every
## enemy near you.


func _init() -> void:
	weapon_name = "Frost Aura"
	tags = [SkillTags.Tag.AURA, SkillTags.Tag.AREA, SkillTags.Tag.COLD]
	attack_type = AttackType.AOE
	min_damage = 1.0
	max_damage = 3.0
	attack_range = 60.0
	attacks_per_second = 1.5
	aura_color = Color(0.5, 0.8, 1.0)
