extends RefCounted
class_name SkillSlot
## One skill slot: a skill gem plus up to 6 support gems.

const MAX_SUPPORTS := 6

var skill_gem: SkillGem
var support_gems: Array[SupportGem] = []
## The Weapon node spawned for skill_gem (managed by BaseCharacter).
var weapon_node: Weapon


func _init() -> void:
	support_gems.resize(MAX_SUPPORTS)


func get_active_supports() -> Array[SupportGem]:
	var result: Array[SupportGem] = []
	for gem in support_gems:
		if gem != null:
			result.append(gem)
	return result
