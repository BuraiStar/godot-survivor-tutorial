extends ProjectileWeapon
class_name Barrage
## Skill gem (Ranger): a volley of 3 arrows spread evenly across a fixed
## CONE degree cone. More projectiles (Multiple Projectiles) fill the same
## cone in; it never gets wider. Needs a bow; uses its damage.

const CONE := 45.0


func _init() -> void:
	weapon_name = "Barrage"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.7
	weapon_speed_multiplier = 0.9
	attack_type = AttackType.RANGED
	attack_range = 230.0
	mana_cost = 4.0
	projectile_count = 3
	cone_degrees = CONE
	projectile_speed = 420.0
	projectile_color = Color(0.95, 0.85, 0.6)
