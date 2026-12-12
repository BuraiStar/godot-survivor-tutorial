extends Enemy
class_name ThornStalker
## Stage enemy: a lean, fast hunter with scythe arms. Hits harder than it
## looks.


func _init() -> void:
	super()
	character_name = "Thorn Stalker"
	max_health = 20.0
	move_speed = 66.0
	exp_reward = 8.0
	damage_multiplier = 1.4
	sheet_json = "res://assets/characters/enemies/thorn_stalker.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
