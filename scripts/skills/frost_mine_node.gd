extends Node2D
class_name FrostMineNode
## One mine (see FrostMines): drops straight down out of the sky onto its
## spot (its shadow grows there as it falls), arms after ARM_TIME, then
## sits blinking until an enemy steps within TRIGGER_RADIUS (or it times
## out), and goes off in a frost nova.

const ARM_TIME := 0.3
## How high above its spot it comes into view, and how long it then takes
## to land (before that it's still up in the sky, out of sight).
const DROP_HEIGHT := 90.0
const FALL_TIME := 0.3

var skill: FrostMines
## Seconds from the shot until it lands.
var flight_time := 0.4
var _age := 0.0
var _landing := Vector2.ZERO


func _ready() -> void:
	z_index = -1  # under characters
	_landing = position


func _physics_process(delta: float) -> void:
	_age += delta
	if not is_instance_valid(skill):
		queue_free()
		return
	if _age < flight_time:
		z_index = 5  # falling: drawn above the spot, over characters (see _draw)
	else:
		z_index = -1
		position = _landing
		if _age > flight_time + FrostMines.LIFETIME:
			queue_free()
			return
		if _age > flight_time + ARM_TIME:
			if not BaseCharacter.find_living_near(get_tree(), skill.get_wielder().get_target_groups(),
					global_position, FrostMines.TRIGGER_RADIUS).is_empty():
				skill.detonate(global_position, get_parent())
				queue_free()
				return
	queue_redraw()


func _draw() -> void:
	if _age < flight_time:
		# Falling: speeds up as it drops (ease-in), a streak above it, and
		# its shadow on the landing spot growing as it gets closer.
		var t := 1.0 - (flight_time - _age) / FALL_TIME
		if t < 0.0:
			return  # still up in the sky
		var y := -DROP_HEIGHT * (1.0 - t * t)
		draw_circle(Vector2(0, 1), 1.0 + 3.0 * t, Color(0, 0, 0, 0.3 * t))
		draw_line(Vector2(0, y - 18.0), Vector2(0, y - 3.0), Color(IceFx.FROST, 0.35), 1.0)
		draw_circle(Vector2(0, y), 3.5, Color8(46, 52, 66))
		draw_arc(Vector2(0, y), 3.5, 0.0, TAU, 12, Color8(120, 140, 165), 1.0)
		return
	if _age - flight_time < 0.12:  # a little puff of frost where it lands
		var p := (_age - flight_time) / 0.12
		draw_arc(Vector2.ZERO, 3.0 + 7.0 * p, 0.0, TAU, 12, Color(IceFx.FROST, 0.7 * (1.0 - p)), 1.0)
	var armed := _age > flight_time + ARM_TIME
	# A small dark disc with a metal rim and a light that blinks once armed.
	draw_circle(Vector2(0, 1), 4.0, Color(0, 0, 0, 0.3))  # shadow
	draw_circle(Vector2.ZERO, 3.5, Color8(46, 52, 66))
	draw_arc(Vector2.ZERO, 3.5, 0.0, TAU, 12, Color8(120, 140, 165), 1.0)
	var blink := armed and int(_age * 3.0) % 2 == 0
	draw_circle(Vector2(0, -0.5), 1.2, IceFx.FROST if blink else Color8(70, 110, 140))
	if blink:
		draw_circle(Vector2(0, -0.5), 3.0, Color(IceFx.FROST, 0.25))
