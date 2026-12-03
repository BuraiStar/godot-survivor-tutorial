extends ProjectileWeapon
class_name BoneBow
## Skeleton ranged attack: slow arrows you can dodge.


func _init() -> void:
	weapon_name = "Bone Bow"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	attack_type = AttackType.RANGED
	min_damage = 2.0
	max_damage = 4.0
	attack_range = 150.0
	attacks_per_second = 0.5
	projectile_speed = 140.0
	projectile_color = Color(0.9, 0.88, 0.8)
