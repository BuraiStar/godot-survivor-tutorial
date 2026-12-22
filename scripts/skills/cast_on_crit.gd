extends TriggerSkill
class_name CastOnCrit
## Cast on Crit (any class): +34% charge per crit event; at 100% it casts
## the skill in its first socket for free (see TriggerSkill).


func _init() -> void:
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.TRIGGER]
	inner_skill_filter = "any"
	min_damage = 0.0
	max_damage = 0.0
	weapon_name = "Cast on Crit"
	event = "crit"
	charge_per_event = 0.34
