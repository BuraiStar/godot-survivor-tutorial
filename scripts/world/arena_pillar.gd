extends Node2D
class_name ArenaPillar
## A round stone pillar in the Reaper's hall (see Arena). Its position is
## the middle of its base; it's drawn rising up from there, so in the
## y-sorted world you can stand behind it (hidden) or in front of it.
## The arena owns its collision and shadow.

var radius := 20.0
## How tall the column looks (pixels up from the base).
const HEIGHT := 46.0
const STONE := Color(0.45, 0.42, 0.47)


func _draw() -> void:
	var r := radius
	var squash := 0.5  # top-down 3/4 view: circles are ellipses
	# Shadow and the base plinth.
	_ellipse(Vector2(0, 2), r + 5.0, (r + 5.0) * squash, Color(0, 0, 0, 0.35))
	_ellipse(Vector2.ZERO, r + 3.0, (r + 3.0) * squash, STONE.darkened(0.3))
	# The shaft: lit left, shaded right, with a few vertical flutes.
	var shaft := Rect2(-r * 0.8, -HEIGHT, r * 1.6, HEIGHT)
	draw_rect(shaft, STONE)
	draw_rect(Rect2(shaft.position, Vector2(shaft.size.x * 0.3, shaft.size.y)), STONE.lightened(0.15))
	draw_rect(Rect2(shaft.position + Vector2(shaft.size.x * 0.7, 0), Vector2(shaft.size.x * 0.3, shaft.size.y)), STONE.darkened(0.25))
	for x in [-0.4, 0.0, 0.4]:
		draw_line(Vector2(x * r, -HEIGHT + 4), Vector2(x * r, -3), STONE.darkened(0.35), 1.0)
	# Crack.
	draw_polyline(PackedVector2Array([Vector2(-r * 0.2, -HEIGHT * 0.7), Vector2(r * 0.05, -HEIGHT * 0.55),
		Vector2(-r * 0.1, -HEIGHT * 0.42)]), STONE.darkened(0.5), 1.0)
	_ellipse(Vector2(0, 0), r * 0.8, r * 0.8 * squash, STONE, PI)  # rounded bottom of the shaft
	# The capital on top.
	draw_rect(Rect2(-r - 2.0, -HEIGHT - 6.0, (r + 2.0) * 2.0, 6.0), STONE.darkened(0.1))
	_ellipse(Vector2(0, -HEIGHT - 6.0), r + 2.0, (r + 2.0) * squash, STONE.lightened(0.2))
	draw_rect(Rect2(-r - 2.0, -HEIGHT - 6.0, (r + 2.0) * 2.0, 6.0), STONE.darkened(0.5), false, 1.0)


func _ellipse(centre: Vector2, rx: float, ry: float, colour: Color, arc: float = TAU) -> void:
	var points := PackedVector2Array()
	var steps := 24
	for i in steps + 1:
		var a := arc * i / steps
		points.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	if arc < TAU:
		points.append(centre)
	draw_colored_polygon(points, colour)
