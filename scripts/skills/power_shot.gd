extends ProjectileWeapon
class_name PowerShot
## Skill gem: a slow, strong, very fast arrow.


func _init() -> void:
	weapon_name = "Power Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	attack_type = AttackType.RANGED
	min_damage = 10.0
	max_damage = 16.0
	attack_range = 260.0
	attacks_per_second = 0.8
	mana_cost = 2.0
	projectile_speed = 500.0
	projectile_color = Color(1.0, 0.85, 0.4)
