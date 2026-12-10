extends ProjectileWeapon
class_name GuidingArrow
## Skill gem (Ranger): a homing arrow. It leaves the bow a little off to the
## side and curves in on the nearest enemy; after each hit it turns to the
## next closest enemy it hasn't hit, up to TARGETS enemies in all. It is gone
## once it has hit TARGETS enemies, or when no enemy is close enough.
## Needs a bow; uses its damage.

const TARGETS := 3
## How hard it turns towards its target (radians a second).
const TURN_RATE := 7.0
## It leaves the bow this far off the aim (degrees, to either side) and
## curves in, so you can see it home.
const LAUNCH_ANGLE := 35.0


func _init() -> void:
	weapon_name = "Guiding Arrow"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.85
	weapon_speed_multiplier = 0.9
	attack_type = AttackType.RANGED
	attack_range = 240.0
	mana_cost = 4.0
	projectile_speed = 330.0
	projectile_color = Color(0.7, 1.0, 0.6)


func _setup_projectile(projectile: Projectile, index: int, count: int) -> void:
	projectile.homing = TURN_RATE
	projectile.homing_range = get_attack_range() * 1.2
	projectile.ricochets = TARGETS - 1  # then on to the next closest; none near = gone
	# The first one swings out to a random side; extra ones fan out from it.
	var side := (1.0 if randf() < 0.5 else -1.0) if count == 1 else (1.0 if index % 2 == 0 else -1.0)
	projectile.direction = projectile.direction.rotated(deg_to_rad(LAUNCH_ANGLE * side * randf_range(0.7, 1.0)))
	projectile.max_distance = get_attack_range() * 2.5  # curving takes longer
