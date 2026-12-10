extends Weapon
class_name ArrowBarrage
## Skill gem (Ranger): she kneels and fires a volley straight up; arrows
## rain down on the target's area in WAVES waves, WAVE_GAP seconds apart
## (the first FIRST_WAVE seconds after the shot). Each wave hits every enemy
## in the area. Needs a bow; uses its damage.

const WAVES := 3
const FIRST_WAVE := 0.25
const WAVE_GAP := 0.25
const ARROWS_PER_WAVE := 7
const BASE_RADIUS := 34.0


func _init() -> void:
	weapon_name = "Arrow Barrage"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.BOW, SkillTags.Tag.PHYSICAL, SkillTags.Tag.AERIAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.7  # per wave
	weapon_speed_multiplier = 0.35
	attack_type = AttackType.RANGED
	attack_range = 220.0
	mana_cost = 6.0
	cast_animation = "volley_k4"


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var radius := get_radius()
	var shots := SkyShots.spawn(world, at, SkyShots.Kind.ARROW)
	for wave in WAVES:
		var when := FIRST_WAVE + WAVE_GAP * wave
		for i in ARROWS_PER_WAVE:
			var offset := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf())
			shots.add_shot(offset, when + randf_range(-0.04, 0.0))
		get_tree().create_timer(when, false, true).timeout.connect(_wave.bind(at, radius, world))


## One wave lands: hits everything in the area.
func _wave(at: Vector2, radius: float, world: Node) -> void:
	if not is_instance_valid(self) or get_wielder() == null or not is_instance_valid(world):
		return
	for other in get_wielder().get_opponents():
		if is_instance_valid(other) and other.global_position.distance_to(at) <= radius:
			hit(other, get_damage())
