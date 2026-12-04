extends Node2D
class_name CharacterShadow
## A small dark ellipse under a character's feet. It stays put while the
## sprite bobs and leans, so the character looks grounded.

var radius := Vector2(5, 2)


func _ready() -> void:
	z_index = -1  # under the character's own sprite
	show_behind_parent = true


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, radius.y / radius.x))
	draw_circle(Vector2.ZERO, radius.x, Color(0, 0, 0, 0.35))
