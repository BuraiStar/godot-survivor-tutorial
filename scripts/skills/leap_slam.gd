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


func _init() -> void:
	weapon_name = "Leap Slam"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.4
	weapon_speed_multiplier = 0.55
	attack_type = AttackType.MELEE
	attack_range = 140.0
	mana_cost = 5.0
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
	# Land just short of the enemy, on its near side.
	var offset := landing - wielder.global_position
	if offset.length() > 10.0:
		landing -= offset.normalized() * 8.0
	wielder.leap_to(landing, LEAP_TIME, LEAP_HEIGHT, _on_land)


func _on_land() -> void:
	var wielder := get_wielder()
	if wielder != null and wielder.health > 0.0:
		slam(wielder.global_position)


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


## Hits and (maybe) knocks back everything within the radius of at.
func slam(at: Vector2) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var radius := get_radius()
	for other in wielder.get_opponents():
		if other.global_position.distance_to(at) > radius:
			continue
		hit(other, get_damage())
		if other.health > 0.0:
			var away := at.direction_to(other.global_position)
			if away == Vector2.ZERO:
				away = Vector2.RIGHT.rotated(randf() * TAU)
			other.try_knockback(KNOCKBACK_CHANCE, away, KNOCKBACK_DISTANCE)
	var world := wielder.get_parent()
	# The hit area: an outline at the exact radius, and the impact effect.
	AscFx.flash(world, at, "ring", Color(0.95, 0.8, 0.55), radius, 0.4)
	IceFx.burst(world, IMPACT_SHEET, at, radius * 2.0 / 96.0, get_palette())
