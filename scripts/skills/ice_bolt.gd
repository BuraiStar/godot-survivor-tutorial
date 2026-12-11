extends ProjectileWeapon
class_name IceBolt
## Skill gem (Witch): a fast shard of ice. Cold damage, so it chills, and
## hits on chilled enemies build up towards freezing them (see
## Enemy.add_freeze_buildup). Needs a wand or staff.


func _init() -> void:
	weapon_name = "Ice Bolt"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 8.0
	max_damage = 12.0
	attack_range = 220.0
	attack_size = 1.5
	attacks_per_second = 1.3
	mana_cost = 5.0
	projectile_speed = 300.0
	projectile_color = Color(0.6, 0.9, 1.0)
	# PixelLab VFX (assets/vfx/ice_bolt.json), small ice spikes on hit.
	projectile_sheet = "res://assets/vfx/ice_bolt.json"
	projectile_sprite_scale = 2.0 / 3.0
	hit_effect_sheets = ["res://assets/vfx/ice_spike.json"]
	hit_effect_scale = 0.45
