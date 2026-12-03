extends ProjectileWeapon
class_name SplitShot
## Skill gem: fires 3 weaker arrows in a fan. Needs a bow; uses its damage.


func _init() -> void:
	weapon_name = "Split Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.8
	weapon_speed_multiplier = 1.0
	attack_type = AttackType.RANGED
	attack_range = 240.0
	mana_cost = 3.0
	projectile_count = 3
	spread_degrees = 15.0
	projectile_speed = 420.0
	projectile_color = Color(0.9, 0.8, 0.5)
