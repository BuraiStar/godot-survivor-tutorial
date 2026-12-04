extends ProjectileWeapon
class_name BurningArrow
## Skill gem (Ranger): a flaming arrow. Fire damage, so it can ignite.
## Needs a bow; uses its damage.


func _init() -> void:
	weapon_name = "Burning Arrow"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.FIRE]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.2
	weapon_speed_multiplier = 1.0
	attack_type = AttackType.RANGED
	attack_range = 230.0
	mana_cost = 3.0
	projectile_speed = 400.0
	projectile_color = Color(1.0, 0.5, 0.15)
