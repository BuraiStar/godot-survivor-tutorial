extends Weapon
class_name ProjectileWeapon
## Weapon that fires projectile_count projectiles per attack, fanned out
## around the direction of the target. Used by bows and spells.

@export var projectile_speed: float = 300.0
## Angle between neighbouring projectiles when firing more than one.
@export var spread_degrees: float = 12.0
@export var projectile_color: Color = Color.WHITE
## Times each projectile bounces to another enemy after hitting (Mirror Shot).
@export var ricochets: int = 0


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var base_direction := wielder.global_position.direction_to(target.global_position)
	var count := maxi(get_projectile_count(), 1)

	for i in count:
		# Spread evenly around the aim direction, e.g. 3 arrows -> -12°, 0°, +12°
		var offset := (i - (count - 1) / 2.0) * spread_degrees
		var projectile := Projectile.new()
		projectile.direction = base_direction.rotated(deg_to_rad(offset))
		projectile.speed = projectile_speed
		projectile.damage = get_damage()  # rolled per projectile
		projectile.crit = _last_roll_crit
		projectile.elements = get_elements()
		projectile.damage_type = get_main_damage_type()
		projectile.target_groups = wielder.get_target_groups()
		projectile.hit_radius = 8.0 * get_attack_size()
		projectile.scale = Vector2.ONE * get_attack_size()
		projectile.max_distance = get_attack_range() * 1.5
		projectile.color = projectile_color
		projectile.source = wielder
		projectile.ricochets = ricochets
		projectile.ignite_chance = ignite_chance
		projectile.ignite_dps = ignite_dps
		projectile.skill_tags = tags
		wielder.modify_projectile(projectile, self)
		# Added next to the wielder (not as its child), so it doesn't move with it.
		wielder.get_parent().add_child(projectile)
		projectile.global_position = wielder.global_position
