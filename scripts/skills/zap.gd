extends Weapon
class_name Zap
## Skill gem (Witch): a thunder strike falls on an enemy, then lightning
## jumps from it to the next closest enemy, up to BOUNCES times (more with
## the Chain Lightning support), each jump zapping for full damage.
## Can shock. Needs a wand or staff.

const BOUNCES := 3
const THUNDER_SHEETS: Array[String] = [
	"res://assets/vfx/thunder_a.json",
	"res://assets/vfx/thunder_b.json",
	"res://assets/vfx/thunder_c.json",
]
const THUNDER_SCALE := 0.8


func _init() -> void:
	weapon_name = "Zap"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 4.0
	max_damage = 14.0
	attack_range = 170.0
	attacks_per_second = 1.0
	mana_cost = 7.0


func attack(target: BaseCharacter) -> void:
	var world := get_wielder().get_parent()
	# The strike comes down from above: its bottom (the impact) on the enemy.
	var look := HeroAnimator.sheet_frames(THUNDER_SHEETS.pick_random())
	if not look["frames"].is_empty():
		var height: float = look["frames"][0].get_size().y * THUNDER_SCALE
		var strike := VfxBurst.spawn(world, target.global_position - Vector2(0, height / 2.0 - 4.0),
			look["frames"], look["fps"], THUNDER_SCALE)
		SkillPalette.apply(strike, get_palette())
	ChainLightning.zap_effect(world, target.global_position, get_palette(), ChainLightning.ZAP_SCALE, false)
	var damage := get_damage()
	# Weapon.hit() would also add the support's chain; Zap's own chain is
	# full damage and simply gets the support's extra bounces.
	var crit := _last_roll_crit
	target.take_damage(damage, get_main_damage_type(), crit)
	apply_ailments(target, damage, get_elements(), crit)
	get_wielder().on_hit(target, damage, self, crit)
	ChainLightning.start(world, get_wielder(), target, damage, BOUNCES + get_chain_bounces(), crit, get_palette(), false)
