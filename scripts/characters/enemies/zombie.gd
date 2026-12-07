extends Enemy
class_name Zombie
## Normal enemy: slow, tanky, walks into you and claws.


func _init() -> void:
	super()
	character_name = "Zombie"
	max_health = 15.0
	move_speed = 40.0
	exp_reward = 5.0
	texture = preload("res://assets/characters/zombie.png")  # fallback
	sheet_json = "res://assets/characters/enemies/zombie.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
