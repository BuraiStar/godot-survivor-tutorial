extends ProjectileWeapon
class_name TreeBranch
## Witch starting weapon. A makeshift wand that casts slow magic bolts for mana.


func _init() -> void:
	weapon_name = "Tree Branch"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE]
	attack_type = AttackType.SPELL
	min_damage = 6.0
	max_damage = 12.0
	attack_range = 200.0
	attack_size = 1.5
	attacks_per_second = 1.0
	mana_cost = 4.0
	projectile_count = 1
	projectile_speed = 250.0
	projectile_color = Color(0.6, 0.4, 1.0)
