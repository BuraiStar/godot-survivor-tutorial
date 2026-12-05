extends Node2D
class_name FxFlash
## A short visual effect that fades out:
##   "ring"    - a ring growing to radius
##   "circle"  - a filled circle
##   "implode" - a ring shrinking to the centre
##   "bolt"    - a jagged lightning bolt to target (relative position)
##   "cone"    - a wave in direction target, radius long, angle wide

var kind := "ring"
var colour := Color.WHITE
var radius := 20.0
var lifetime := 0.3
var target := Vector2.ZERO
var angle := PI / 3.0
var _age := 0.0
var _points := PackedVector2Array()


func _ready() -> void:
	z_index = 6
	if kind == "bolt":
		var steps := maxi(int(target.length() / 10.0), 2)
		var side := target.orthogonal().normalized()
		for i in steps + 1:
			var t := float(i) / steps
			var jitter := 0.0 if i == 0 or i == steps else randf_range(-5, 5)
			_points.append(target * t + side * jitter)


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / lifetime, 0.0, 1.0)
	var fade := Color(colour, 1.0 - t)
	match kind:
		"ring":
			draw_arc(Vector2.ZERO, radius * (0.3 + 0.7 * t), 0.0, TAU, 32, fade, 2.0)
		"circle":
			draw_circle(Vector2.ZERO, radius, Color(colour, 0.4 * (1.0 - t)))
		"implode":
			draw_arc(Vector2.ZERO, radius * (1.0 - t) + 2.0, 0.0, TAU, 32, fade, 2.0)
		"bolt":
			draw_polyline(_points, Color(1, 1, 1, 1.0 - t), 1.0)
			draw_polyline(_points, Color(colour, 0.6 * (1.0 - t)), 3.0)
		"cone":
			var facing := target.angle()
			var reach := radius * (0.4 + 0.6 * t)
			draw_arc(Vector2.ZERO, reach, facing - angle / 2.0, facing + angle / 2.0, 16, fade, 3.0)
			draw_arc(Vector2.ZERO, reach * 0.8, facing - angle / 2.0, facing + angle / 2.0, 16, Color(colour, 0.5 * (1.0 - t)), 2.0)
