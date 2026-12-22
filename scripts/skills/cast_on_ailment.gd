extends TriggerSkill
class_name CastOnAilment
## Cast on Ailment (any class): +15% charge per ailment event; at 100% it casts
## the skill in its first socket for free (see TriggerSkill).


func _init() -> void:
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.TRIGGER]
	inner_skill_filter = "any"
	min_damage = 0.0
	max_damage = 0.0
	weapon_name = "Cast on Ailment"
	event = "ailment"
	charge_per_event = 0.15
