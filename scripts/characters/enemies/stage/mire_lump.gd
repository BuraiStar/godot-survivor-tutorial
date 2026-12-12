extends Enemy
class_name MireLump
## Stage enemy: a slow, heavy lump of mud that soaks up a lot of damage.


func _init() -> void:
	super()
	character_name = "Mire Lump"
	max_health = 40.0
	move_speed = 26.0
	exp_reward = 9.0
	sheet_json = "res://assets/characters/enemies/mire_lump.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
