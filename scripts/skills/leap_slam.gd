extends Weapon
class_name LeapSlam
## Skill gem: jump through the air to an enemy and slam the ground where you
## land, hitting everything around and knocking it back. Needs an axe, sword
## or mace; uses its damage. You can't be hit while in the air; the shadow
## stays on the ground. Totems (which can't move) just slam at the enemy.
##
## Knockback: KNOCKBACK_CHANCE x the enemy's own knockback chance
## (normal 100%, magic 75%, rare 40%, unique 20%, bosses never).

const BASE_RADIUS := 34.0
const LEAP_TIME := 0.38
const LEAP_HEIGHT := 26.0
const KNOCKBACK_CHANCE := 0.8
const KNOCKBACK_DISTANCE := 48.0
## Landing effect: its dust ring reaches the 96 px wide canvas edge, so it's
## sized to the slam's hit area (shown by the ring outline too).
const IMPACT_SHEET := "res://assets/vfx/slam_impact.json"
## Heroes with a "leap" animation (the barbarian) bring the axe down in
## front of them: the blade hits the ground this far ahead (x, mirrored when
## facing left) and in front (y) of where they land, level with the
## characters' centres. He leaps so the blade lands on the enemy, and the
## slam hits around the blade.
const BLADE_OFFSET := Vector2(11.0, 4.0)
## The impact effect sits on the ground: this far under that point.
const GROUND_DROP := 12.0
var _side := 1.0  # which way he faces for this leap (1 right, -1 left)


func _init() -> void:
	weapon_name = "Leap Slam"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.4
	weapon_speed_multiplier = 0.55
	attack_type = AttackType.MELEE
	attack_range = 140.0
	mana_cost = 5.0
	attack_animation = "leap"
	plays_out_in_full = true  # no other skills until he has landed and slammed
	skill_priority = 10


func get_play_out_time() -> float:
	return LEAP_TIME


## No new leap while still in the air.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null or wielder.is_leaping():
		return null
	return super()


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var landing := target.global_position
	var ally := wielder as Ally
	if ally != null and ally.move_mode == Ally.Move.STILL:
		slam(landing)
		return
	var offset := landing - wielder.global_position
	var blade := _blade_offset()
	if blade != Vector2.ZERO:
		# Face the enemy, and land so the blade comes down on it.
		_side = signf(offset.x) if absf(offset.x) > 1.0 else (-1.0 if wielder.sprite != null and wielder.sprite.flip_h else 1.0)
		landing -= Vector2(blade.x * _side, blade.y)
	elif offset.length() > 10.0:
		# Land just short of the enemy, on its near side.
		landing -= offset.normalized() * 8.0
	if blade != Vector2.ZERO:
		wielder.lock_facing(_side)  # faces the way he leapt until the slam is over
	wielder.leap_to(landing, LEAP_TIME, LEAP_HEIGHT, _on_land)


## The leap's flight time is fixed (LEAP_TIME), and the swing is timed to
## it (the axe hits the ground as he lands), so it never plays faster.
func get_animation_speed() -> float:
	return 1.0


## Where the blade lands, from the wielder (zero without a "leap" animation).
func _blade_offset() -> Vector2:
	var wielder := get_wielder()
	if wielder != null and wielder.has_cast_animation("leap"):
		return BLADE_OFFSET
	return Vector2.ZERO


func _on_land() -> void:
	var wielder := get_wielder()
	if wielder != null and wielder.health > 0.0:
		var blade := _blade_offset()
		slam(wielder.global_position + Vector2(blade.x * _side, blade.y))


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


## Hits and (maybe) knocks back everything within the radius of at.
func slam(at: Vector2) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var radius := get_radius()
	var hits: Array = []
	for other in wielder.get_opponents():
		if other.global_position.distance_to(at) > radius:
			continue
		hits.append(other)
		hit(other, get_damage())
		if other.health > 0.0:
			var away := at.direction_to(other.global_position)
			if away == Vector2.ZERO:
				away = Vector2.RIGHT.rotated(randf() * TAU)
			other.try_knockback(KNOCKBACK_CHANCE, away, KNOCKBACK_DISTANCE)
	var world := wielder.get_parent()
	# The hit area: an outline at the exact radius, and the impact effect.
	# Both on the floor under the characters (behind the hero), where the
	# blade hits the ground.
	var ground := at + Vector2(0, GROUND_DROP if _blade_offset() != Vector2.ZERO else 0.0)
	var ring := AscFx.flash(world, ground, "ring", Color(0.95, 0.8, 0.55), radius, 0.4)
	if ring != null:
		ring.on_floor = true
	Sfx.play_at("imp_leap_land", ground, -2.0)
	var impact := IceFx.burst(world, IMPACT_SHEET, ground, radius * 2.0 / 96.0, get_palette())
	if impact != null:
		impact.z_index = -1
	trigger_super_slam(at, ground, radius)
	trigger_volcano(Weapon.sort_by_distance(hits, at))
