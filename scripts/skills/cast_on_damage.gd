extends TriggerSkill
class_name CastOnDamage
## Cast on Being Damaged (any class): +25% charge per damaged event; at 100% it casts
## the skill in its first socket for free (see TriggerSkill).


func _init() -> void:
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.TRIGGER]
	inner_skill_filter = "any"
	min_damage = 0.0
	max_damage = 0.0
	weapon_name = "Cast on Being Damaged"
	event = "damaged"
	charge_per_event = 0.25
