extends Node2D
class_name FrostMineNode
## One mine (see FrostMines): falls from the sky in an arc to its spot,
## arms after ARM_TIME, then sits blinking until an enemy steps within
## TRIGGER_RADIUS (or it times out), and goes off in a frost nova.

const ARM_TIME := 0.3

var skill: FrostMines
var thrown_from := Vector2.ZERO
var flight_time := 0.4
var _age := 0.0
var _landing := Vector2.ZERO


func _ready() -> void:
	z_index = -1  # under characters
	_landing = position
	position = thrown_from


func _physics_process(delta: float) -> void:
	_age += delta
	if not is_instance_valid(skill):
		queue_free()
		return
	if _age < flight_time:
		var t := _age / flight_time
		position = thrown_from.lerp(_landing, t) + Vector2(0, -60.0 * sin(PI * t))
	else:
		position = _landing
		if _age > flight_time + FrostMines.LIFETIME:
			queue_free()
			return
		if _age > flight_time + ARM_TIME:
			for enemy in skill.get_wielder().get_opponents():
				if enemy.global_position.distance_to(global_position) <= FrostMines.TRIGGER_RADIUS:
					skill.detonate(global_position, get_parent())
					queue_free()
					return
	queue_redraw()


func _draw() -> void:
	var armed := _age > flight_time + ARM_TIME
	# A small dark disc with a metal rim and a light that blinks once armed.
	draw_circle(Vector2(0, 1), 4.0, Color(0, 0, 0, 0.3))  # shadow
	draw_circle(Vector2.ZERO, 3.5, Color8(46, 52, 66))
	draw_arc(Vector2.ZERO, 3.5, 0.0, TAU, 12, Color8(120, 140, 165), 1.0)
	var blink := armed and int(_age * 3.0) % 2 == 0
	draw_circle(Vector2(0, -0.5), 1.2, IceFx.FROST if blink else Color8(70, 110, 140))
	if blink:
		draw_circle(Vector2(0, -0.5), 3.0, Color(IceFx.FROST, 0.25))
