extends Node2D
class_name Projectile
## Flies in a straight line and damages the first opponent it touches.
## Drawn as a simple line until we have art for it.

var direction := Vector2.RIGHT
var speed: float = 300.0
var damage: float = 0.0
## Group it can hit: "enemy" for player projectiles, "player" for enemy ones.
var target_group := "enemy"
## How close (in pixels) a target must be to count as hit.
var hit_radius: float = 8.0
## Removes itself after travelling this far.
var max_distance: float = 300.0
var color := Color.WHITE
## Who fired it, told about hits for on-hit effects (may be dead by then).
var source: BaseCharacter

var _distance_travelled: float = 0.0


func _ready() -> void:
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	var step := speed * delta
	global_position += direction * step
	_distance_travelled += step

	for node in get_tree().get_nodes_in_group(target_group):
		var target := node as BaseCharacter
		if target == null or target.health <= 0.0:
			continue
		if global_position.distance_squared_to(target.global_position) <= hit_radius * hit_radius:
			target.take_damage(damage)
			if is_instance_valid(source) and source.health > 0.0:
				source.on_hit(target, damage)
			queue_free()
			return

	if _distance_travelled >= max_distance:
		queue_free()


func _draw() -> void:
	draw_line(Vector2(-6, 0), Vector2(6, 0), color, 2.0)
