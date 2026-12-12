extends Enemy
class_name GloomBat
## Stage enemy: a fast, fragile bat that flutters erratically at you and
## flies over walls and rocks. Comes in swarms.


func _init() -> void:
	super()
	character_name = "Gloom Bat"
	max_health = 6.0
	move_speed = 78.0
	exp_reward = 3.0
	flies = true
	wobble = 0.7
	sheet_json = "res://assets/characters/enemies/gloom_bat.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
