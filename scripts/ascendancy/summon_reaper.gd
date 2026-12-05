extends SummonSkill
class_name SummonReaper
## Queen of Death: the Reaper, a huge floating minion. It flies (over walls)
## to the nearest enemy and swings its scythe in an arc, or dashes through
## enemies further away.


func _init() -> void:
	super()
	weapon_name = "Summon Reaper"
	mana_cost = 15.0


func get_wanted() -> Dictionary:
	return {"reaper": 1}


func make_minion(_kind: String) -> Ally:
	var level := get_wielder().level
	var reaper := SummonSkill.new_skeleton(Color(0.45, 0.3, 0.6, 0.95), 1.8)
	reaper.character_name = "Reaper"
	reaper.floating = true
	reaper.move_mode = Ally.Move.CHASE
	reaper.leash = 220.0
	reaper.move_speed = 95.0
	reaper.max_health = 80.0 + 20.0 * level
	reaper.bar_colour = Color(0.75, 0.5, 1.0)
	var scythe := ReaperScythe.new()
	scythe.min_damage = 8.0 + 3.0 * level
	scythe.max_damage = 14.0 + 4.0 * level
	reaper.give_weapon(scythe)
	return reaper
