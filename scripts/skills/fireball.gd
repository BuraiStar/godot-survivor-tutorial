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
	# PixelLab VFX: each cast is one of 3 fireballs, each hit one of 3
	# explosions (assets/vfx/). The older fire_burst_a/b/c effects (flash and
	# smoke, fire ring, flame pillar) are kept in assets/vfx/ for other uses.
	projectile_sheets = [
		"res://assets/vfx/fireball_a.json",
		"res://assets/vfx/fireball_b.json",
		"res://assets/vfx/fireball_c.json",
	]
	projectile_sprite_scale = 2.0 / 3.0
	hit_effect_sheets = [
		"res://assets/vfx/explosion_a.json",
		"res://assets/vfx/explosion_b.json",
		"res://assets/vfx/explosion_c.json",
	]
	hit_effect_scale = 0.5
