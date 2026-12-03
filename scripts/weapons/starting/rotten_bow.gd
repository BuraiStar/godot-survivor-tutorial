extends ProjectileWeapon
class_name RottenBow
## Ranger starting weapon. Fires arrows (1 by default, more with projectile_count).


func _init() -> void:
	weapon_name = "Rotten Bow"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	attack_type = AttackType.RANGED
	min_damage = 4.0
	max_damage = 8.0
	attack_range = 250.0
	attacks_per_second = 1.2
	projectile_count = 1
	projectile_speed = 400.0
	projectile_color = Color(0.8, 0.65, 0.4)
