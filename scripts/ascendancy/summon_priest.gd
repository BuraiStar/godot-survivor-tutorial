extends SummonSkill
class_name SummonPriest
## Queen of Death: an undead priest that stays by you. Every few seconds it
## heals you, puts a shield on you, or calls a pillar of light on an enemy.


func _init() -> void:
	super()
	weapon_name = "Summon Undead Priest"
	mana_cost = 12.0


func get_wanted() -> Dictionary:
	return {"priest": 1}


func make_minion(_kind: String) -> Ally:
	var level := get_wielder().level
	var priest := SummonSkill.new_skeleton(Color(1.3, 1.15, 0.6, 0.95), 1.1)
	priest.character_name = "Undead Priest"
	priest.move_mode = Ally.Move.FOLLOW_OWNER
	priest.move_speed = 110.0
	priest.max_health = 40.0 + 10.0 * level
	priest.bar_colour = Color(1.0, 0.9, 0.5)
	var prayer := PriestPrayer.new()
	prayer.min_damage = 10.0 + 3.0 * level
	prayer.max_damage = 16.0 + 4.0 * level
	priest.give_weapon(prayer)
	return priest
