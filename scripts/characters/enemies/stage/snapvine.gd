extends Enemy
class_name Snapvine
## Stage enemy: a rooted, biting plant. It never walks after you; it only
## appears in the closing ring (see StageWaves), creeping inwards with it.


func _init() -> void:
	super()
	character_name = "Snapvine"
	max_health = 30.0
	move_speed = 0.0
	exp_reward = 4.0
	leaves_corpse = false
	knockback_chance_override = 0.0  # rooted
	sheet_json = "res://assets/characters/enemies/snapvine.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Rotting Claws", RottingClaws)
