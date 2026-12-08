extends Node2D
class_name EnrageMark
## Shows that an enemy is enraged (Enemy.enrage): a pulsing red ring on
## the floor at its feet and a red glow.

var radius := 9.0
var _time := 0.0


func _ready() -> void:
	z_index = -1  # on the floor
	z_as_relative = false
	Lighting.attach_glow(self, Color(1.0, 0.25, 0.15), radius * 4.0)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 9.0)
	var size := Vector2(radius * (1.1 + 0.15 * pulse), radius * 0.5 * (1.1 + 0.15 * pulse))
	var points := PackedVector2Array()
	for i in 25:
		points.append(Vector2(cos(TAU * i / 24.0) * size.x, sin(TAU * i / 24.0) * size.y))
	draw_polyline(points, Color(1.0, 0.2, 0.1, 0.5 + 0.4 * pulse), 1.5)
	draw_colored_polygon(points, Color(1.0, 0.15, 0.05, 0.12 + 0.1 * pulse))
