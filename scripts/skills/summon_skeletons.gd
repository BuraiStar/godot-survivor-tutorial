extends SummonSkill
class_name SummonSkeletons
## Skill gem (Witch, any ascendancy): raises plain skeleton warriors from
## corpses near you. Weaker than Ethereal Summonings: fewer skeletons
## (2, +1 at gem levels 5, 10 and 15), less life and damage, and no mages.
## Only Minion supports fit.

const POWER := 0.6  # life and damage compared to Ethereal Summonings' warriors


func _init() -> void:
	super()
	weapon_name = "Summon Skeletons"
	mana_cost = 5.0


func get_wanted() -> Dictionary:
	return {"warrior": 2 + int(gem_level / 5)}


## Undying Commander boosts Ethereal Summonings, not these.
func get_life_multiplier() -> float:
	return _support_product("minion_life_multiplier")


func get_damage_multiplier() -> float:
	var wielder := get_wielder()
	return wielder.damage_multiplier * _support_product("minion_damage_multiplier") \
		* wielder.get_tag_damage_multiplier([SkillTags.Tag.MINION])


func make_minion(kind: String) -> Ally:
	var minion := super(kind)
	minion.character_name = "Skeleton"
	minion.sprite.modulate = Color(0.95, 0.92, 0.85)
	minion.bar_colour = Color(0.85, 0.85, 0.8)
	minion.max_health *= POWER
	minion.move_speed = 95.0
	for child in minion.get_children():
		if child is Weapon:
			child.weapon_name = "Rusty Sword"
			child.min_damage *= POWER
			child.max_damage *= POWER
	return minion


func describe(_character: BaseCharacter) -> String:
	if get_wielder() == null:
		return ""
	return "   %d/%d skeletons  (raised from corpses)" % [get_minions("warrior").size(), get_wanted()["warrior"]]
