extends Node2D
class_name Explosion
## A short warning circle, then a blast that damages the player if inside.
## Used by the "Bursting" monster modifier.

## Seconds between appearing and exploding, so you can step away.
@export var delay: float = 0.4
@export var radius: float = 45.0
@export var damage: float = 6.0
## Group it damages.
@export var target_group := "player"
@export var colour := Color(1.0, 0.85, 0.3)

var _time := 0.0
var _exploded := false


func _physics_process(delta: float) -> void:
	_time += delta
	if not _exploded and _time >= delay:
		_exploded = true
		for node in get_tree().get_nodes_in_group(target_group):
			var target := node as BaseCharacter
			if target != null and target.health > 0.0 \
					and global_position.distance_to(target.global_position) <= radius:
				target.take_damage(damage)
	if _time >= delay + 0.2:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _exploded:
		draw_circle(Vector2.ZERO, radius, Color(colour, 0.5))
	else:
		# Warning: outline plus a fill that grows until it explodes.
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(colour, 0.8), 1.0)
		draw_circle(Vector2.ZERO, radius * _time / delay, Color(colour, 0.2))
