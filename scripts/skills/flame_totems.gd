extends TotemSkill
class_name FlameTotems
## Skill gem (Barbarian), a minion spell: keeps COUNT flame totems standing
## around him. A totem breathes a cone of fire at enemies that come close
## (Totem Flame). Totems follow him the way Ancestral Totems do: left too
## far behind, one crumbles and rises again near him; killed, it comes
## back after a moment. Minion supports make them tougher and stronger.
## Not an attack: it needs no weapon.

const COUNT := 3
const FLAME_SCRIPT := preload("res://scripts/skills/totem_flame.gd")

var _flame_gem: SkillGem


func _init() -> void:
	weapon_name = "Flame Totems"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.MINION, SkillTags.Tag.FIRE]
	inner_skill_filter = "mana"
	minion_supports_only = true
	attack_type = AttackType.SPELL
	base_count = COUNT
	look = "flame_totem"
	mana_cost = 0.0


## Always its own fire breath, at this gem's level.
func get_inner() -> SkillGem:
	if _flame_gem == null:
		_flame_gem = SkillGem.create("Totem Flame", FLAME_SCRIPT, "A cone of fire at a nearby enemy.")
	_flame_gem.gem_level = gem_level
	return _flame_gem


func describe(_character: BaseCharacter) -> String:
	return "   %d/%d flame totems" % [get_living_count(), get_count()]


## Each totem's brazier lights up the ground round it.
func _raise(index: int, count: int, inner: SkillGem) -> Ally:
	var totem := super(index, count, inner)
	Lighting.attach_glow(totem, Color(1.0, 0.6, 0.3), 40.0)
	return totem
