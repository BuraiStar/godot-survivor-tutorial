extends ProjectileWeapon
class_name MirrorShot
## Skill gem (Ranger): an arrow that mirrors off enemies, bouncing to the
## next closest enemy up to RICOCHETS times. Needs a bow; uses its damage.

const RICOCHETS := 2


func _init() -> void:
	weapon_name = "Mirror Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.9
	weapon_speed_multiplier = 1.0
	attack_type = AttackType.RANGED
	attack_range = 240.0
	mana_cost = 4.0
	projectile_speed = 430.0
	projectile_color = Color(0.75, 0.95, 1.0)
	ricochets = RICOCHETS
