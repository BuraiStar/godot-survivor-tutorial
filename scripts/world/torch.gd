extends Node2D
class_name Torch
## A burning torch on a wall (or a brazier standing on the floor) that
## lights up the room around it, flickering. Purely decoration: nothing
## collides with it.

const RADIUS := 150.0
const COLOUR := Color(1.0, 0.62, 0.3)

## false: a torch fixed to the wall face above it. true: a stone brazier.
var brazier := false
## Which way the wall face looks (down, left or right): the light sits in front.
var facing := Vector2.DOWN
var _light: PointLight2D
## Set by the light budget (Lighting): only the torches nearest you are lit
## (the flame always shows). The light fades in and out instead of popping.
var lit := false
var _brightness := 0.0
var _time := 0.0
var _seed := 0.0


func _ready() -> void:
	add_to_group("torch")
	_seed = randf() * 100.0
	z_index = 1 if not brazier else 0
	_light = Lighting.make_light(COLOUR, RADIUS * (1.15 if brazier else 1.0), 1.0, true)
	# The light sits a little in front of the wall so the wall doesn't block it.
	_light.position = facing * 7.0 if not brazier else Vector2(0, -4)
	_light.enabled = false
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	# Flicker: two waves and a little noise.
	var flicker := 0.08 * sin(_time * 11.0 + _seed) + 0.05 * sin(_time * 23.0 + _seed * 2.0) + randf_range(-0.03, 0.03)
	_brightness = move_toward(_brightness, 1.0 if lit else 0.0, delta * 4.0)
	_light.enabled = _brightness > 0.0
	_light.energy = (1.0 + flicker) * _brightness
	_light.texture_scale = (RADIUS * (1.15 if brazier else 1.0) * (1.0 + flicker * 0.3)) * 2.0 / 256.0
	queue_redraw()


## Whether its light is on (or still fading out).
func is_light_on() -> bool:
	return _light != null and _light.enabled


func _draw() -> void:
	var flame_y := -6.0
	if brazier:
		draw_circle(Vector2(0, 5), 6.0, Color(0, 0, 0, 0.3))
		draw_rect(Rect2(-2, -2, 4, 7), Color(0.35, 0.33, 0.35))
		draw_rect(Rect2(-6, -5, 12, 3), Color(0.45, 0.42, 0.45))
		flame_y = -8.0
	else:
		# Iron bracket and a wooden handle.
		draw_rect(Rect2(-1.5, -4, 3, 8), Color(0.4, 0.26, 0.14))
		draw_rect(Rect2(-3, -5, 6, 2), Color(0.3, 0.3, 0.32))
	var wave := sin(_time * 14.0 + _seed)
	var size := 1.0 + 0.15 * wave
	var flame := PackedVector2Array([
		Vector2(-3.5, 0) * size, Vector2(0.8 * wave, -9) * size, Vector2(3.5, 0) * size, Vector2(0, 2.5) * size])
	for i in flame.size():
		flame[i] += Vector2(0, flame_y)
	draw_colored_polygon(flame, Color(1.0, 0.45, 0.1))
	draw_circle(Vector2(0, flame_y - 1.5), 2.2 * size, Color(1.0, 0.85, 0.35))
	draw_circle(Vector2(0, flame_y - 1.0), 1.0, Color(1, 1, 0.85))
