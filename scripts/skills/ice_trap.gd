extends Weapon
class_name IceTrap
## Skill gem (Witch): throws an ice trap next to an enemy. When an enemy
## steps on it, it cracks and, after TRIGGER_DELAY, blows up in a frost
## explosion with frost particles: cold damage (chills) around it.
## At most MAX_TRAPS lie around at once (the oldest goes); each lasts
## TRAP_LIFETIME. Needs a wand or staff.

const MAX_TRAPS := 3
const TRAP_LIFETIME := 10.0
const TRIGGER_RADIUS := 12.0
const TRIGGER_DELAY := 0.45
const BASE_RADIUS := 40.0
const TRAP_SHEET := "res://assets/vfx/ice_trap.json"
const EXPLOSION_SHEET := "res://assets/vfx/frost_explosion.json"

var _traps: Array[Node2D] = []


func _init() -> void:
	weapon_name = "Ice Trap"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 10.0
	max_damage = 18.0
	attack_range = 160.0
	attacks_per_second = 0.8
	mana_cost = 8.0


func get_radius() -> float:
	return BASE_RADIUS * get_attack_size()


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	_traps = _traps.filter(func(t): return is_instance_valid(t))
	while _traps.size() >= MAX_TRAPS:
		_traps.pop_front().queue_free()
	# Lands a little in front of the enemy, where it's walking to.
	var spot := target.global_position + target.velocity.normalized() * 10.0
	var trap := IceTrapNode.new()
	trap.skill = self
	trap.position = spot
	trap.thrown_from = wielder.global_position
	wielder.get_parent().add_child(trap)
	_traps.append(trap)


## Called by a trap when it goes off: the explosion (with this skill's
## damage, supports and colour at that moment).
func detonate(at: Vector2, world: Node) -> void:
	var blast := Explosion.new()
	blast.delay = 0.0
	blast.radius = get_radius()
	blast.damage = get_damage()
	blast.crit = _last_roll_crit
	blast.elements = get_elements()
	blast.damage_type = get_main_damage_type()
	blast.target_groups = get_wielder().get_target_groups()
	blast.source = get_wielder()
	blast.skill = self
	blast.colour = IceFx.FROST
	blast.chain_bounces = get_chain_bounces()
	blast.chain_damage_share = CHAIN_DAMAGE_SHARE
	blast.palette = get_palette()
	blast.burst_sheets = [EXPLOSION_SHEET]
	blast.burst_scale = blast.radius * 2.2 / 64.0
	blast.frost_particles = true
	blast.draw_shapes = false
	blast.position = at
	world.add_child(blast)


func _exit_tree() -> void:
	for trap in _traps:
		if is_instance_valid(trap):
			trap.queue_free()
	_traps.clear()
