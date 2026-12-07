extends Enemy
class_name Skeleton
## Normal enemy: fragile, keeps its distance and throws spinning bones.


func _init() -> void:
	super()
	character_name = "Skeleton"
	max_health = 10.0
	move_speed = 55.0
	exp_reward = 8.0
	preferred_distance = 110.0
	texture = preload("res://assets/characters/skeleton.png")  # fallback
	sheet_json = "res://assets/characters/enemies/skeleton.json"


func create_starting_item() -> Item:
	return Item.create_weapon("Bone Bow", BoneBow)
