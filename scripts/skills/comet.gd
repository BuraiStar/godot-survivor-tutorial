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
	impact.sound = "imp_comet"
	impact.delay = DELAY
	impact.radius = BASE_RADIUS * get_attack_size()
	impact.damage = get_damage()
	impact.crit = _last_roll_crit
	impact.elements = get_elements()
	impact.skill = self
	impact.damage_type = get_main_damage_type()
	impact.target_groups = get_wielder().get_target_groups()
	impact.colour = Color(0.55, 0.8, 1.0)
	impact.falling_comet = true
	impact.chain_bounces = get_chain_bounces()
	impact.chain_damage_share = CHAIN_DAMAGE_SHARE
	impact.palette = get_palette()
	SkillPalette.apply(impact, impact.palette)
	impact.position = target.global_position
	get_wielder().get_parent().add_child(impact)
