extends Weapon
class_name Comet
## Skill gem (Witch): calls down a comet on an enemy. After a short delay it
## crashes down, dealing big cold damage in an area. Needs a wand or staff.

## Seconds from cast to impact.
const DELAY := 0.7
## Impact radius before attack size.
const BASE_RADIUS := 30.0


func _init() -> void:
	weapon_name = "Comet"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 24.0
	max_damage = 36.0
	attack_range = 210.0
	attacks_per_second = 0.55
	mana_cost = 10.0


func attack(target: BaseCharacter) -> void:
	var impact := Explosion.new()
	impact.delay = DELAY
	impact.radius = BASE_RADIUS * get_attack_size()
	impact.damage = get_damage()
	impact.crit = _last_roll_crit
	impact.elements = get_elements()
	impact.target_group = "player" if get_wielder().is_enemy_type else "enemy"
	impact.colour = Color(0.55, 0.8, 1.0)
	impact.falling_comet = true
	impact.position = target.global_position
	get_wielder().get_parent().add_child(impact)
