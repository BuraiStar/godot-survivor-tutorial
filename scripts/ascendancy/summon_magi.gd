extends SummonSkill
class_name SummonMagi
## Queen of Death: a Grand Magi Skeleton that keeps its distance and casts a
## big fireball (explodes on enemies or walls), a black hole (pulls enemies
## in and hurts them) or an earthquake (a little damage to every enemy on
## screen).


func _init() -> void:
	super()
	weapon_name = "Summon Grand Magi Skeleton"
	mana_cost = 12.0


func get_wanted() -> Dictionary:
	return {"magi": 1}


func make_minion(_kind: String) -> Ally:
	var level := get_wielder().level
	var magi := SummonSkill.new_skeleton(Color(1.3, 0.55, 0.45, 0.95), 1.25)
	magi.character_name = "Grand Magi Skeleton"
	magi.move_mode = Ally.Move.KEEP_DISTANCE
	magi.keep_distance = 120.0
	magi.move_speed = 90.0
	magi.max_health = 35.0 + 9.0 * level
	magi.bar_colour = Color(1.0, 0.55, 0.4)
	var spells := MagiSpells.new()
	spells.min_damage = 10.0 + 3.5 * level
	spells.max_damage = 16.0 + 5.0 * level
	magi.give_weapon(spells)
	return magi
