extends Enemy
class_name Ravager
## Stage enemy: a hulking beast that shows up late. Tough, quick for its
## size, and its claws hurt.


func _init() -> void:
	super()
	character_name = "Ravager"
	max_health = 75.0
	move_speed = 58.0
	exp_reward = 18.0
	damage_multiplier = 2.2
	sheet_json = "res://assets/characters/enemies/ravager.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
