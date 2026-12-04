extends Node2D
class_name Explosion
## Warning: a circle outline with a filled circle growing inside it. When the
## fill reaches the outline it explodes, damaging the player if inside.
## Used by the "Bursting" monster modifier.

## Seconds between appearing and exploding, so you can step away.
@export var delay: float = 1.0
## How long the blast flash stays on screen.
const FLASH_TIME := 0.25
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
	if _time >= delay + FLASH_TIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if not _exploded:
		var progress := clampf(_time / delay, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(colour, 0.08))  # faint danger zone
		draw_circle(Vector2.ZERO, radius * progress, Color(colour, 0.35))  # grows to the edge
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(colour, 0.9), 2.0)  # outline
	else:
		# Blast: a bright flash that pushes out a little and fades.
		var t := clampf((_time - delay) / FLASH_TIME, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * (1.0 + 0.15 * t), Color(colour.lightened(0.5), 0.8 * (1.0 - t)))
		draw_arc(Vector2.ZERO, radius * (1.0 + 0.3 * t), 0.0, TAU, 48, Color(Color.WHITE, 1.0 - t), 2.0)
