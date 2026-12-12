extends AuraWeapon
class_name StormAura
## Skill gem: crackling lightning around you. Erratic lightning damage that
## can shock enemies (they take more damage from everything).


func _init() -> void:
	weapon_name = "Storm Aura"
	tags = [SkillTags.Tag.AURA, SkillTags.Tag.AREA, SkillTags.Tag.LIGHTNING]
	attack_type = AttackType.AOE
	min_damage = 1.0
	max_damage = 7.0
	attack_range = 55.0
	attacks_per_second = 1.2
	aura_color = Color(1.0, 0.95, 0.4)
