extends Node2D
class_name FairySpiral
## Little green lights rising in a spiral (a Mirror Arrow clone fading
## away). Each light circles the column while it floats up, twinkles and
## fades. Lights are let out for emit_time seconds, then it waits for the
## last ones and frees itself.

const COLORS := [Color(0.55, 1.0, 0.45), Color(0.75, 1.0, 0.6), Color(0.4, 0.95, 0.55)]

var emit_time := 1.2
var per_second := 26.0
var radius := 9.0  ## how wide the spiral is
var height := 34.0  ## how far a light rises over its life

var _time := 0.0
var _to_emit := 0.0
var _lights: Array[Dictionary] = []


func _ready() -> void:
	z_index = 5


func _process(delta: float) -> void:
	_time += delta
	if _time < emit_time:
		_to_emit += per_second * delta
		while _to_emit >= 1.0:
			_to_emit -= 1.0
			_lights.append({
				"age": 0.0,
				"life": randf_range(0.9, 1.4),
				"angle": randf() * TAU,
				"spin": randf_range(4.0, 6.0) * (1.0 if randf() < 0.75 else -1.0),
				"r": radius * randf_range(0.6, 1.1),
				"y0": randf_range(-2.0, 6.0),  # start around the feet
				"rise": height * randf_range(0.8, 1.2),
				"phase": randf() * TAU,
				"color": COLORS.pick_random(),
			})
	for light in _lights:
		light["age"] += delta
		light["angle"] += light["spin"] * delta
	_lights = _lights.filter(func(l): return l["age"] < l["life"])
	if _time >= emit_time and _lights.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	for light in _lights:
		var k: float = light["age"] / light["life"]
		# The spiral narrows a little as it climbs.
		var r: float = light["r"] * (1.0 - 0.35 * k)
		var pos := Vector2(cos(light["angle"]) * r,
				light["y0"] - light["rise"] * k + sin(light["angle"]) * r * 0.3)
		var twinkle := 0.65 + 0.35 * sin(light["age"] * 18.0 + light["phase"])
		var alpha := minf(k * 6.0, 1.0) * (1.0 - k * k) * twinkle
		var color: Color = light["color"]
		draw_circle(pos, 1.6, Color(color, alpha * 0.3))  # soft glow
		draw_rect(Rect2(pos.round() - Vector2(0.5, 0.5), Vector2.ONE), Color(color.lightened(0.4), alpha))
