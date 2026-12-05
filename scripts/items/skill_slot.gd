extends RefCounted
class_name SkillSlot
## One skill slot: a skill gem plus up to 6 support gems. A MODIFIABLE skill
## (Mirror Arrow) holds a skill gem in socket 0 instead of a support.

const MAX_SUPPORTS := 6

var skill_gem: SkillGem
var support_gems: Array[Item] = []
## The Weapon node spawned for skill_gem (managed by BaseCharacter).
var weapon_node: Weapon
## Ascendancy id that added this slot (its skill can't be removed), or "".
var granted_by := ""


func _init() -> void:
	support_gems.resize(MAX_SUPPORTS)


func get_active_supports() -> Array[SupportGem]:
	var result: Array[SupportGem] = []
	for gem in support_gems:
		if gem is SupportGem:
			result.append(gem)
	return result
