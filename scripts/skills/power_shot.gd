extends ProjectileWeapon
class_name PowerShot
## Skill gem: a slow, powerful arrow. Needs a bow; uses its damage.


func _init() -> void:
	weapon_name = "Power Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.6
	weapon_speed_multiplier = 0.75
	attack_type = AttackType.RANGED
	attack_range = 260.0
	mana_cost = 2.0
	projectile_speed = 500.0
	projectile_color = Color(1.0, 0.85, 0.4)
