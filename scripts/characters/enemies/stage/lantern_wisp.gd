extends Enemy
class_name LanternWisp
## Stage enemy: a ghostly wisp that drifts straight through walls. Steady
## and fairly quick; the lines that sweep across the screen are made of them.


func _init() -> void:
	super()
	character_name = "Lantern Wisp"
	max_health = 12.0
	move_speed = 48.0
	exp_reward = 5.0
	flies = true
	leaves_corpse = false
	sheet_json = "res://assets/characters/enemies/lantern_wisp.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
