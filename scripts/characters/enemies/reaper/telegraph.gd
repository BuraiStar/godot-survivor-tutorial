extends Node2D
class_name Telegraph
## A red warning shape on the floor showing where an attack will land:
## the outline appears at once and a fill grows inside it until the
## attack hits (when the fill reaches the outline). Frees itself after
## duration seconds. Shapes: a circle, an arc (a slice of a circle, for
## scythe swings) or a line (a path something will fly or dash along).

enum Shape { CIRCLE, ARC, LINE }

const COLOUR := Color(1.0, 0.15, 0.1)

var shape := Shape.CIRCLE
var radius := 20.0
## ARC: the middle of the slice. LINE: which way it runs.
var direction := Vector2.RIGHT
## ARC: half the slice's angle (radians).
var half_angle := PI / 3.0
## LINE: how long and wide.
var length := 100.0
var width := 12.0
var duration := 1.0
var colour := COLOUR
var _time := 0.0


static func circle(world: Node, at: Vector2, radius_: float, duration_: float) -> Telegraph:
	var t := Telegraph.new()
	t.shape = Shape.CIRCLE
	t.radius = radius_
	return _add(world, t, at, duration_)


static func arc(world: Node, at: Vector2, direction_: Vector2, radius_: float, half_angle_: float, duration_: float) -> Telegraph:
	var t := Telegraph.new()
	t.shape = Shape.ARC
	t.direction = direction_.normalized()
	t.radius = radius_
	t.half_angle = half_angle_
	return _add(world, t, at, duration_)


static func line(world: Node, from: Vector2, direction_: Vector2, length_: float, width_: float, duration_: float) -> Telegraph:
	var t := Telegraph.new()
	t.shape = Shape.LINE
	t.direction = direction_.normalized()
	t.length = length_
	t.width = width_
	return _add(world, t, from, duration_)


static func _add(world: Node, t: Telegraph, at: Vector2, duration_: float) -> Telegraph:
	t.duration = maxf(duration_, 0.01)
	t.position = at
	t.z_index = -1  # on the floor, under everyone
	world.add_child(t)
	return t


func _process(delta: float) -> void:
	_time += delta
	if _time >= duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var progress := clampf(_time / duration, 0.0, 1.0)
	var pulse := 0.75 + 0.25 * sin(_time * 18.0)
	var outline := Color(colour, 0.85 * pulse)
	var back := Color(colour, 0.15)
	var fill := Color(colour, 0.35)
	match shape:
		Shape.CIRCLE:
			draw_circle(Vector2.ZERO, radius, back)
			draw_circle(Vector2.ZERO, radius * progress, fill)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, outline, 1.5)
		Shape.ARC:
			var slice := _slice(radius)
			draw_colored_polygon(slice, back)
			draw_colored_polygon(_slice(radius * maxf(progress, 0.05)), fill)
			slice.append(slice[0])
			draw_polyline(slice, outline, 1.5)
		Shape.LINE:
			var side := direction.orthogonal() * width / 2.0
			var end := direction * length
			var box := PackedVector2Array([side, end + side, end - side, -side])
			draw_colored_polygon(box, back)
			var grown := direction * length * progress
			draw_colored_polygon(PackedVector2Array([side, grown + side, grown - side, -side]), fill)
			box.append(box[0])
			draw_polyline(box, outline, 1.0)


## The pie slice: the centre, then points along the arc.
func _slice(r: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO])
	var steps := 16
	var start := direction.angle() - half_angle
	for i in steps + 1:
		points.append(Vector2.RIGHT.rotated(start + half_angle * 2.0 * i / steps) * r)
	return points


## Who of the given groups is inside an arc (for the swing's hit).
static func in_arc(point: Vector2, centre: Vector2, direction_: Vector2, radius_: float, half_angle_: float, body := 5.0) -> bool:
	var offset := point - centre
	if offset.length() > radius_ + body:
		return false
	if offset.length() < body * 2.0:
		return true
	return absf(direction_.angle_to(offset)) <= half_angle_
