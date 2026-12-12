extends Node2D
class_name AegisRing
## Aegis Shard relic: a faint golden ring around you while it's ready to
## block a hit, and a short burst when it does.

var relic: Relic
var _time := 0.0
var _was_ready := true
var _flash := 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var ready := relic.cooldown_left <= 0.0
	if _was_ready and not ready:
		_flash = 0.4
	_was_ready = ready
	_flash = maxf(_flash - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var colour := relic.get_colour()
	if _flash > 0.0:
		draw_arc(Vector2.ZERO, 12.0 + (0.4 - _flash) * 30.0, 0.0, TAU, 32, Color(colour, _flash * 2.0), 2.0)
	if relic.cooldown_left <= 0.0:
		draw_arc(Vector2.ZERO, 11.0 + sin(_time * 3.0) * 0.5, 0.0, TAU, 32, Color(colour, 0.45), 1.0)
