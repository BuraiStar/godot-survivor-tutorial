extends TriggerSkill
class_name CastOnPoison
## Cast on Poison (any class): +20% charge per poison event; at 100% it casts
## the skill in its first socket for free (see TriggerSkill).


func _init() -> void:
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.TRIGGER]
	inner_skill_filter = "any"
	min_damage = 0.0
	max_damage = 0.0
	weapon_name = "Cast on Poison"
	event = "poison"
	charge_per_event = 0.2
