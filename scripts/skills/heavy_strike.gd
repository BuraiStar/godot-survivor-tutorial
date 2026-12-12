extends Weapon
class_name HeavyStrike
## Skill gem: a slow, hard melee hit. Needs an axe, sword or mace; uses its damage.


func _init() -> void:
	weapon_name = "Heavy Strike"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.STRIKE, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.8
	weapon_speed_multiplier = 0.7
	attack_type = AttackType.MELEE
	attack_range = 50.0
	mana_cost = 3.0
