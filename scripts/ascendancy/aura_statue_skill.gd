extends TotemSkill
class_name AuraStatueSkill
## Divinity Sculptor: a stone statue near you that uses the aura in the first
## socket. Same rules as totems (it never walks; leave it behind and it rises
## again next to you), but auras cost nothing.


func _init() -> void:
	super()
	weapon_name = "Aura Statue"
	inner_skill_filter = "aura"
	base_count = 1
	look = "statue"
