extends Weapon
class_name CorpseExplosion
## Skill gem (Witch): blows up to MAX_CORPSES corpses near you, each hurting
## enemies around it for the skill's damage plus a share of the dead
## enemy's life. Only casts when a corpse has an enemy next to it.

const MAX_CORPSES := 4
const BASE_RADIUS := 40.0
const LIFE_SHARE := 0.08


func _init() -> void:
	weapon_name = "Corpse Explosion"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	attack_type = AttackType.SPELL
	min_damage = 6.0
	max_damage = 11.0
	attack_range = 160.0
	attacks_per_second = 0.8
	mana_cost = 7.0


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


## An enemy standing next to one of the corpses near you, or null.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null:
		return null
	for corpse in Corpse.find_near(get_tree(), wielder.global_position, get_attack_range(), MAX_CORPSES):
		var near := AscFx.enemies_near(get_tree(), corpse.global_position, get_radius())
		if not near.is_empty():
			return near[0]
	return null


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	for corpse in Corpse.find_near(get_tree(), wielder.global_position, get_attack_range(), MAX_CORPSES):
		var damage := get_damage() + corpse.max_health * LIFE_SHARE * get_total_damage_multiplier()
		var blast := AscFx.blast(wielder.get_parent(), wielder, corpse.global_position, get_radius(), damage,
			Color(0.9, 0.3, 0.2), SkillTags.Tag.FIRE, get_elements())
		blast.crit = _last_roll_crit
		corpse.consume("explode")
