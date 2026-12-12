extends Weapon
class_name FrostNova
## Skill gem (Witch): every PULSE_TIME seconds, while an enemy is within
## reach, a ring of frost bursts out around you: cold damage (chills) to
## every enemy in the radius, with frost particles. Needs a wand or staff.

const PULSE_TIME := 3.0
const BASE_RADIUS := 70.0
const NOVA_SHEET := "res://assets/vfx/frost_nova.json"


func _init() -> void:
	weapon_name = "Frost Nova"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 8.0
	max_damage = 14.0
	attacks_per_second = 1.0 / PULSE_TIME
	mana_cost = 9.0


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


## Pulses when any enemy is inside the nova's radius.
func get_attack_range() -> float:
	return get_radius()


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var at := wielder.global_position
	var radius := get_radius()
	var palette := get_palette()
	# The sheet's ring reaches its 96 px wide canvas edge: fit it to the radius.
	IceFx.burst(world, NOVA_SHEET, at, radius * 2.0 / 96.0, palette)
	IceFx.frost_particles(world, at, radius, palette)
	for other in wielder.get_opponents():
		if other.global_position.distance_to(at) <= radius:
			hit(other, get_damage())
