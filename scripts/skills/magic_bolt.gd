extends ProjectileWeapon
class_name MagicBolt
## Skill gem: a slow magic bolt. Needs a wand or staff.


func _init() -> void:
	weapon_name = "Magic Bolt"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 8.0
	max_damage = 14.0
	attack_range = 200.0
	attack_size = 1.5
	attacks_per_second = 1.0
	mana_cost = 5.0
	projectile_speed = 260.0
	projectile_color = Color(0.4, 0.8, 1.0)
