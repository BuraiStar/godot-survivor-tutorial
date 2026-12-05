extends Node2D
class_name Colossus
## The Divinity Sculptor's giant statue (see ColossusSkill). Can't be hurt.

const STOP_DISTANCE := 10.0
const CATCH_UP := 1.4  # pixels per second per pixel of distance
const SWEEP_TIME := 0.45
const SWEEP_ARC := PI / 2.0

var skill: ColossusSkill
var _sweep_left := 0.0
var _sweep_from := 0.0
var _hit: Array = []
var _time := 0.0
var _facing := 1.0


func _ready() -> void:
	z_index = 1


func _physics_process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(skill) or skill.get_wielder() == null:
		queue_free()
		return
	var player := skill.get_wielder()
	var offset := player.global_position + Vector2(0, -6) - global_position
	if offset.length() > STOP_DISTANCE:
		var step := maxf(offset.length() - STOP_DISTANCE, 0.0)
		global_position += offset.normalized() * minf(step, maxf(offset.length() * CATCH_UP, 25.0) * delta)
		if absf(offset.x) > 1.0:
			_facing = signf(offset.x)
	if _sweep_left > 0.0:
		_update_sweep(delta)
	queue_redraw()


func sweep(at: Vector2) -> void:
	_sweep_from = global_position.direction_to(at).angle() - SWEEP_ARC / 2.0
	_sweep_left = SWEEP_TIME
	_hit.clear()


func _beam_angle() -> float:
	return _sweep_from + SWEEP_ARC * (1.0 - _sweep_left / SWEEP_TIME)


func _eye() -> Vector2:
	return global_position + Vector2(0, -26)


func _update_sweep(delta: float) -> void:
	_sweep_left -= delta
	var direction := Vector2.RIGHT.rotated(_beam_angle())
	var eye := _eye()
	for enemy in AscFx.enemies_near(get_tree(), eye, ColossusSkill.SWEEP_RANGE):
		if _hit.has(enemy):
			continue
		# Close enough to the beam line?
		var along := (enemy.global_position - eye).dot(direction)
		if along > 0.0 and (enemy.global_position - (eye + direction * along)).length() < 10.0:
			_hit.append(enemy)
			skill.hit(enemy, skill.get_damage())


func _draw() -> void:
	# Big stone figure.
	draw_circle(Vector2(0, 12), 13.0, Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-10, -4, 20, 16), Color(0.62, 0.6, 0.56))
	draw_rect(Rect2(-7, -22, 14, 20), Color(0.72, 0.7, 0.65))
	draw_rect(Rect2(-14, -18, 5, 14), Color(0.66, 0.64, 0.6))
	draw_rect(Rect2(9, -18, 5, 14), Color(0.66, 0.64, 0.6))
	draw_circle(Vector2(0, -27), 6.0, Color(0.78, 0.76, 0.7))
	var glow := 0.6 + 0.4 * sin(_time * 3.0)
	draw_circle(Vector2(2.0 * _facing, -27), 1.6, Color(1.0, 0.6, 0.2, glow))
	if _sweep_left > 0.0:
		var direction := Vector2.RIGHT.rotated(_beam_angle())
		var start := Vector2(0, -26)
		var end := start + direction * ColossusSkill.SWEEP_RANGE
		draw_line(start, end, Color(1.0, 0.5, 0.15, 0.5), 6.0)
		draw_line(start, end, Color(1.0, 0.9, 0.6), 2.0)
