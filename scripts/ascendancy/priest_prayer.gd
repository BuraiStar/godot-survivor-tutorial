extends Weapon
class_name PriestPrayer
## The Undead Priest's prayers, one every PRAYER_TIME seconds:
##   your life under 65%: heals you 12% of your life
##   otherwise half the time (if your shield is low): a shield of 10% life
##   otherwise: a pillar of light on the nearest enemy (in PILLAR_RANGE)

const PRAYER_TIME := 3.5
const PILLAR_RANGE := 200.0

var _wait := 1.0


func _init() -> void:
	weapon_name = "Prayer"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA]
	attack_type = AttackType.SPELL
	attack_range = PILLAR_RANGE


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	var priest := get_wielder() as Ally
	if priest == null or not is_instance_valid(priest.owner_character):
		return
	var player := priest.owner_character
	var world := priest.get_parent()
	_wait = PRAYER_TIME
	if player.health < player.max_health * 0.65:
		player.heal(player.max_health * 0.12)
		DamageNumber.spawn_text(world, player.global_position, "Heal", Color(0.5, 1.0, 0.5), 9)
		AscFx.flash(world, player.global_position, "ring", Color(0.5, 1.0, 0.5), 18.0, 0.4)
		return
	if player.shield < player.max_health * 0.25 and randf() < 0.5:
		player.add_shield(minf(player.max_health * 0.1, player.max_health * 0.25 - player.shield))
		DamageNumber.spawn_text(world, player.global_position, "Shield", Color(1.0, 0.95, 0.6), 9)
		AscFx.flash(world, player.global_position, "circle", Color(1.0, 0.95, 0.6), 14.0, 0.5)
		return
	var target := find_target()
	if target == null:
		_wait = 0.5
		return
	AscFx.blast(world, priest, target.global_position, 24.0, get_damage(), Color(1.0, 0.95, 0.6),
		SkillTags.Tag.LIGHTNING, [], 0.6)
