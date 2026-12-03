extends ProjectileWeapon
class_name Fireball
## Skill gem: a fiery bolt. Needs a wand or staff.


func _init() -> void:
	weapon_name = "Fireball"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.FIRE]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 10.0
	max_damage = 16.0
	attack_range = 220.0
	attack_size = 1.5
	attacks_per_second = 0.9
	mana_cost = 6.0
	projectile_speed = 240.0
	projectile_color = Color(1.0, 0.5, 0.15)
